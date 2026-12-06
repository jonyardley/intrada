use crate::app::{Effect, Event};
use crate::domain::item::ItemKind;
use crate::domain::key::Key;
use crate::domain::metre::Metre;
use crate::model::Model;
use crate::validation;
use chrono::{DateTime, Utc};
use crux_core::Command;
use serde::{Deserialize, Serialize};

// ── Enums ──────────────────────────────────────────────────────────────

/// Completion status of a single setlist entry.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
#[cfg_attr(feature = "facet_typegen", repr(C))]
pub enum EntryStatus {
    /// Item was practised and time was recorded.
    Completed,
    /// Item was explicitly skipped (duration_secs = 0).
    Skipped,
    /// Session ended early before reaching this item (duration_secs = 0).
    NotAttempted,
}

/// Whether the session ran to completion or was ended early.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
#[cfg_attr(feature = "facet_typegen", repr(C))]
pub enum CompletionStatus {
    /// All items in the setlist were addressed (completed or skipped).
    Completed,
    /// Session was ended before all items were reached.
    EndedEarly,
}

/// Where the tempo rested during a play, in crotchets (#2107).
#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct TempoChange {
    pub at: DateTime<Utc>,
    pub tempo: u16,
    pub click_sounding: bool,
}

// ── Domain Types ───────────────────────────────────────────────────────

/// One stretch of an item played one way (#1739, #2246): what was played, as
/// against the entry's plan. Switching mid item closes the open play and opens
/// another, so an entry practised in C and then D holds two.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct Play {
    pub id: String,
    /// `None` is the written key, or no key.
    pub key: Option<Key>,
    /// Library variations; empty is plain.
    pub variation_ids: Vec<String>,
    pub started_at: DateTime<Utc>,
    pub seconds: u64,
    pub tempo_changes: Vec<TempoChange>,
    pub achieved_tempo: Option<u16>,
    pub click_pattern: Option<ClickState>,
    pub score: Option<u8>,
    pub away: Vec<Away>,
    /// What the musician wrote about this key or variation (#3004).
    #[serde(default)]
    pub note: Option<String>,
}

/// How a play is played: the key and the variations.
#[derive(Debug, Clone, PartialEq, Default)]
pub struct PlayWay {
    pub key: Option<Key>,
    pub variation_ids: Vec<String>,
}

impl PlayWay {
    pub(crate) fn is_same_way(&self, other: &PlayWay) -> bool {
        same_way(self.key, &self.variation_ids, other)
    }
}

/// The same key in either spelling, and set of variations, in any order.
fn same_way(key: Option<Key>, variation_ids: &[String], way: &PlayWay) -> bool {
    let sorted = |ids: &[String]| {
        let mut ids = ids.to_vec();
        ids.sort();
        ids
    };
    Key::same_or_written(key, way.key) && sorted(variation_ids) == sorted(&way.variation_ids)
}

impl Play {
    pub fn opened(way: PlayWay, started_at: DateTime<Utc>) -> Self {
        Self {
            id: ulid::Ulid::generate().to_string(),
            key: way.key,
            variation_ids: way.variation_ids,
            started_at,
            seconds: 0,
            tempo_changes: Vec::new(),
            achieved_tempo: None,
            click_pattern: None,
            score: None,
            away: Vec::new(),
            note: None,
        }
    }

    /// No variations; any key. The piece's own score reads only these (#50
    /// decision 6).
    pub fn is_plain_run_through(&self) -> bool {
        self.variation_ids.is_empty()
    }

    pub fn is_played(&self, way: &PlayWay) -> bool {
        same_way(self.key, &self.variation_ids, way)
    }

    pub(crate) fn way(&self) -> PlayWay {
        PlayWay {
            key: self.key,
            variation_ids: self.variation_ids.clone(),
        }
    }

    /// A play nobody practised: no mark and under five seconds. Time alone is
    /// not a record: the clock runs whether or not the musician played anything.
    /// A terminal transition drops these so a stray tap on the picker leaves no
    /// trace. The time bound is what separates a stray tap from a stretch that
    /// was genuinely played and simply not marked.
    pub fn is_incidental(&self) -> bool {
        self.score.is_none() && self.seconds < validation::MIN_PLAY_SECONDS
    }
}

/// What is planned for one item: enough to start practising it, and nothing
/// about how it went (#2582).
#[derive(Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct PlannedItem {
    pub item_id: String,
    pub item_type: ItemKind,
    pub intention: Option<String>,
    pub duration_secs: Option<u32>,
    /// Block grouping (building phase): entries pulled in alongside a piece via
    /// its related exercises share one `group_id`. A block is the contiguous run
    /// of entries with the same id; `None` = standalone.
    pub group_id: Option<String>,
    pub variation_ids: Vec<String>,
    /// `None` is the written key. The first play opens in it.
    pub key: Option<Key>,
    /// Today's keys from the plan, in order, each given an even share of
    /// `duration_secs` in the player (#3010). Never saved with the session.
    #[serde(default)]
    pub keys: Vec<Key>,
}

/// Today's keys ride the crash-recovery blob and the bridge, both bincode;
/// a synced session's JSON keeps its shape without them (#3010).
impl Serialize for PlannedItem {
    fn serialize<S: serde::Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        use serde::ser::SerializeStruct;
        let json = serializer.is_human_readable();
        let mut s = serializer.serialize_struct("PlannedItem", if json { 7 } else { 8 })?;
        s.serialize_field("item_id", &self.item_id)?;
        s.serialize_field("item_type", &self.item_type)?;
        s.serialize_field("intention", &self.intention)?;
        s.serialize_field("duration_secs", &self.duration_secs)?;
        s.serialize_field("group_id", &self.group_id)?;
        s.serialize_field("variation_ids", &self.variation_ids)?;
        s.serialize_field("key", &self.key)?;
        if json {
            s.skip_field("keys")?;
        } else {
            s.serialize_field("keys", &self.keys)?;
        }
        s.end()
    }
}

impl PlannedItem {
    pub fn new(item_id: &str, item_type: ItemKind) -> Self {
        Self {
            item_id: item_id.to_string(),
            item_type,
            intention: None,
            duration_secs: None,
            group_id: None,
            variation_ids: Vec::new(),
            key: None,
            keys: Vec::new(),
        }
    }
}

/// An individual item within a session's setlist: its plan beside what
/// happened.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct SetlistEntry {
    pub id: String,
    pub plan: PlannedItem,
    pub item_title: String,
    pub position: usize,
    pub duration_secs: u64,
    pub status: EntryStatus,
    pub notes: Option<String>,
    /// What was actually practised, in order. Empty for an entry never
    /// attempted; every practised entry has at least one, a piece included
    /// (#1739 decision 3).
    pub plays: Vec<Play>,
}

impl SetlistEntry {
    pub fn from_plan(id: String, position: usize, item_title: &str, plan: PlannedItem) -> Self {
        Self {
            id,
            plan,
            item_title: item_title.to_string(),
            position,
            duration_secs: 0,
            status: EntryStatus::NotAttempted,
            notes: None,
            plays: Vec::new(),
        }
    }

    pub fn play(&self, id: &str) -> Option<&Play> {
        self.plays.iter().find(|p| p.id == id)
    }

    /// A grouped piece leaves only with its block.
    pub fn removable(&self) -> bool {
        !(self.plan.item_type == ItemKind::Piece && self.plan.group_id.is_some())
    }

    pub fn open_play(&self) -> Option<&Play> {
        self.plays.last()
    }

    pub fn open_play_mut(&mut self) -> Option<&mut Play> {
        self.plays.last_mut()
    }

    /// The one place several marks collapse into one (#1739 decision 9): the
    /// mean of the plain full run-throughs that carry a score, rounded to
    /// nearest (#2246). A variation is not the piece.
    pub fn score_summary(&self) -> Option<u8> {
        rounded_mean(
            self.plays
                .iter()
                .filter(|p| p.is_plain_run_through())
                .filter_map(|p| p.score),
        )
    }
}

/// Scores averaged, a half rounding up (#2246).
pub(crate) fn rounded_mean(scores: impl Iterator<Item = u8>) -> Option<u8> {
    let (total, count) = scores.fold((0u32, 0u32), |(t, c), s| (t + u32::from(s), c + 1));
    (count > 0).then(|| ((total * 2 + count) / (count * 2)) as u8)
}

#[cfg(test)]
impl PracticeSession {
    pub(crate) fn fixture(id: &str) -> Self {
        let at = DateTime::<Utc>::from_timestamp(1_790_000_000, 0).expect("fixed time");
        Self {
            id: id.to_string(),
            entries: Vec::new(),
            session_notes: None,
            started_at: at,
            completed_at: at,
            total_duration_secs: 0,
            completion_status: CompletionStatus::Completed,
            session_score: None,
            capture_version: Some(CAPTURE_VERSION),
        }
    }
}

#[cfg(test)]
impl Play {
    pub(crate) fn fixture() -> Self {
        Self {
            id: "play-1".to_string(),
            key: None,
            variation_ids: Vec::new(),
            started_at: DateTime::<Utc>::from_timestamp(0, 0).expect("epoch"),
            seconds: 60,
            tempo_changes: Vec::new(),
            achieved_tempo: None,
            click_pattern: None,
            score: None,
            away: Vec::new(),
            note: None,
        }
    }
}

#[cfg(test)]
impl SetlistEntry {
    pub(crate) fn fixture() -> Self {
        Self::from_plan(
            "entry-1".to_string(),
            0,
            "Item",
            PlannedItem::new("item-1", ItemKind::Piece),
        )
    }
}

/// A completed practice session (persisted to localStorage).
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct PracticeSession {
    pub id: String,
    pub entries: Vec<SetlistEntry>,
    pub session_notes: Option<String>,
    pub started_at: DateTime<Utc>,
    pub completed_at: DateTime<Utc>,
    pub total_duration_secs: u64,
    pub completion_status: CompletionStatus,
    #[serde(default)]
    pub session_score: Option<u8>,
    /// What this record captures, stamped `CAPTURE_VERSION` on every save so
    /// later reads know which fields to trust; `None` before #2246.
    #[serde(default)]
    pub capture_version: Option<u32>,
}

/// 1: plays carry a key and variations (#2246).
pub const CAPTURE_VERSION: u32 = 1;

/// What the click was doing at the instant a play closed. Facts only: the
/// core rules on what they evidence (design-principles T16, #1761).
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct TempoReading {
    /// As displayed, in `click.metre.unit`; crotchets when `click` is `None`.
    pub bpm: u16,
    pub click_sounding: bool,
    pub click: Option<ClickState>,
}

impl TempoReading {
    pub(crate) fn silent() -> Self {
        Self {
            bpm: 120,
            click_sounding: false,
            click: None,
        }
    }
}

/// The item-complete sheet while it is open, kept in the crash-recovery copy
/// so a kill before Next reopens the sheet with its answers (#2137). `now` is
/// the instant `NextItem` closes the entry at; `reading` seeds the sheet's
/// unstamped tempo rows after a resume.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct ReflectionDraft {
    pub now: DateTime<Utc>,
    pub reading: TempoReading,
    pub answers: ReflectionAnswers,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
#[cfg_attr(feature = "facet_typegen", repr(C))]
pub enum BuilderRowRef {
    Entry { entry_id: String },
    Header { group_id: String },
    AddRelated { group_id: String },
}

/// What the sheet holds before Next. `SubmitReflection` writes them, so a
/// skipped sheet writes none of them.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq, Default)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct ReflectionAnswers {
    pub marks: Vec<DraftMark>,
    pub note: String,
    /// Only the rows set by hand; the rest reseed from their stamps.
    pub tempos: Vec<DraftTempo>,
    /// Only the rows whose key or variations were changed by hand.
    pub ways: Vec<DraftWay>,
    /// Only the rows with something written.
    pub notes: Vec<DraftNote>,
}

impl ReflectionAnswers {
    /// The key and variations the sheet says a play was in: drafted, else recorded.
    pub(crate) fn way_of(&self, play: &Play) -> PlayWay {
        self.ways.iter().find(|w| w.play_id == play.id).map_or_else(
            || play.way(),
            |w| PlayWay {
                key: w.key,
                variation_ids: w.variation_ids.clone(),
            },
        )
    }
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct DraftNote {
    pub play_id: String,
    pub note: String,
}

/// What a finish row says was played, in place of what the play recorded.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct DraftWay {
    pub play_id: String,
    pub key: Option<Key>,
    pub variation_ids: Vec<String>,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct DraftMark {
    pub play_id: String,
    pub score: u8,
}

/// `tempo` as displayed, in `click.metre.unit`.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct DraftTempo {
    pub play_id: String,
    pub tempo: u16,
    pub click: Option<ClickState>,
}

/// What the click was set to. Facts only, like `TempoReading`: the core
/// decides what they mean. The pattern never divides the tempo; the pulse
/// keeps its rate and `sounding` gates the beats.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq, Eq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct ClickState {
    pub metre: Metre,
    /// Bitmask over `metre.beats`, LSB = beat 1. Fixed width and cheap to mask.
    pub sounding: u16,
}

// ── Transient State Types ──────────────────────────────────────────────

/// State during setlist assembly (Building phase). No `Default`: a build
/// starts from `fresh_building`, or it drops the preferred length (#1736).
#[derive(Debug, Clone)]
pub struct BuildingSession {
    pub entries: Vec<SetlistEntry>,
    /// Today's length, copied from the preference when the build starts and
    /// carried onto `ActiveSession` for the countdown (#2789, reversing #1736).
    pub length_mins: Option<u16>,
    /// Seeded from today's plan, so its start uses up today's ticks (#3008).
    pub from_plan: bool,
}

/// State during active practice (Active phase).
/// Persisted for crash recovery under a shell key built from `BLOB_VERSION`.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct ActiveSession {
    pub id: String,
    pub entries: Vec<SetlistEntry>,
    pub current_index: usize,
    pub current_item_started_at: DateTime<Utc>,
    pub session_started_at: DateTime<Utc>,
    /// `Some` while the item-complete sheet is open on the current entry.
    pub reflection: Option<ReflectionDraft>,
    /// Today's length; the clock counts down from it and `None` counts up (#2789).
    pub length_mins: Option<u16>,
    /// When an item runs over, the rest shrink to end on time (#3011).
    pub finish_on_time: bool,
}

const RETIRED_BLOB_VERSION_MAX: u32 = 14;
const _: () = assert!(ActiveSession::BLOB_VERSION > RETIRED_BLOB_VERSION_MAX);

impl ActiveSession {
    /// The crash-recovery blob is positional bincode, so a build reads only a
    /// blob of its own shape. The shell names its storage key by this number,
    /// so a shape change bumps it here and nowhere else (#1116). Versions 1 to
    /// 14 named earlier shapes and are never reused.
    pub const BLOB_VERSION: u32 = 15;

    /// `entries` is never empty during an active session, so this indexes
    /// unconditionally rather than returning an `Option`.
    pub fn current_entry(&self) -> &SetlistEntry {
        let idx = self.current_index.min(self.entries.len() - 1);
        &self.entries[idx]
    }
}

/// State during post-session review (Summary phase).
#[derive(Debug, Clone)]
pub struct SummarySession {
    pub id: String,
    pub entries: Vec<SetlistEntry>,
    pub session_started_at: DateTime<Utc>,
    pub session_ended_at: DateTime<Utc>,
    pub session_notes: Option<String>,
    pub completion_status: CompletionStatus,
    pub session_score: Option<u8>,
}

/// The lifecycle state of a session in the core Model.
#[derive(Debug, Clone, Default)]
pub enum SessionStatus {
    #[default]
    Idle,
    Building(BuildingSession),
    Active(Box<ActiveSession>),
    Summary(SummarySession),
}

// ── Events ─────────────────────────────────────────────────────────────

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
#[cfg_attr(feature = "facet_typegen", repr(C))]
pub enum SessionEvent {
    // === Building Phase ===
    StartBuilding,
    SetEntryIntention {
        entry_id: String,
        intention: Option<String>,
    },
    /// Set or clear the planned duration for an entry during building phase.
    /// `None` clears the planned duration; `Some(secs)` sets it (range: 60 to 3600).
    SetEntryDuration {
        entry_id: String,
        duration_secs: Option<u32>,
    },
    /// Today's length for the session being built; `None` switches it off.
    /// Never changes the musician's preferred length.
    SetSessionLength {
        length_mins: Option<u16>,
    },
    AddToSetlist {
        item_id: String,
    },
    /// One-tap "Practise this": from Idle, start building seeded with the
    /// item (a piece brings its related exercises, as `AddToSetlist`).
    StartBuildingWith {
        item_id: String,
    },
    RemoveFromSetlist {
        entry_id: String,
    },
    /// Move the unit holding `entry_id` (its whole block, or the entry alone)
    /// to a unit position, clamped to the end (#1957).
    MoveUnit {
        entry_id: String,
        new_position: usize,
    },
    /// Move a related exercise among its block's related exercises; the
    /// anchor piece stays last (#1957).
    MoveRelated {
        entry_id: String,
        new_position: usize,
    },
    /// A row dropped in the builder's list, between `after` and `before` as the
    /// list shows them once it is lifted out (#2231). A drop that changes
    /// nothing is not an error.
    MoveRow {
        moved: BuilderRowRef,
        before: Option<BuilderRowRef>,
        after: Option<BuilderRowRef>,
    },
    /// Drop a block's related exercises, keeping the piece (becomes standalone).
    KeepOnlyPiece {
        group_id: String,
    },
    /// Dissolve a block: its entries stay in place but become standalone.
    UngroupBlock {
        group_id: String,
    },
    /// Dissolve every block.
    UngroupAllBlocks,
    /// Remove a whole block (piece + its related exercises).
    RemoveBlock {
        group_id: String,
    },
    /// Add one more exercise into an already-present block, positioned before
    /// the block's anchor piece. Membership is binary, same idempotency as
    /// `AddToSetlist` (#939): re-adding a present item is a no-op.
    AddExerciseToBlock {
        group_id: String,
        item_id: String,
    },
    StartSession {
        now: DateTime<Utc>,
    },
    CancelBuilding,

    // === Active Phase ===
    /// Stamp the current entry's open play with its real duration and tempo
    /// ahead of the terminal transition, so the sheet's mark control can tell
    /// a play that will survive from one about to be dropped (#1758) and its
    /// rows can prefill from the stamp (#1761). The shell must send this `now`
    /// and `reading` again on the `NextItem` that follows: see `NextItem`'s
    /// own doc for what a fresher instant there invalidates.
    PrepareReflection {
        now: DateTime<Utc>,
        reading: TempoReading,
    },
    /// `now` closes the finished entry and must be `PrepareReflection`'s own
    /// instant when a reflection sheet came first, or its prediction goes
    /// stale (#1758). `next_item_started_at` starts the next entry's clock
    /// and first play; it should be a fresh instant taken when the shell
    /// actually advances, or the sheet's own dwell time reads as practice on
    /// the item that follows. On the last item this finishes the session.
    NextItem {
        now: DateTime<Utc>,
        next_item_started_at: DateTime<Utc>,
        reading: TempoReading,
    },
    /// Carries no reading: a skipped entry keeps no tempo (#1761 rule 7).
    SkipItem {
        now: DateTime<Utc>,
    },
    EndSessionEarly {
        now: DateTime<Utc>,
        reading: TempoReading,
    },
    /// Close the open play and open another played this way (#1739 decision
    /// 6, #2246). Changing nothing writes nothing. Active phase only.
    SwitchPlay {
        entry_id: String,
        key: Option<Key>,
        variation_ids: Vec<String>,
        now: DateTime<Utc>,
        reading: TempoReading,
    },
    /// Replace the open sheet's answers, whole, and save them for crash
    /// recovery (#2137). Refused whole without an open sheet or when any
    /// answer fails validation. `last_error` is left alone, since the
    /// sheet shows its refusal on Next.
    UpdateReflectionDraft {
        answers: ReflectionAnswers,
    },

    // === Summary Phase ===
    UpdateEntryNotes {
        entry_id: String,
        notes: Option<String>,
    },
    /// `play_id` names the row of the item-complete sheet being marked, and
    /// must belong to `entry_id` (#1739).
    UpdateEntryScore {
        entry_id: String,
        play_id: String,
        score: Option<u8>,
    },
    /// The manual path for a tempo: the click's evidence lands as a play
    /// closes (#1761 rule 5). `tempo` is as displayed, in `click.metre.unit`
    /// beats per minute, and normalised to crotchets before it is stored
    /// (#1499); `click` is never stored. A number the musician did not set
    /// writes nothing, and `None` clears the tempo and its pattern. `play_id`
    /// names the row, as `UpdateEntryScore`.
    UpdateEntryTempo {
        entry_id: String,
        play_id: String,
        tempo: Option<u16>,
        user_set: bool,
        click: Option<ClickState>,
    },
    UpdateSessionNotes {
        notes: Option<String>,
    },
    SaveSession {
        now: DateTime<Utc>,
    },
    DiscardSession,

    // === Recovery ===
    RecoverSession {
        session: ActiveSession,
        now: DateTime<Utc>,
    },

    // === History ===
    UpdateSessionScore {
        score: Option<u8>,
    },

    // === Active Phase, appended (#2107) ===
    /// The click's tempo moved. A change under two seconds after the last
    /// replaces it, so a stepper climb keeps where it rested and the core
    /// needs no timer.
    TempoChanged {
        now: DateTime<Utc>,
        reading: TempoReading,
    },
    /// The shell found a practice saved by an older build, whose shape this
    /// one cannot read, and deleted it (#2246).
    RetiredSessionFound,

    // === v0.17 record (#2249), appended ===
    /// Plan the variations and key the item was last played on.
    ApplyLastTime {
        entry_id: String,
    },
    WentAway {
        at: DateTime<Utc>,
    },
    CameBack {
        at: DateTime<Utc>,
    },
    LeaveAwayOut,

    // === Builder rules (#2393), appended ===
    /// The entry's variations, in order; empty clears. Building only.
    SetEntryVariations {
        entry_id: String,
        variation_ids: Vec<String>,
    },
    // === The rest of #2249, appended ===
    /// The finish sheet's confirm, sent after `NextItem` like the marks.
    /// `play_id` must belong to `entry_id`; the same way writes nothing.
    UpdatePlayWay {
        entry_id: String,
        play_id: String,
        key: Option<Key>,
        variation_ids: Vec<String>,
    },
    /// The item-complete sheet's Next (#2230): closes the entry at the open
    /// draft's instant and reading, then writes the answers. Any refused
    /// answer refuses the whole submit and leaves the entry current.
    SubmitReflection {
        next_item_started_at: DateTime<Utc>,
        answers: ReflectionAnswers,
    },

    // === Saved sessions (#2581), appended ===
    /// Takes a saved session out of the history; `UndoDelete` brings it back.
    DeleteSaved {
        session_id: String,
        now: DateTime<Utc>,
    },
    /// Puts back the session the last `DeleteSaved` took out.
    UndoDelete {
        now: DateTime<Utc>,
    },
    /// The undo banner was closed, so the last delete stands.
    DismissUndoDelete,

    // === Plan from time (#3007), appended ===
    /// The length picked on Practice, any whole minutes within the range;
    /// held until the app closes, never saved.
    SetPlanLength {
        length_mins: u16,
    },
    /// Practice's Start: from Idle, seed the plan and start playing it. Only
    /// `now`: the core re-derives the plan, which depends on the clock.
    StartPlannedSession {
        now: DateTime<Utc>,
    },
    /// A change to the plan: from Idle, seed the builder with it. The builder
    /// never re-plans, so a length change there keeps the entries.
    EditPlannedSession {
        now: DateTime<Utc>,
    },

    // === Today's keys (#3008), appended ===
    /// Ticks for one plan row, kept until a start from the plan or the next day.
    SetTodaysKeys {
        item_id: String,
        keys: Vec<Key>,
        now: DateTime<Utc>,
    },

    // === Minutes against the length (#3009), appended ===
    /// Scale the timed rows down to today's length. Building only; a plan
    /// that is not over is left alone.
    TrimToFit,
    /// Scale the timed rows up to today's length. Building only; a plan that
    /// is not under is left alone.
    StretchToFit,
    /// Add the ranked items not yet planned, each at its usual minutes, while
    /// they fit the minutes left. Building only.
    FillWithSuggestions {
        now: DateTime<Utc>,
    },
    /// No longer sent (#3112); kept for its place on the wire.
    DropLastItem,

    // === Today's minutes (#3089), appended ===
    /// Minutes for one plan row, for today only; the item's usual time is left
    /// alone. Kept until a start from the plan or the next day.
    SetTodaysMinutes {
        item_id: String,
        minutes: u32,
        now: DateTime<Utc>,
    },

    // === Pause (#1000), appended ===
    /// Stop the item and session clocks; the paused time is left out.
    Pause {
        at: DateTime<Utc>,
    },
    Resume {
        at: DateTime<Utc>,
    },

    // === Overrun (#3011), appended ===
    /// The item-complete switch: shorten what is left to end on time, or not.
    SetFinishOnTime {
        on: bool,
    },

    // === Back from item complete (#3116), appended ===
    /// Back to the item (#3116): a play opens at `now`, so the sheet's time is not practice.
    ResumeFromReflection {
        now: DateTime<Utc>,
    },

    // === Length to the plan (#3112), appended ===
    /// Only lengthens: shortening the session is Trim to fit's job.
    SetLengthToPlan,

    // === Several keys for one item (#3104), appended ===
    /// The keys ticked for one entry, in order; `None` is the written key and
    /// empty falls back to it. Building only; any key is valid.
    SetEntryKeys {
        entry_id: String,
        keys: Vec<Option<Key>>,
    },

    // === Go back (#3066), appended ===
    /// Back to the key before the open one, else the item before; the time
    /// left behind stays where it was recorded. Refused while the sheet is up.
    GoBack {
        now: DateTime<Utc>,
        reading: TempoReading,
    },
}

mod active;
mod building;
#[cfg(test)]
mod fit_tests;
mod live;
mod overrun;
mod plays;
mod record;
#[cfg(test)]
mod record_tests;
mod saved;
#[cfg(test)]
mod score_tests;
mod shares;
mod summary;
#[cfg(test)]
mod tests;

use building::Fitting;
pub(crate) use building::{
    item_reads_as, last_score, last_time, opening_way, played_key, reads_as, sheet_start_score,
    DEFAULT_START_SCORE,
};
pub use record::Away;
pub(crate) use record::*;
pub(crate) use saved::{forget_restored_delete, undo_offer};

pub(crate) use active::can_go_back;
use active::written_key_as_none;
use plays::record_tempo_change;

pub(crate) const RETIRED_SESSION_NOTICE: &str =
    "A practice left open before the update couldn't be picked up again.";

pub(crate) use overrun::{finish_on_time, planned_secs};
pub(crate) use plays::{item_seconds, play_would_survive_drop};
pub(crate) use shares::{key_shares, next_share};
pub(crate) use summary::{save_acknowledged, save_refused};

// ── Event Handler ──────────────────────────────────────────────────────

pub fn handle_session_event(event: SessionEvent, model: &mut Model) -> Command<Effect, Event> {
    match event {
        // ── Building Phase ─────────────────────────────────────────
        SessionEvent::StartBuilding => building::start_building(model),

        SessionEvent::SetEntryIntention {
            entry_id,
            intention,
        } => building::set_entry_intention(model, entry_id, intention),

        SessionEvent::SetEntryDuration {
            entry_id,
            duration_secs,
        } => building::set_entry_duration(model, entry_id, duration_secs),

        SessionEvent::SetSessionLength { length_mins } => {
            building::set_session_length(model, length_mins)
        }

        SessionEvent::StartBuildingWith { item_id } => {
            building::start_building_with(model, item_id)
        }

        SessionEvent::AddToSetlist { item_id } => building::add_to_setlist(model, item_id),

        SessionEvent::RemoveFromSetlist { entry_id } => {
            building::remove_from_setlist(model, entry_id)
        }

        SessionEvent::MoveUnit {
            entry_id,
            new_position,
        } => building::move_unit(model, &entry_id, new_position),

        SessionEvent::MoveRelated {
            entry_id,
            new_position,
        } => building::move_related(model, &entry_id, new_position),

        SessionEvent::MoveRow {
            moved,
            before,
            after,
        } => building::move_row(model, &moved, before.as_ref(), after.as_ref()),

        SessionEvent::KeepOnlyPiece { group_id } => building::keep_only_piece(model, group_id),

        SessionEvent::UngroupBlock { group_id } => building::ungroup_block(model, group_id),

        SessionEvent::UngroupAllBlocks => building::ungroup_all_blocks(model),

        SessionEvent::RemoveBlock { group_id } => building::remove_block(model, group_id),

        SessionEvent::AddExerciseToBlock { group_id, item_id } => {
            building::add_exercise_to_block(model, group_id, item_id)
        }

        SessionEvent::StartSession { now } => building::start_session(model, now),

        SessionEvent::CancelBuilding => building::cancel_building(model),

        // ── Active Phase ───────────────────────────────────────────
        SessionEvent::PrepareReflection { now, reading } => {
            active::prepare_reflection(model, now, reading)
        }

        SessionEvent::NextItem {
            now,
            next_item_started_at,
            reading,
        } => active::next_item(model, now, next_item_started_at, reading),

        SessionEvent::SkipItem { now } => active::skip_item(model, now),

        SessionEvent::GoBack { now, reading } => active::go_back(model, now, reading),

        SessionEvent::EndSessionEarly { now, reading } => {
            active::end_session_early(model, now, reading)
        }

        SessionEvent::TempoChanged { now, reading } => record_tempo_change(model, now, &reading),

        SessionEvent::SwitchPlay {
            entry_id,
            key,
            variation_ids,
            now,
            reading,
        } => {
            let way = PlayWay { key, variation_ids };
            active::switch_play(model, entry_id, way, now, reading)
        }

        SessionEvent::RetiredSessionFound => {
            model.raise_notice(RETIRED_SESSION_NOTICE);
            crux_core::render::render()
        }

        SessionEvent::UpdateReflectionDraft { answers } => {
            active::update_reflection_draft(model, answers)
        }

        SessionEvent::SubmitReflection {
            next_item_started_at,
            answers,
        } => active::submit_reflection(model, next_item_started_at, answers),

        SessionEvent::ApplyLastTime { entry_id } => building::apply_last_time(model, entry_id),

        SessionEvent::WentAway { at } => live::went_away(model, at),

        SessionEvent::CameBack { at } => live::came_back(model, at),

        SessionEvent::LeaveAwayOut => live::leave_away_out(model),

        SessionEvent::SetEntryVariations {
            entry_id,
            variation_ids,
        } => building::set_entry_variations(model, entry_id, variation_ids),

        SessionEvent::SetEntryKeys { entry_id, keys } => {
            building::set_entry_keys(model, entry_id, keys)
        }

        SessionEvent::UpdatePlayWay {
            entry_id,
            play_id,
            key,
            variation_ids,
        } => {
            let way = PlayWay { key, variation_ids };
            summary::update_play_way(model, entry_id, play_id, way)
        }

        // ── Entry Updates (Active or Summary) ──────────────────────
        // Accepted in both phases so the mid-session reflection sheet can record
        // as the user moves on. Invariant: only Completed entries can be scored.
        SessionEvent::UpdateEntryScore {
            entry_id,
            play_id,
            score,
        } => summary::update_entry_score(model, entry_id, play_id, score),

        SessionEvent::UpdateEntryTempo {
            entry_id,
            play_id,
            tempo,
            user_set,
            click,
        } => summary::update_entry_tempo(model, entry_id, play_id, tempo, user_set, click),

        SessionEvent::UpdateEntryNotes { entry_id, notes } => {
            summary::update_entry_notes(model, entry_id, notes)
        }

        SessionEvent::UpdateSessionNotes { notes } => summary::update_session_notes(model, notes),

        SessionEvent::UpdateSessionScore { score } => summary::update_session_score(model, score),

        SessionEvent::SaveSession { now } => summary::save_session(model, now),

        SessionEvent::DiscardSession => summary::discard_session(model),

        // ── Recovery ───────────────────────────────────────────────
        SessionEvent::RecoverSession { session, now } => {
            active::recover_session(model, session, now)
        }

        // ── Saved sessions ─────────────────────────────────────────
        SessionEvent::DeleteSaved { session_id, now } => saved::delete(model, session_id, now),
        SessionEvent::UndoDelete { now } => saved::undo_delete(model, now),
        SessionEvent::DismissUndoDelete => saved::dismiss_undo(model),

        SessionEvent::SetPlanLength { length_mins } => {
            building::set_plan_length(model, length_mins)
        }
        SessionEvent::StartPlannedSession { now } => building::start_planned_session(model, now),
        SessionEvent::EditPlannedSession { now } => building::edit_planned_session(model, now),
        SessionEvent::SetTodaysKeys { item_id, keys, now } => {
            building::set_todays_keys(model, item_id, keys, now)
        }
        SessionEvent::TrimToFit => building::fit_to_length(model, Fitting::Trim),
        SessionEvent::StretchToFit => building::fit_to_length(model, Fitting::Stretch),
        SessionEvent::FillWithSuggestions { now } => building::fill_with_suggestions(model, now),
        SessionEvent::DropLastItem => crux_core::render::render(),
        SessionEvent::SetLengthToPlan => building::set_length_to_plan(model),
        SessionEvent::SetTodaysMinutes {
            item_id,
            minutes,
            now,
        } => building::set_todays_minutes(model, item_id, minutes, now),

        SessionEvent::Pause { at } => live::pause(model, at),

        SessionEvent::Resume { at } => live::resume(model, at),

        SessionEvent::SetFinishOnTime { on } => overrun::set_finish_on_time(model, on),

        SessionEvent::ResumeFromReflection { now } => active::resume_from_reflection(model, now),
    }
}
