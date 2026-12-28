//! What needs practice, decided in one place (T42, #3015). Nothing outside
//! this module orders practice material: the plan takes its candidates, their
//! order and their reasons from here.

mod staleness;

use std::cmp::Reverse;
use std::collections::HashMap;

use chrono::{DateTime, Utc};

use crate::analytics::LocalClock;
use crate::domain::key::Key;
use crate::model::LibraryItemView;
use staleness::{assess, days_since, gap_phrase, grade, Staleness};

// ── Tuning ───────────────────────────────────────────────────────────

/// Every number the ranking reads (T42). Informed guesses from the spacing
/// research (`docs/research/space-layer.md`), not fitted values.
mod tuning {
    /// Days something never scored can sit before it is due.
    pub(super) const GAP_UNSCORED: u32 = 10;
    /// (highest score in the band, days it can sit).
    pub(super) const GAP_BY_SCORE: [(u8, u32); 4] = [(3, 5), (6, 9), (8, 16), (u8::MAX, 30)];
    /// (most sessions returned in, extra days), so each return lengthens the gap.
    pub(super) const RETURNS_BONUS: [(usize, u32); 4] = [(1, 0), (4, 2), (9, 5), (usize::MAX, 9)];
    /// Multiples of the gap: going cold past the first, cold past the second.
    pub(super) const GOING_COLD_AFTER: u32 = 1;
    pub(super) const COLD_AFTER: u32 = 2;
}

// ── Practice records ─────────────────────────────────────────────────

/// When one key or variation was last played, scored or not, and in how many
/// sessions. Its latest score is the one its view already carries.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub(crate) struct Played {
    pub(crate) last: Option<DateTime<Utc>>,
    pub(crate) sessions: usize,
}

impl Played {
    pub(crate) fn add_session(&mut self, at: DateTime<Utc>) {
        self.sessions += 1;
        self.last = self.last.max(Some(at));
    }
}

/// One item's keys, by the key as the item stores it, and its variations, by id.
#[derive(Debug, Clone, Default, PartialEq)]
pub(crate) struct ItemPlays {
    pub(crate) keys: HashMap<Key, Played>,
    pub(crate) variations: HashMap<String, Played>,
}

/// By item id; built once per render by `build_practice_records`.
pub(crate) type PracticeRecords = HashMap<String, ItemPlays>;

// ── Need ─────────────────────────────────────────────────────────────

/// The item itself, or one of its keys or variations, graded.
#[derive(Debug, Clone, PartialEq)]
pub(crate) struct RankedTarget<'a> {
    /// `None` is the item itself.
    pub(crate) label: Option<&'a str>,
    key: Option<Key>,
    pub(crate) score: Option<u8>,
    staleness: Staleness,
    /// Never played on its own, so graded on its item's record (T42).
    inherited: bool,
}

impl RankedTarget<'_> {
    fn need(&self) -> (u8, Reverse<u32>, Option<u8>) {
        let tier = match (self.staleness.is_due(), self.staleness.days()) {
            (true, _) => 0,
            (false, None) => 1,
            (false, Some(_)) => 2,
        };
        (tier, Reverse(self.staleness.overdue_key()), self.score)
    }
}

/// Never empty; one never played takes its item's record (T42).
pub(crate) fn rank_targets<'a>(
    item: &'a LibraryItemView,
    records: &PracticeRecords,
    clock: LocalClock,
) -> Vec<RankedTarget<'a>> {
    let plays = records.get(&item.id);
    let item_score = item.practice.as_ref().and_then(|p| p.latest_score);
    let target =
        |label: Option<&'a str>, key: Option<Key>, score: Option<u8>, played: Option<&Played>| {
            match played.filter(|p| p.last.is_some()) {
                Some(played) => RankedTarget {
                    label,
                    key,
                    score,
                    staleness: grade(
                        played.last.map(|at| days_since(at, clock)),
                        score,
                        played.sessions,
                    ),
                    inherited: false,
                },
                None => {
                    let score = score.or(item_score);
                    RankedTarget {
                        label,
                        key,
                        score,
                        staleness: assess(item.practice.as_ref(), score, clock),
                        inherited: label.is_some(),
                    }
                }
            }
        };
    let keys = item.keys.iter().map(|k| {
        target(
            Some(&k.label),
            Some(k.key),
            k.latest_score,
            plays.and_then(|p| p.keys.get(&k.key)),
        )
    });
    let variations = item.variations.iter().map(|v| {
        target(
            Some(&v.label),
            None,
            v.latest_score,
            plays.and_then(|p| p.variations.get(&v.id)),
        )
    });
    let mut targets: Vec<RankedTarget> = keys.chain(variations).collect();
    if targets.is_empty() {
        targets.push(target(None, None, None, None));
    }
    targets.sort_by_key(|t| (t.need(), t.inherited));
    targets
}

/// One of an item's keys as today's plan offers it (#3008).
#[derive(Debug, Clone, PartialEq)]
pub(crate) struct RankedKey {
    pub(crate) key: Key,
    pub(crate) label: String,
    /// The key's own, never its item's.
    pub(crate) score: Option<u8>,
    pub(crate) last_played: String,
}

/// The item's keys only, neediest first by the same order as `rank_targets`.
pub(crate) fn rank_keys(
    item: &LibraryItemView,
    records: &PracticeRecords,
    clock: LocalClock,
) -> Vec<RankedKey> {
    rank_targets(item, records, clock)
        .into_iter()
        .filter_map(|t| {
            let key = t.key?;
            let own = item.keys.iter().find(|k| k.key == key)?;
            let last_played = match t.staleness.days().filter(|_| !t.inherited) {
                Some(days) => ago(days),
                None => "not practised yet".to_string(),
            };
            Some(RankedKey {
                key,
                label: own.label.clone(),
                score: own.latest_score,
                last_played,
            })
        })
        .collect()
}

/// An item with the target that decided its place.
#[derive(Debug, Clone, PartialEq)]
pub(crate) struct Ranked<'a> {
    pub(crate) item: &'a LibraryItemView,
    neediest: RankedTarget<'a>,
    /// The item's own record, whichever target placed it.
    own: Staleness,
}

/// The whole library, most in need first, by the order in T42.
pub(crate) fn rank_items<'a>(
    items: &'a [LibraryItemView],
    records: &PracticeRecords,
    clock: LocalClock,
) -> Vec<Ranked<'a>> {
    let mut ranked: Vec<Ranked> = items
        .iter()
        .filter_map(|item| {
            let neediest = rank_targets(item, records, clock).into_iter().next()?;
            let practice = item.practice.as_ref();
            let own = assess(practice, practice.and_then(|p| p.latest_score), clock);
            Some(Ranked {
                item,
                neediest,
                own,
            })
        })
        .collect();
    ranked.sort_by_cached_key(|r| {
        (
            Reverse(r.item.priority),
            r.neediest.need(),
            crate::view::library::title_sort_key(&r.item.title),
            r.item.id.clone(),
        )
    });
    ranked
}

// ── Reason ───────────────────────────────────────────────────────────

impl Ranked<'_> {
    /// Played, and going cold or cold on its neediest key or variation.
    pub(crate) fn is_due(&self) -> bool {
        self.neediest.staleness.is_due()
    }

    /// The rule that placed the item, mid-sentence: "a priority", "G major,
    /// 2 weeks ago", "going cold after 3 weeks". Variations are hidden
    /// (#3201), so an item one of them placed gives its own record (#3204).
    pub(crate) fn reason(&self) -> String {
        if self.item.priority {
            return "a priority".to_string();
        }
        let target = &self.neediest;
        let is_own_key = target.key.is_some() && !target.inherited;
        let Some(label) = target.label.filter(|_| is_own_key) else {
            return self.own.clause();
        };
        match target.staleness.days().map(ago) {
            Some(when) => format!("{label}, {when}"),
            None => format!("{label}, not practised yet"),
        }
    }
}

fn ago(days: u32) -> String {
    match days {
        0 => "today".to_string(),
        1 => "yesterday".to_string(),
        d => format!("{} ago", gap_phrase(d)),
    }
}

// ── Tests ────────────────────────────────────────────────────────────

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::item::ItemKind;
    use crate::model::{ItemKeyView, ItemPracticeSummary, VariationView};
    use chrono::NaiveDate;

    fn today() -> NaiveDate {
        NaiveDate::from_ymd_opt(2026, 8, 27).expect("valid date")
    }

    fn clock() -> LocalClock {
        LocalClock {
            today: today(),
            utc_offset_minutes: 0,
        }
    }

    fn days_ago(days: i64) -> DateTime<Utc> {
        (today() - chrono::Duration::days(days))
            .and_hms_opt(10, 0, 0)
            .expect("valid time")
            .and_utc()
    }

    fn key(name: &str) -> Key {
        Key::parse(name).expect("a key")
    }

    fn item(id: &str, title: &str) -> LibraryItemView {
        LibraryItemView::fixture(id, title, ItemKind::Piece)
    }

    /// The item's own summary: played `days` ago in `sessions` sessions.
    fn practised(
        mut item: LibraryItemView,
        days: i64,
        score: Option<u8>,
        sessions: usize,
    ) -> LibraryItemView {
        item.practice = Some(ItemPracticeSummary {
            session_count: sessions,
            latest_score: score,
            last_practiced_at: Some(days_ago(days).to_rfc3339()),
            ..ItemPracticeSummary::fixture()
        });
        item
    }

    fn with_key(mut item: LibraryItemView, name: &str, score: Option<u8>) -> LibraryItemView {
        let key = key(name);
        item.keys.push(ItemKeyView {
            key,
            label: key.label(),
            latest_score: score,
            caption: String::new(),
        });
        item
    }

    fn played(records: &mut PracticeRecords, item_id: &str, name: &str, days: i64) {
        records
            .entry(item_id.to_string())
            .or_default()
            .keys
            .entry(key(name))
            .or_default()
            .add_session(days_ago(days));
    }

    fn order(items: &[LibraryItemView], records: &PracticeRecords) -> Vec<String> {
        rank_items(items, records, clock())
            .iter()
            .map(|r| r.item.id.clone())
            .collect()
    }

    /// Scales played in C major yesterday, scored 9, and in G major a
    /// fortnight ago, scored 3; a piece scored 8 a week ago.
    fn fortnight() -> (Vec<LibraryItemView>, PracticeRecords) {
        let scales = with_key(
            with_key(
                practised(item("scales", "Scales"), 1, Some(9), 6),
                "C major",
                Some(9),
            ),
            "G major",
            Some(3),
        );
        let piece = practised(item("piece", "Arabesque"), 7, Some(8), 3);
        let mut records = PracticeRecords::new();
        played(&mut records, "scales", "C major", 1);
        played(&mut records, "scales", "G major", 14);
        (vec![piece, scales], records)
    }

    #[test]
    fn a_low_key_a_fortnight_ago_beats_a_good_piece_a_week_ago() {
        let (items, records) = fortnight();
        let ranked = rank_items(&items, &records, clock());

        assert_eq!(ranked[0].item.id, "scales");
        assert_eq!(ranked[0].reason(), "G major, 2 weeks ago");
        assert_eq!(ranked[1].reason(), "practised 7 days ago");
    }

    #[test]
    fn the_targets_of_an_item_come_neediest_first() {
        let (items, records) = fortnight();
        let labels: Vec<_> = rank_targets(&items[1], &records, clock())
            .iter()
            .map(|t| t.label)
            .collect();

        assert_eq!(labels, [Some("G major"), Some("C major")]);
    }

    #[test]
    fn an_item_with_no_keys_or_variations_is_its_own_target() {
        let piece = practised(item("piece", "Arabesque"), 7, Some(8), 3);
        let targets = rank_targets(&piece, &PracticeRecords::new(), clock());

        assert_eq!(targets.len(), 1);
        assert_eq!((targets[0].label, targets[0].score), (None, Some(8)));
    }

    #[test]
    fn a_key_scored_alone_moves_its_item() {
        // Both summaries read the same, so only the key can separate them.
        let exercise = with_key(
            practised(item("exercise", "Thirds"), 7, Some(9), 3),
            "D minor",
            Some(2),
        );
        let piece = practised(item("piece", "Arabesque"), 7, Some(9), 3);
        let mut records = PracticeRecords::new();
        played(&mut records, "exercise", "D minor", 7);

        assert_eq!(order(&[piece, exercise], &records), ["exercise", "piece"]);
    }

    #[test]
    fn an_unplayed_key_takes_its_items_record_and_does_not_pin_it_top() {
        let exercise = with_key(
            with_key(
                practised(item("exercise", "Thirds"), 1, Some(9), 6),
                "C major",
                Some(9),
            ),
            "F# minor",
            None,
        );
        let cold = practised(item("cold", "Arabesque"), 300, Some(2), 1);
        let mut records = PracticeRecords::new();
        played(&mut records, "exercise", "C major", 1);
        let items = [cold, exercise];
        let ranked = rank_items(&items, &records, clock());

        assert_eq!(ranked[0].item.id, "cold");
        assert_eq!(ranked[1].item.id, "exercise");
        assert_eq!(ranked[1].reason(), "C major, yesterday");
    }

    #[test]
    fn an_unplayed_key_that_wins_speaks_for_the_item() {
        let exercise = with_key(
            practised(item("exercise", "Thirds"), 21, Some(9), 1),
            "F# minor",
            None,
        );
        let items = [exercise];

        assert_eq!(
            rank_items(&items, &PracticeRecords::new(), clock())[0].reason(),
            "practised 3 weeks ago"
        );
    }

    #[test]
    fn a_never_played_item_with_keys_is_not_practised_yet() {
        let exercise = with_key(item("exercise", "Thirds"), "F# minor", None);
        let items = [exercise];

        assert_eq!(
            rank_items(&items, &PracticeRecords::new(), clock())[0].reason(),
            "not practised yet"
        );
    }

    #[test]
    fn a_variation_counts_like_a_key() {
        let mut piece = practised(item("piece", "Arabesque"), 1, Some(9), 6);
        piece.variations.push(VariationView {
            id: "v1".to_string(),
            label: "Left hand".to_string(),
            latest_score: Some(4),
            score_history: Vec::new(),
            caption: String::new(),
        });
        let other = practised(item("other", "Aria"), 5, Some(9), 6);
        let mut records = PracticeRecords::new();
        records
            .entry("piece".to_string())
            .or_default()
            .variations
            .entry("v1".to_string())
            .or_default()
            .add_session(days_ago(20));
        let items = [other, piece];
        let ranked = rank_items(&items, &records, clock());

        assert_eq!(ranked[0].item.id, "piece");
        assert_eq!(ranked[0].reason(), "practised yesterday");
    }

    #[test]
    fn an_unscored_key_says_when_it_was_played() {
        let exercise = with_key(item("exercise", "Thirds"), "D minor", None);
        let mut records = PracticeRecords::new();
        played(&mut records, "exercise", "D minor", 3);
        let items = [exercise];

        assert_eq!(
            rank_items(&items, &records, clock())[0].reason(),
            "D minor, 3 days ago"
        );
    }

    #[test]
    fn starred_beats_more_overdue() {
        let mut starred = practised(item("starred", "Zephyr"), 1, Some(9), 6);
        starred.priority = true;
        let cold = practised(item("cold", "Arabesque"), 300, Some(2), 1);
        let items = [cold, starred];

        let ranked = rank_items(&items, &PracticeRecords::new(), clock());
        assert_eq!(ranked[0].item.id, "starred");
        assert_eq!(ranked[0].reason(), "a priority");
    }

    #[test]
    fn at_equal_overdue_the_lower_score_comes_first() {
        // 10 days on a 5 day gap and 18 days on a 9 day gap are both 200.
        let rough = practised(item("rough", "Zephyr"), 10, Some(2), 1);
        let middling = practised(item("middling", "Arabesque"), 18, Some(5), 1);

        assert_eq!(
            order(&[middling, rough], &PracticeRecords::new()),
            ["rough", "middling"]
        );
    }

    #[test]
    fn never_practised_comes_after_cold_and_before_fresh() {
        let cold = practised(item("cold", "Arabesque"), 60, None, 1);
        let going = practised(item("going", "Bourrée"), 15, None, 1);
        let fresh = practised(item("fresh", "Csárdás"), 1, None, 1);
        let new = item("new", "Zephyr");

        assert_eq!(
            order(&[fresh, new, going, cold], &PracticeRecords::new()),
            ["cold", "going", "new", "fresh"]
        );
    }

    #[test]
    fn a_starred_item_never_practised_follows_a_starred_cold_one() {
        let mut cold = practised(item("cold", "Arabesque"), 60, None, 1);
        cold.priority = true;
        let mut new = item("new", "Zephyr");
        new.priority = true;

        assert_eq!(
            order(&[new, cold], &PracticeRecords::new()),
            ["cold", "new"]
        );
    }

    #[test]
    fn equal_need_falls_back_to_title_as_the_library_files_it_then_id() {
        let items = [
            practised(item("b", "Etude"), 30, None, 1),
            practised(item("c", "Aria"), 30, None, 1),
            practised(item("a", "Étude"), 30, None, 1),
        ];

        assert_eq!(order(&items, &PracticeRecords::new()), ["c", "a", "b"]);
    }

    /// Scored 8 a week ago in 3 sessions on its G major key, played or not.
    fn tied_on_g_major(
        id: &str,
        title: &str,
        records: &mut PracticeRecords,
        play: bool,
    ) -> LibraryItemView {
        let item = with_key(
            practised(item(id, title), 7, Some(8), 3),
            "G major",
            play.then_some(8),
        );
        if play {
            for _ in 0..3 {
                played(records, id, "G major", 7);
            }
        }
        item
    }

    #[test]
    fn a_played_key_does_not_lift_its_item_over_an_equal_unplayed_one() {
        let mut records = PracticeRecords::new();
        let unplayed = tied_on_g_major("unplayed", "Arabesque", &mut records, false);
        let played = tied_on_g_major("played", "Zephyr", &mut records, true);

        assert_eq!(order(&[played, unplayed], &records), ["unplayed", "played"]);
    }

    #[test]
    fn within_an_item_a_played_key_comes_before_an_equal_unplayed_one() {
        let mut records = PracticeRecords::new();
        let mut exercise = tied_on_g_major("exercise", "Thirds", &mut records, true);
        exercise = with_key(exercise, "C major", None);
        exercise.keys.reverse();
        let labels: Vec<_> = rank_targets(&exercise, &records, clock())
            .iter()
            .map(|t| t.label)
            .collect();

        assert_eq!(labels, [Some("G major"), Some("C major")]);
    }

    #[test]
    fn rank_keys_lists_only_keys_neediest_first_with_when_and_score() {
        let (items, records) = fortnight();
        let mut scales = items[1].clone();
        scales = with_key(scales, "D major", None);
        scales.variations.push(VariationView {
            id: "v1".to_string(),
            label: "Left hand".to_string(),
            latest_score: Some(1),
            score_history: Vec::new(),
            caption: String::new(),
        });

        let keys: Vec<(String, Option<u8>, String)> = rank_keys(&scales, &records, clock())
            .into_iter()
            .map(|k| (k.label, k.score, k.last_played))
            .collect();

        assert_eq!(
            keys,
            [
                ("G major".to_string(), Some(3), "2 weeks ago".to_string()),
                ("C major".to_string(), Some(9), "yesterday".to_string()),
                ("D major".to_string(), None, "not practised yet".to_string()),
            ]
        );
    }

    #[test]
    fn an_item_with_no_keys_ranks_no_keys() {
        let piece = practised(item("piece", "Arabesque"), 7, Some(8), 3);

        assert!(rank_keys(&piece, &PracticeRecords::new(), clock()).is_empty());
    }
}
