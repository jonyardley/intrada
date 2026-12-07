use super::plays::*;
use super::*;
use crate::app::{Effect, Event};
use crate::domain::item::{Item, ItemKind};
use crate::domain::key::Key;
use crate::error::LibraryError;
use crate::model::Model;
use crate::validation;
use chrono::{DateTime, Utc};
use crux_core::Command;
use std::collections::HashSet;

pub(super) fn create_entry(
    item_id: &str,
    item_title: &str,
    item_type: ItemKind,
    position: usize,
) -> SetlistEntry {
    SetlistEntry::from_plan(
        ulid::Ulid::generate().to_string(),
        position,
        item_title,
        PlannedItem::new(item_id, item_type),
    )
}

/// The key a new plan starts on: the written key, stored as `None`, else the
/// item's first key (#2788).
pub(crate) fn opening_key(item: &Item) -> Option<Key> {
    if item.key.is_some() {
        None
    } else {
        item.keys.first().copied()
    }
}

/// The key a play or plan with no key reads as: the written key, else the
/// item's first key; storage keeps `None` (#2788).
pub(crate) fn reads_as(item: &Item, key: Option<Key>) -> Option<Key> {
    key.or_else(|| opening_key(item))
}

pub(crate) fn item_reads_as(model: &Model, item_id: &str, key: Option<Key>) -> Option<Key> {
    match model.items.iter().find(|i| i.id == item_id) {
        Some(item) => reads_as(item, key),
        None => key,
    }
}

/// Spelt out, unlike `reads_as`, so the written key can match one of today's keys (#3010).
pub(crate) fn played_key(item: &Item, key: Option<Key>) -> Option<Key> {
    key.or(item.key).or_else(|| item.keys.first().copied())
}

pub(super) fn reindex_entries(entries: &mut [SetlistEntry]) {
    for (i, entry) in entries.iter_mut().enumerate() {
        entry.position = i;
    }
}

/// Partition entries into ordered units: a contiguous run sharing a `Some`
/// `group_id` is one unit (a block); every `None` entry is its own unit.
pub(super) fn into_units(entries: Vec<SetlistEntry>) -> Vec<Vec<SetlistEntry>> {
    let mut units: Vec<Vec<SetlistEntry>> = Vec::new();
    for entry in entries {
        match &entry.plan.group_id {
            Some(g) => {
                let extends = units
                    .last()
                    .and_then(|u| u.first())
                    .and_then(|e| e.plan.group_id.as_deref())
                    == Some(g.as_str());
                if extends {
                    units.last_mut().expect("checked above").push(entry);
                } else {
                    units.push(vec![entry]);
                }
            }
            None => units.push(vec![entry]),
        }
    }
    units
}

/// Clear the `group_id` of any block left without its anchor piece. A block
/// only means "this piece's warm-up", so when the piece goes the related
/// exercises become standalone (§7.4 dissolve).
pub(super) fn dissolve_pieceless_groups(entries: &mut [SetlistEntry]) {
    let anchored: std::collections::HashSet<&str> = entries
        .iter()
        .filter(|e| e.plan.item_type == ItemKind::Piece)
        .filter_map(|e| e.plan.group_id.as_deref())
        .collect();
    let orphans: std::collections::HashSet<String> = entries
        .iter()
        .filter_map(|e| e.plan.group_id.clone())
        .filter(|g| !anchored.contains(g.as_str()))
        .collect();
    for entry in entries.iter_mut() {
        if entry
            .plan
            .group_id
            .as_deref()
            .is_some_and(|g| orphans.contains(g))
        {
            entry.plan.group_id = None;
        }
    }
}

fn fresh_building(model: &Model) -> BuildingSession {
    BuildingSession {
        entries: Vec::new(),
        length_mins: model.practice_defaults.length_mins(),
        from_plan: false,
        hand_timed: HashSet::new(),
    }
}

pub(super) fn start_building(model: &mut Model) -> Command<Effect, Event> {
    if !matches!(model.session_status, SessionStatus::Idle) {
        model.raise_error("A practice is already in progress".to_string());
        return crux_core::render::render();
    }
    model.session_status = SessionStatus::Building(fresh_building(model));
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn set_entry_intention(
    model: &mut Model,
    entry_id: String,
    intention: Option<String>,
) -> Command<Effect, Event> {
    let intention = intention
        .map(|text| text.trim().to_string())
        .filter(|text| !text.is_empty());
    let check = validation::validate_intention(&intention);
    set_planned(model, &entry_id, check, |entry| {
        entry.plan.intention = intention
    })
}

pub(super) fn set_entry_duration(
    model: &mut Model,
    entry_id: String,
    duration_secs: Option<u32>,
) -> Command<Effect, Event> {
    let check = validation::validate_planned_duration(&duration_secs);
    let valid = check.is_ok();
    let command = set_planned(model, &entry_id, check, |entry| {
        entry.plan.duration_secs = duration_secs;
    });
    if let SessionStatus::Building(ref mut building) = model.session_status {
        if valid && building.entries.iter().any(|e| e.id == entry_id) {
            if duration_secs.is_some() {
                building.hand_timed.insert(entry_id);
            } else {
                building.hand_timed.remove(&entry_id);
            }
        }
    }
    command
}

pub(super) fn set_entry_variations(
    model: &mut Model,
    entry_id: String,
    variation_ids: Vec<String>,
) -> Command<Effect, Event> {
    let check = validation::validate_variation_ids(model, &variation_ids);
    set_planned(model, &entry_id, check, |entry| {
        entry.plan.variation_ids = variation_ids;
    })
}

pub(super) fn set_entry_keys(
    model: &mut Model,
    entry_id: String,
    keys: Vec<Option<Key>>,
) -> Command<Effect, Event> {
    let item_id = entry_for_plan(model, &entry_id).map(|e| e.plan.item_id.clone());
    let written = item_id
        .as_deref()
        .and_then(|id| model.items.iter().find(|i| i.id == id))
        .and_then(|i| i.key);
    let mut ticked: Vec<Key> = Vec::new();
    for key in keys.into_iter().filter_map(|k| k.or(written)) {
        if !ticked.iter().any(|k| k.same_key(&key)) {
            ticked.push(key);
        }
    }
    let first = item_id
        .as_deref()
        .and_then(|id| written_key_as_none(model, id, ticked.first().copied()));
    set_planned(model, &entry_id, Ok(()), |entry| {
        entry.plan.key = first;
        entry.plan.keys = ticked;
    })
}

/// Each way's latest score for the item, most recent session first: a key
/// with a variation is its own way, apart from the plain key (#3004).
fn last_scores(model: &Model, item_id: &str) -> Vec<(PlayWay, u8)> {
    let mut sessions: Vec<&PracticeSession> = model
        .sessions
        .iter()
        .filter(|s| s.entries.iter().any(|e| e.plan.item_id == item_id))
        .collect();
    sessions.sort_by_key(|s| std::cmp::Reverse(s.started_at));
    let mut latest: Vec<(PlayWay, u8)> = Vec::new();
    let plays = sessions.into_iter().flat_map(|s| {
        s.entries
            .iter()
            .filter(|e| e.plan.item_id == item_id)
            .flat_map(|e| e.plays.iter())
            .rev()
    });
    for play in plays {
        let Some(score) = play.score else { continue };
        let way = score_way(model, item_id, &play.way());
        if !latest.iter().any(|(w, _)| w.is_same_way(&way)) {
            latest.push((way, score));
        }
    }
    latest
}

/// The written key in either form, and no key, read as one.
fn score_way(model: &Model, item_id: &str, way: &PlayWay) -> PlayWay {
    PlayWay {
        key: item_reads_as(model, item_id, written_key_as_none(model, item_id, way.key)),
        variation_ids: way.variation_ids.clone(),
    }
}

pub(crate) fn last_score(model: &Model, item_id: &str, way: &PlayWay) -> Option<u8> {
    let way = score_way(model, item_id, way);
    last_scores(model, item_id)
        .into_iter()
        .find(|(w, _)| w.is_same_way(&way))
        .map(|(_, score)| score)
}

pub(crate) const DEFAULT_START_SCORE: u8 = 5;

/// Last time's score this way, else the item's other keys' last plain scores
/// averaged (variations left out, decided on #3004), else the middle.
pub(crate) fn start_score(model: &Model, item_id: &str, way: &PlayWay) -> u8 {
    let scores = last_scores(model, item_id);
    let way = score_way(model, item_id, way);
    scores
        .iter()
        .find(|(w, _)| w.is_same_way(&way))
        .map(|(_, score)| *score)
        .or_else(|| {
            rounded_mean(
                scores
                    .iter()
                    .filter(|(w, _)| w.variation_ids.is_empty())
                    .map(|(_, score)| *score),
            )
        })
        .unwrap_or(DEFAULT_START_SCORE)
}

// A scored play keeps its own; an unscored one takes today's in its way (#3066).
pub(crate) fn sheet_start_score(
    model: &Model,
    entry: &SetlistEntry,
    play: &Play,
    way: &PlayWay,
) -> u8 {
    if let Some(score) = play.score {
        return score;
    }
    let item_id = &entry.plan.item_id;
    let wanted = score_way(model, item_id, way);
    entry
        .plays
        .iter()
        .rev()
        .filter(|p| score_way(model, item_id, &p.way()).is_same_way(&wanted))
        .find_map(|p| p.score)
        .unwrap_or_else(|| start_score(model, item_id, way))
}

pub(super) fn set_session_length(model: &mut Model, length_mins: u16) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("A session length can only be set while building".to_string());
        return crux_core::render::render();
    };
    if let Err(e) = validation::validate_plan_length(&Some(length_mins)) {
        model.raise_error(e.to_string());
        return crux_core::render::render();
    }
    building.length_mins = length_mins;
    model.last_error = None;
    crux_core::render::render()
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(super) enum Fitting {
    Trim,
    Stretch,
}

const FIT_NEEDS_BUILDING: &str = "A plan can only be fitted while building";

pub(super) fn fit_to_length(model: &mut Model, fitting: Fitting) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error(FIT_NEEDS_BUILDING.to_string());
        return crux_core::render::render();
    };
    let length = u32::from(building.length_mins);
    let minutes = crate::fit::row_minutes(&building.entries);
    let used: u32 = minutes.iter().flatten().sum();
    let applies = match fitting {
        Fitting::Trim => used > length,
        Fitting::Stretch => used < length,
    };
    if applies {
        scale_entries(&mut building.entries, length);
    }
    model.last_error = None;
    crux_core::render::render()
}

fn scale_entries(entries: &mut [SetlistEntry], length_mins: u32) {
    let scaled = crate::fit::scale_to(&crate::fit::row_minutes(entries), length_mins);
    for (entry, mins) in entries.iter_mut().zip(scaled) {
        if let Some(mins) = mins {
            entry.plan.duration_secs = Some(mins * 60);
        }
    }
}

/// The clock counts the length, so rows are fitted to it first (#3112). An untimed
/// row keeps spare minutes as its room; rows at one minute raise the length.
fn fit_to_session_length(
    entries: &mut [SetlistEntry],
    length_mins: &mut u16,
    hand_timed: &HashSet<String>,
) {
    let length = u32::from(*length_mins);
    let used = timed_secs(entries);
    let has_untimed = entries.iter().any(|e| e.plan.duration_secs.is_none());
    if used > length * 60 {
        if !fit_untouched(entries, length, hand_timed) {
            scale_entries(entries, length);
        }
    } else if used < length * 60 && !has_untimed {
        fit_untouched(entries, length, hand_timed);
    }
    let fitted = timed_secs(entries).div_ceil(60);
    if fitted > length {
        if let Ok(total) = u16::try_from(fitted) {
            if validation::validate_plan_length(&Some(total)).is_ok() {
                *length_mins = total;
            }
        }
    }
}

/// Only untouched rows move. False, with nothing changed, when no untouched row
/// is timed or they cannot reach the length at one minute each.
fn fit_untouched(
    entries: &mut [SetlistEntry],
    length_mins: u32,
    hand_timed: &HashSet<String>,
) -> bool {
    let mut kept_secs = 0;
    let free: Vec<Option<u32>> = entries
        .iter()
        .zip(crate::fit::row_minutes(entries))
        .map(|(entry, mins)| {
            if hand_timed.contains(&entry.id) {
                kept_secs += entry.plan.duration_secs.unwrap_or(0);
                None
            } else {
                mins
            }
        })
        .collect();
    let room_mins = (length_mins * 60).saturating_sub(kept_secs) / 60;
    let free_rows = u32::try_from(free.iter().flatten().count()).unwrap_or(u32::MAX);
    if free_rows == 0 || room_mins < free_rows * (validation::MIN_PLANNED_DURATION_SECS / 60) {
        return false;
    }
    let scaled = crate::fit::scale_to(&free, room_mins);
    for (entry, scaled) in entries.iter_mut().zip(scaled) {
        if let Some(mins) = scaled {
            entry.plan.duration_secs = Some(mins * 60);
        }
    }
    true
}

fn timed_secs(entries: &[SetlistEntry]) -> u32 {
    entries.iter().filter_map(|e| e.plan.duration_secs).sum()
}

pub(super) fn set_length_to_plan(model: &mut Model) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error(FIT_NEEDS_BUILDING.to_string());
        return crux_core::render::render();
    };
    let length = building.length_mins;
    let used: u32 = crate::fit::row_minutes(&building.entries)
        .iter()
        .flatten()
        .sum();
    if let Ok(total) = u16::try_from(used) {
        if total > length && validation::validate_plan_length(&Some(total)).is_ok() {
            building.length_mins = total;
        }
    }
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn fill_with_suggestions(
    model: &mut Model,
    now: DateTime<Utc>,
) -> Command<Effect, Event> {
    let SessionStatus::Building(ref building) = model.session_status else {
        model.raise_error(FIT_NEEDS_BUILDING.to_string());
        return crux_core::render::render();
    };
    let clock = crate::analytics::LocalClock::from_now(now, model.utc_offset_minutes);
    let fresh;
    let cached = match &model.projections {
        Some(p) if p.key == crate::view::cache::ProjectionKey::of(model, clock) => p,
        _ => {
            fresh = crate::view::cache::build(model, clock);
            &fresh
        }
    };
    let picked: Vec<(String, String, ItemKind, Option<Key>, u32)> =
        crate::fit::suggestions_for(building, &cached.library, &cached.practice_records, clock)
            .into_iter()
            .map(|(view, minutes)| {
                let key = model
                    .items
                    .iter()
                    .find(|i| i.id == view.id)
                    .and_then(opening_key);
                (
                    view.id.clone(),
                    view.title.clone(),
                    view.item_type.clone(),
                    key,
                    minutes,
                )
            })
            .collect();

    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Internal error: expected Building state".to_string());
        return crux_core::render::render();
    };
    for (id, title, kind, key, minutes) in picked {
        let mut entry = create_entry(&id, &title, kind, building.entries.len());
        entry.plan.key = key;
        entry.plan.duration_secs = Some(minutes * 60);
        building.entries.push(entry);
    }
    model.last_error = None;
    crux_core::render::render()
}

fn set_planned(
    model: &mut Model,
    entry_id: &str,
    check: Result<(), LibraryError>,
    apply: impl FnOnce(&mut SetlistEntry),
) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("An entry can only be planned while building".to_string());
        return crux_core::render::render();
    };

    if let Err(e) = check {
        model.raise_error(e.to_string());
        return crux_core::render::render();
    }

    let Some(entry) = building.entries.iter_mut().find(|e| e.id == entry_id) else {
        model.raise_error(format!("Entry '{entry_id}' not found in setlist"));
        return crux_core::render::render();
    };

    apply(entry);
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn start_building_with(model: &mut Model, item_id: String) -> Command<Effect, Event> {
    if !matches!(model.session_status, SessionStatus::Idle) {
        model.raise_error("A practice is already in progress".to_string());
        return crux_core::render::render();
    }
    if !model.items.iter().any(|i| i.id == item_id) {
        model.raise_error(LibraryError::NotFound { id: item_id }.to_string());
        return crux_core::render::render();
    }
    model.session_status = SessionStatus::Building(fresh_building(model));
    handle_session_event(SessionEvent::AddToSetlist { item_id }, model)
}

pub(super) fn set_plan_length(model: &mut Model, length_mins: u16) -> Command<Effect, Event> {
    model.plan_length_mins = Some(validation::clamp_plan_length(length_mins));
    crux_core::render::render()
}

pub(super) fn start_planned_session(
    model: &mut Model,
    now: DateTime<Utc>,
) -> Command<Effect, Event> {
    if seed_from_plan(model, now) {
        start_session(model, now)
    } else {
        crux_core::render::render()
    }
}

pub(super) fn set_todays_keys(
    model: &mut Model,
    item_id: String,
    keys: Vec<Key>,
    now: DateTime<Utc>,
) -> Command<Effect, Event> {
    let Some(item) = model.items.iter().find(|i| i.id == item_id) else {
        model.raise_error(LibraryError::NotFound { id: item_id }.to_string());
        return crux_core::render::render();
    };
    let ticks = validation::kept_ticks(&item.keys, &keys);
    let day = crate::analytics::LocalClock::from_now(now, model.utc_offset_minutes).today;
    model.todays_keys.set(day, item_id, ticks);
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn set_todays_minutes(
    model: &mut Model,
    item_id: String,
    minutes: u32,
    now: DateTime<Utc>,
) -> Command<Effect, Event> {
    if !model.items.iter().any(|i| i.id == item_id) {
        model.raise_error(LibraryError::NotFound { id: item_id }.to_string());
        return crux_core::render::render();
    }
    let minutes = minutes.clamp(
        validation::MIN_PLANNED_DURATION_SECS / 60,
        validation::MAX_PLANNED_DURATION_SECS / 60,
    );
    let day = crate::analytics::LocalClock::from_now(now, model.utc_offset_minutes).today;
    model.todays_minutes.set(day, item_id, minutes);
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn edit_planned_session(
    model: &mut Model,
    now: DateTime<Utc>,
) -> Command<Effect, Event> {
    seed_from_plan(model, now);
    crux_core::render::render()
}

/// False when nothing was seeded; an empty library is not an error.
fn seed_from_plan(model: &mut Model, now: DateTime<Utc>) -> bool {
    if !matches!(model.session_status, SessionStatus::Idle) {
        model.raise_error("A practice is already in progress".to_string());
        return false;
    }
    let Some(plan) = crate::view::library::derive_plan(model, now) else {
        return false;
    };

    let mut building = BuildingSession {
        entries: Vec::new(),
        length_mins: plan.length_mins,
        from_plan: true,
        hand_timed: HashSet::new(),
    };
    let today = crate::analytics::LocalClock::from_now(now, model.utc_offset_minutes).today;
    let set_today = model.todays_minutes.on(today);
    for row in plan.played_rows() {
        let Some(item) = model.items.iter().find(|i| i.id == row.item_id) else {
            continue;
        };
        let mut entry = create_entry(
            &item.id,
            &row.title,
            item.kind.clone(),
            building.entries.len(),
        );
        entry.plan.key = match row.keys.iter().find(|k| k.ticked) {
            Some(first) => written_key_as_none(model, &item.id, Some(first.key)),
            None => opening_key(item),
        };
        entry.plan.keys = row
            .keys
            .iter()
            .filter(|k| k.ticked)
            .map(|k| k.key)
            .collect();
        entry.plan.duration_secs = Some((row.minutes.saturating_mul(60)).clamp(
            validation::MIN_PLANNED_DURATION_SECS,
            validation::MAX_PLANNED_DURATION_SECS,
        ));
        if set_today.is_some_and(|set| set.contains_key(&item.id)) {
            building.hand_timed.insert(entry.id.clone());
        }
        building.entries.push(entry);
    }
    if building.entries.is_empty() {
        return false;
    }

    model.session_status = SessionStatus::Building(building);
    model.last_error = None;
    true
}

/// An added item's time: its usual time once played, else the default (#3111).
fn added_item_secs(model: &Model) -> impl Fn(&str) -> u32 {
    let usual = crate::view::library::build_usual_minutes(&model.sessions);
    let default_secs = u32::from(model.practice_defaults.item_mins()) * 60;
    move |id| {
        usual
            .get(id)
            .map_or(default_secs, |mins| {
                (mins.round() as u32).saturating_mul(60)
            })
            .clamp(
                validation::MIN_PLANNED_DURATION_SECS,
                validation::MAX_PLANNED_DURATION_SECS,
            )
    }
}

pub(super) fn add_to_setlist(model: &mut Model, item_id: String) -> Command<Effect, Event> {
    if !matches!(model.session_status, SessionStatus::Building(_)) {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    }

    // Membership is binary (the picker/sheet toggle relies on it):
    // re-adding a present item is an idempotent no-op, not a duplicate (#939).
    if let SessionStatus::Building(ref building) = model.session_status {
        if building.entries.iter().any(|e| e.plan.item_id == item_id) {
            model.last_error = None;
            return crux_core::render::render();
        }
    }

    // Resolve the item and, for a piece, its related exercises as owned
    // tuples before taking the mutable Building borrow.
    let Some(item) = model.items.iter().find(|i| i.id == item_id) else {
        model.raise_error(LibraryError::NotFound { id: item_id }.to_string());
        return crux_core::render::render();
    };
    let planned_secs = added_item_secs(model);
    let piece = (
        item.id.clone(),
        item.title.clone(),
        item.kind.clone(),
        opening_key(item),
        planned_secs(&item.id),
    );
    let related: Vec<(String, String, ItemKind, Option<Key>, u32)> = if item.kind == ItemKind::Piece
    {
        item.linked_exercise_ids()
            .iter()
            .filter_map(|ex_id| {
                model
                    .items
                    .iter()
                    .find(|i| &i.id == ex_id && i.kind == ItemKind::Exercise)
                    .map(|i| {
                        (
                            i.id.clone(),
                            i.title.clone(),
                            i.kind.clone(),
                            opening_key(i),
                            planned_secs(&i.id),
                        )
                    })
            })
            .collect()
    } else {
        Vec::new()
    };

    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Internal error: expected Building state".to_string());
        return crux_core::render::render();
    };

    // Skip related exercises already in the setlist; don't duplicate.
    let existing: std::collections::HashSet<String> = building
        .entries
        .iter()
        .map(|e| e.plan.item_id.clone())
        .collect();
    let related_to_add: Vec<(String, String, ItemKind, Option<Key>, u32)> = related
        .into_iter()
        .filter(|(id, ..)| !existing.contains(id))
        .collect();

    // A block forms only when ≥1 related exercise actually comes along.
    let group_id = if related_to_add.is_empty() {
        None
    } else {
        Some(ulid::Ulid::generate().to_string())
    };

    // Related first (warm-up order), then the piece.
    for (id, title, kind, key, secs) in &related_to_add {
        let position = building.entries.len();
        let mut entry = create_entry(id, title, kind.clone(), position);
        entry.plan.key = *key;
        entry.plan.duration_secs = Some(*secs);
        entry.plan.group_id.clone_from(&group_id);
        building.entries.push(entry);
    }
    let position = building.entries.len();
    let mut piece_entry = create_entry(&piece.0, &piece.1, piece.2, position);
    piece_entry.plan.key = piece.3;
    piece_entry.plan.duration_secs = Some(piece.4);
    piece_entry.plan.group_id = group_id;
    building.entries.push(piece_entry);

    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn remove_from_setlist(model: &mut Model, entry_id: String) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };

    let len_before = building.entries.len();
    building.entries.retain(|e| e.id != entry_id);

    if building.entries.len() == len_before {
        model.raise_error(format!("Entry '{entry_id}' not found in setlist"));
        return crux_core::render::render();
    }

    prune_hand_timed(building);
    dissolve_pieceless_groups(&mut building.entries);
    reindex_entries(&mut building.entries);
    model.last_error = None;
    crux_core::render::render()
}

fn prune_hand_timed(building: &mut BuildingSession) {
    let entries = &building.entries;
    building
        .hand_timed
        .retain(|id| entries.iter().any(|e| &e.id == id));
}

pub(super) fn move_unit(
    model: &mut Model,
    entry_id: &str,
    new_position: usize,
) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };

    let mut units = into_units(std::mem::take(&mut building.entries));
    let Some(current) = units
        .iter()
        .position(|u| u.iter().any(|e| e.id == entry_id))
    else {
        building.entries = units.into_iter().flatten().collect();
        model.raise_error(format!("Entry '{entry_id}' not found in setlist"));
        return crux_core::render::render();
    };

    let target = new_position.min(units.len().saturating_sub(1));
    let unit = units.remove(current);
    units.insert(target, unit);
    building.entries = units.into_iter().flatten().collect();
    reindex_entries(&mut building.entries);
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn move_related(
    model: &mut Model,
    entry_id: &str,
    new_position: usize,
) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };

    let Some(entry) = building.entries.iter().find(|e| e.id == entry_id) else {
        model.raise_error(format!("Entry '{entry_id}' not found in setlist"));
        return crux_core::render::render();
    };
    let (Some(group_id), ItemKind::Exercise) = (entry.plan.group_id.clone(), &entry.plan.item_type)
    else {
        model.raise_error("Only a related exercise moves within its block".to_string());
        return crux_core::render::render();
    };

    let related: Vec<usize> = building
        .entries
        .iter()
        .enumerate()
        .filter(|(_, e)| {
            e.plan.group_id.as_deref() == Some(group_id.as_str())
                && e.plan.item_type == ItemKind::Exercise
        })
        .map(|(i, _)| i)
        .collect();
    let (Some(&destination), Some(&from)) = (
        related.get(new_position),
        related
            .iter()
            .find(|&&i| building.entries[i].id == entry_id),
    ) else {
        let msg = format!(
            "Invalid position: {new_position} (max: {})",
            related.len().saturating_sub(1)
        );
        model.raise_error(msg);
        return crux_core::render::render();
    };

    // Both indices sit inside one contiguous block, so the move cannot split it.
    let moved = building.entries.remove(from);
    building.entries.insert(destination, moved);
    reindex_entries(&mut building.entries);
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn keep_only_piece(model: &mut Model, group_id: String) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };

    let in_block = |e: &SetlistEntry| e.plan.group_id.as_deref() == Some(group_id.as_str());
    if !building.entries.iter().any(in_block) {
        model.raise_error(format!("Block '{group_id}' not found in setlist"));
        return crux_core::render::render();
    }

    building
        .entries
        .retain(|e| !(in_block(e) && e.plan.item_type == ItemKind::Exercise));
    // The lone piece left behind is no longer a block.
    for entry in building.entries.iter_mut().filter(|e| in_block(e)) {
        entry.plan.group_id = None;
    }
    reindex_entries(&mut building.entries);
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn ungroup_block(model: &mut Model, group_id: String) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };

    let mut found = false;
    for entry in building
        .entries
        .iter_mut()
        .filter(|e| e.plan.group_id.as_deref() == Some(group_id.as_str()))
    {
        entry.plan.group_id = None;
        found = true;
    }
    if !found {
        model.raise_error(format!("Block '{group_id}' not found in setlist"));
        return crux_core::render::render();
    }
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn ungroup_all_blocks(model: &mut Model) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };
    for entry in &mut building.entries {
        entry.plan.group_id = None;
    }
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn remove_block(model: &mut Model, group_id: String) -> Command<Effect, Event> {
    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };

    let len_before = building.entries.len();
    building
        .entries
        .retain(|e| e.plan.group_id.as_deref() != Some(group_id.as_str()));
    if building.entries.len() == len_before {
        model.raise_error(format!("Block '{group_id}' not found in setlist"));
        return crux_core::render::render();
    }
    prune_hand_timed(building);
    reindex_entries(&mut building.entries);
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn add_exercise_to_block(
    model: &mut Model,
    group_id: String,
    item_id: String,
) -> Command<Effect, Event> {
    let SessionStatus::Building(ref building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };

    // Membership is binary, same idempotency as `AddToSetlist` (#939).
    if building.entries.iter().any(|e| e.plan.item_id == item_id) {
        model.last_error = None;
        return crux_core::render::render();
    }

    let Some(anchor_index) = building.entries.iter().position(|e| {
        e.plan.group_id.as_deref() == Some(group_id.as_str()) && e.plan.item_type == ItemKind::Piece
    }) else {
        model.raise_error(format!("Block '{group_id}' not found in setlist"));
        return crux_core::render::render();
    };

    let Some(item) = model.items.iter().find(|i| i.id == item_id) else {
        model.raise_error(LibraryError::NotFound { id: item_id }.to_string());
        return crux_core::render::render();
    };
    if item.kind != ItemKind::Exercise {
        model.raise_error("Only an exercise can be added to a block".to_string());
        return crux_core::render::render();
    }
    let (id, title, kind, key) = (
        item.id.clone(),
        item.title.clone(),
        item.kind.clone(),
        opening_key(item),
    );
    let secs = added_item_secs(model)(&id);

    let SessionStatus::Building(ref mut building) = model.session_status else {
        model.raise_error("Internal error: expected Building state".to_string());
        return crux_core::render::render();
    };
    let mut entry = create_entry(&id, &title, kind, anchor_index);
    entry.plan.key = key;
    entry.plan.duration_secs = Some(secs);
    entry.plan.group_id = Some(group_id);
    building.entries.insert(anchor_index, entry);
    reindex_entries(&mut building.entries);
    model.last_error = None;
    crux_core::render::render()
}

pub(super) fn start_session(model: &mut Model, now: DateTime<Utc>) -> Command<Effect, Event> {
    let SessionStatus::Building(ref building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };

    if let Err(e) = validation::validate_entries_not_empty(&building.entries, "Setlist") {
        model.raise_error(e.to_string());
        return crux_core::render::render();
    }

    let mut entries = building.entries.clone();
    let mut length_mins = building.length_mins;
    fit_to_session_length(&mut entries, &mut length_mins, &building.hand_timed);
    let mut active = ActiveSession {
        id: ulid::Ulid::generate().to_string(),
        entries,
        current_index: 0,
        current_item_started_at: now,
        session_started_at: now,
        reflection: None,
        length_mins: Some(length_mins),
        finish_on_time: true,
    };

    if let Some(entry) = active.entries.first_mut() {
        open_first_play(entry, now);
    }

    if building.from_plan {
        model.todays_keys = Default::default();
        model.todays_minutes = Default::default();
    }
    let persist = persist_active(&active);
    model.session_status = SessionStatus::Active(Box::new(active));
    model.last_error = None;
    persist
}

pub(super) fn cancel_building(model: &mut Model) -> Command<Effect, Event> {
    // Idempotent: already-Idle cancel is a no-op success, not a silent error (#944).
    match model.session_status {
        SessionStatus::Building(_) | SessionStatus::Idle => {
            model.session_status = SessionStatus::Idle;
            model.last_error = None;
        }
        _ => {
            model.raise_error("Not in building state".to_string());
        }
    }
    crux_core::render::render()
}

pub(super) fn move_row(
    model: &mut Model,
    moved: &BuilderRowRef,
    before: Option<&BuilderRowRef>,
    after: Option<&BuilderRowRef>,
) -> Command<Effect, Event> {
    let SessionStatus::Building(ref building) = model.session_status else {
        model.raise_error("Not in building state".to_string());
        return crux_core::render::render();
    };
    match dropped_move(&building.entries, moved, before, after) {
        Err(message) => {
            model.raise_error(message);
            crux_core::render::render()
        }
        // A drop home sends nothing on screen, so it leaves a save failure's
        // banner standing.
        Ok(None) => crux_core::render::render(),
        Ok(Some(DroppedMove::Unit { entry_id, to })) => move_unit(model, &entry_id, to),
        Ok(Some(DroppedMove::Related { entry_id, to })) => move_related(model, &entry_id, to),
    }
}

enum DroppedMove {
    Unit { entry_id: String, to: usize },
    Related { entry_id: String, to: usize },
}

/// Where a row sits: its unit's index, and for a related exercise its index
/// among the block's related exercises.
struct RowPlace {
    unit: usize,
    starts_unit: bool,
    related_index: Option<usize>,
}

fn place_row(units: &[Vec<SetlistEntry>], row: &BuilderRowRef) -> Result<RowPlace, String> {
    match row {
        BuilderRowRef::Entry { entry_id } => {
            let (unit, entry) = units
                .iter()
                .enumerate()
                .find_map(|(u, entries)| entries.iter().find(|e| &e.id == entry_id).map(|e| (u, e)))
                .ok_or_else(|| format!("Entry '{entry_id}' not found in setlist"))?;
            let related_index = if entry.plan.group_id.is_some() {
                units[unit]
                    .iter()
                    .filter(|e| e.plan.item_type == ItemKind::Exercise)
                    .position(|e| &e.id == entry_id)
            } else {
                None
            };
            Ok(RowPlace {
                unit,
                starts_unit: related_index.is_none(),
                related_index,
            })
        }
        BuilderRowRef::Header { group_id } | BuilderRowRef::AddRelated { group_id } => {
            let unit = units
                .iter()
                .position(|u| u.first().and_then(|e| e.plan.group_id.as_ref()) == Some(group_id))
                .ok_or_else(|| format!("Block '{group_id}' not found in setlist"))?;
            Ok(RowPlace {
                unit,
                starts_unit: matches!(row, BuilderRowRef::Header { .. }),
                related_index: None,
            })
        }
    }
}

/// The move a drop asks for (#1957), or `None` when it changes nothing.
fn dropped_move(
    entries: &[SetlistEntry],
    moved: &BuilderRowRef,
    before: Option<&BuilderRowRef>,
    after: Option<&BuilderRowRef>,
) -> Result<Option<DroppedMove>, String> {
    let units = into_units(entries.to_vec());
    let place = |row| place_row(&units, row);
    let from = place(moved)?;
    let before = before.map(place).transpose()?;
    let after = after.map(place).transpose()?;
    if matches!(moved, BuilderRowRef::AddRelated { .. }) {
        return Ok(None);
    }

    if let Some(local) = from.related_index {
        // A drop outside the block's own related run snaps home: turning it
        // into a move within the block would reorder rows nobody touched.
        let to = match after {
            Some(a) if a.unit == from.unit && a.starts_unit => 0,
            Some(RowPlace {
                unit,
                related_index: Some(j),
                ..
            }) if unit == from.unit => {
                if j < local {
                    j + 1
                } else {
                    j
                }
            }
            _ => return Ok(None),
        };
        let BuilderRowRef::Entry { entry_id } = moved else {
            return Ok(None);
        };
        let entry_id = entry_id.clone();
        return Ok((to != local).then_some(DroppedMove::Related { entry_id, to }));
    }

    let current = from.unit;
    // Units other than the moved one at or above the drop.
    let mut to = after.map_or(0, |a| match a.unit.cmp(&current) {
        std::cmp::Ordering::Less => a.unit + 1,
        _ => a.unit,
    });
    // Dragged up into a block's rows, the musician means before that block,
    // or swapping with the block above needs a drop exactly on its header.
    if before.is_some_and(|b| !b.starts_unit && b.unit < current) {
        to = to.saturating_sub(1);
    }
    let entry_id = units[current][0].id.clone();
    Ok((to != current).then_some(DroppedMove::Unit { entry_id, to }))
}
