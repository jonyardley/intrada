use super::*;
use crate::domain::item::Item;
use crate::domain::key::Key;

/// The open play's time is the shell's to tick (#3010).
#[derive(Debug, Clone, PartialEq)]
pub(crate) struct KeyShare {
    pub key: Key,
    pub share_secs: u32,
    pub closed_secs: u64,
    pub current: bool,
}

impl KeyShare {
    fn used_up(&self) -> bool {
        self.closed_secs >= u64::from(self.share_secs)
    }
}

fn share_secs(plan: &PlannedItem, planned_secs: Option<u32>) -> Option<u32> {
    let count = u32::try_from(plan.keys.len()).ok().filter(|n| *n > 1)?;
    planned_secs
        .map(|secs| secs / count)
        .filter(|secs| *secs > 0)
}

/// A key counts all its plays on the item, so going back uses what is left of its share (#3010).
/// `planned_secs` is the entry's time after any overrun trim (#3011).
pub(crate) fn key_shares(
    entry: &SetlistEntry,
    planned_secs: Option<u32>,
    item: &Item,
    sheet_open: bool,
) -> Vec<KeyShare> {
    let Some(share) = share_secs(&entry.plan, planned_secs) else {
        return Vec::new();
    };
    let last = entry.plays.last();
    let closed = match entry.plays.split_last() {
        Some((_, before)) if !sheet_open => before,
        _ => &entry.plays[..],
    };
    let last_key = last.and_then(|p| played_key(item, p.key));
    let current = last_key.and_then(|o| entry.plan.keys.iter().position(|k| k.same_key(&o)));
    entry
        .plan
        .keys
        .iter()
        .enumerate()
        .map(|(i, key)| KeyShare {
            key: *key,
            share_secs: share,
            closed_secs: closed
                .iter()
                .filter(|p| played_key(item, p.key).is_some_and(|k| k.same_key(key)))
                .fold(0u64, |sum, p| sum.saturating_add(p.seconds)),
            current: current == Some(i),
        })
        .collect()
}

pub(crate) fn next_share(shares: &[KeyShare]) -> Option<usize> {
    let at = shares.iter().position(|s| s.current)?;
    shares
        .iter()
        .enumerate()
        .skip(at + 1)
        .find(|(_, s)| !s.used_up())
        .map(|(i, _)| i)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn key(name: &str) -> Key {
        Key::parse(name).expect("a key")
    }

    fn scales() -> Item {
        let mut item = Item::fixture("item-1");
        item.key = None;
        item.keys = vec![key("C major"), key("G major"), key("D major")];
        item
    }

    fn entry(minutes: u32, keys: &[&str], plays: &[(&str, u64)]) -> SetlistEntry {
        let mut entry = SetlistEntry::fixture();
        entry.plan.duration_secs = Some(minutes * 60);
        entry.plan.keys = keys.iter().map(|k| key(k)).collect();
        entry.plays = plays
            .iter()
            .map(|(k, seconds)| Play {
                key: Some(key(k)),
                seconds: *seconds,
                ..Play::fixture()
            })
            .collect();
        entry
    }

    #[test]
    fn nine_minutes_over_three_keys_is_three_minutes_each() {
        let e = entry(9, &["C major", "G major", "D major"], &[("C major", 0)]);
        let shares = key_shares(&e, e.plan.duration_secs, &scales(), false);
        assert_eq!(
            shares.iter().map(|s| s.share_secs).collect::<Vec<_>>(),
            vec![180, 180, 180]
        );
        assert_eq!(
            shares.iter().map(|s| s.current).collect::<Vec<_>>(),
            vec![true, false, false]
        );
    }

    #[test]
    fn one_key_or_no_minutes_gives_no_shares() {
        let one = entry(9, &["C major"], &[("C major", 0)]);
        assert!(key_shares(&one, one.plan.duration_secs, &scales(), false).is_empty());
        let mut unplanned = entry(9, &["C major", "G major"], &[("C major", 0)]);
        unplanned.plan.duration_secs = None;
        assert!(key_shares(&unplanned, unplanned.plan.duration_secs, &scales(), false).is_empty());
    }

    #[test]
    fn next_is_the_key_after_the_open_one() {
        let e = entry(9, &["C major", "G major", "D major"], &[("C major", 0)]);
        let shares = key_shares(&e, e.plan.duration_secs, &scales(), false);
        assert_eq!(next_share(&shares), Some(1));
    }

    #[test]
    fn next_skips_a_used_share() {
        let e = entry(
            9,
            &["C major", "G major", "D major"],
            &[("G major", 180), ("C major", 0)],
        );
        let shares = key_shares(&e, e.plan.duration_secs, &scales(), false);
        assert_eq!(next_share(&shares), Some(2));
    }

    #[test]
    fn the_last_key_has_no_next() {
        let e = entry(
            9,
            &["C major", "G major", "D major"],
            &[("C major", 180), ("G major", 180), ("D major", 0)],
        );
        assert_eq!(
            next_share(&key_shares(&e, e.plan.duration_secs, &scales(), false)),
            None
        );
    }

    #[test]
    fn going_back_to_a_key_counts_its_earlier_plays() {
        let e = entry(
            9,
            &["C major", "G major", "D major"],
            &[("C major", 100), ("G major", 50), ("C major", 0)],
        );
        let shares = key_shares(&e, e.plan.duration_secs, &scales(), false);
        assert_eq!(shares[0].closed_secs, 100);
        assert!(shares[0].current);
        assert_eq!(shares[1].closed_secs, 50);
    }

    #[test]
    fn plays_in_the_written_key_count_against_its_share() {
        let mut item = scales();
        item.key = Some(key("C major"));
        let mut e = entry(
            9,
            &["C major", "G major", "D major"],
            &[("C major", 100), ("G major", 50), ("C major", 0)],
        );
        e.plays[0].key = None;
        e.plays[2].key = None;
        let shares = key_shares(&e, e.plan.duration_secs, &item, false);
        assert!(shares[0].current);
        assert_eq!(shares[0].closed_secs, 100);
        assert_eq!(shares[1].closed_secs, 50);
        assert_eq!(next_share(&shares), Some(1));
    }

    #[test]
    fn a_key_off_today_leaves_the_shares_alone_and_offers_no_next() {
        let e = entry(
            9,
            &["C major", "G major"],
            &[("C major", 60), ("D major", 0)],
        );
        let shares = key_shares(&e, e.plan.duration_secs, &scales(), false);
        assert!(shares.iter().all(|s| !s.current));
        assert_eq!(shares[0].closed_secs, 60);
        assert_eq!(next_share(&shares), None);
    }
}
