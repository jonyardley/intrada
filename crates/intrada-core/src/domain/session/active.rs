use super::plays::*;
use super::*;
use crate::app::{AppEffect, Effect, Event};
use crate::model::Model;
use crate::validation;
use chrono::{DateTime, Utc};
use crux_core::Command;

pub(super) fn prepare_reflection(
    model: &mut Model,
    now: DateTime<Utc>,
    reading: TempoReading,
) -> Command<Effect, Event> {
    // An internal step, not a user action: last_error is left alone
    // in both branches, not raised or cleared for it (#944).
    let SessionStatus::Active(ref mut active) = model.session_status else {
        return crux_core::render::render();
    };
    // The sheet is already open: the stamp is final, and a second one would
    // count its dwell as practice (#2137).
    if active.reflection.is_some() {
        return crux_core::render::render();
    }

    let stamp = active
        .entries
        .get_mut(active.current_index)
        .map_or(TempoStamp::NothingToKeep, |entry| {
            close_open_play(entry, now, &reading)
        });
    active.reflection = Some(ReflectionDraft {
        now,
        reading,
        answers: ReflectionAnswers::default(),
    });
    let persist = persist_active(active);
    report_stamp(model, stamp);
    persist
}

pub(super) fn resume_from_reflection(
    model: &mut Model,
    now: DateTime<Utc>,
) -> Command<Effect, Event> {
    let SessionStatus::Active(ref mut active) = model.session_status else {
        return crux_core::render::render();
    };
    if active.reflection.is_none() {
        return crux_core::render::render();
    }
    let Some(entry) = active.entries.get_mut(active.current_index) else {
        return crux_core::render::render();
    };
    if let Err(e) = validation::validate_play_capacity(entry) {
        model.raise_error(e.to_string());
        return crux_core::render::render();
    }

    let way = entry.open_play().map(Play::way).unwrap_or_default();
    entry.plays.push(Play::opened(way, now));
    let held = i64::try_from(item_seconds(entry)).unwrap_or(0);
    active.current_item_started_at = now
        .checked_sub_signed(chrono::Duration::seconds(held))
        .unwrap_or(now);
    active.reflection = None;
    model.last_error = None;
    persist_active(active)
}

pub(super) fn next_item(
    model: &mut Model,
    now: DateTime<Utc>,
    next_item_started_at: DateTime<Utc>,
    reading: TempoReading,
) -> Command<Effect, Event> {
    let SessionStatus::Active(ref mut active) = model.session_status else {
        model.raise_error("Not in active state".to_string());
        return crux_core::render::render();
    };
    // After a resume the shell no longer has the stamp's instant (#2137).
    let draft = active.reflection.take();
    let stamped = draft.is_some();
    let now = draft.map_or(now, |draft| draft.now);

    if active.current_index >= active.entries.len() - 1 {
        let (summary, stamp) = transition_to_summary(
            active,
            now,
            &reading,
            CompletionStatus::Completed,
            stamped,
            &model.gone_back_from,
        );
        return finish(model, summary, stamp);
    }

    let mut stamp = TempoStamp::NothingToKeep;
    let started = active.current_item_started_at;
    if let Some(entry) = active.entries.get_mut(active.current_index) {
        entry.status = EntryStatus::Completed;
        open_first_play(entry, started);
        stamp = close_play(entry, now, &reading, stamped);
        entry.duration_secs = item_seconds(entry);
        drop_incidental_play(entry, &model.gone_back_from);
    }

    advance(active, next_item_started_at);
    model.last_error = None;

    let persist = persist_active(active);
    report_stamp(model, stamp);
    persist
}

const SKIP_WHILE_SCORING: &str = "Finish scoring this item before you skip it.";

pub(super) fn skip_item(model: &mut Model, now: DateTime<Utc>) -> Command<Effect, Event> {
    let SessionStatus::Active(ref mut active) = model.session_status else {
        model.raise_error("Not in active state".to_string());
        return crux_core::render::render();
    };
    if active.reflection.is_some() {
        model.raise_error(SKIP_WHILE_SCORING.to_string());
        return crux_core::render::render();
    }

    if let Some(entry) = active.entries.get_mut(active.current_index) {
        close_open_play(entry, now, &TempoReading::silent());
        entry.plays.retain(|p| !is_stray(p, &model.gone_back_from));
        if entry.plays.is_empty() {
            // Never started is not practised (#1739 decision 3); once played,
            // skip keeps the time without the scoring sheet (#3010).
            entry.duration_secs = 0;
            entry.status = EntryStatus::Skipped;
        } else {
            entry.duration_secs = item_seconds(entry);
            entry.status = EntryStatus::Completed;
        }
    }

    if active.current_index >= active.entries.len() - 1 {
        drop_incidental_plays(&mut active.entries, &model.gone_back_from);
        let summary = SummarySession {
            id: active.id.clone(),
            entries: active.entries.clone(),
            session_started_at: active.session_started_at,
            session_ended_at: now,
            session_notes: None,
            completion_status: CompletionStatus::Completed,
            session_score: None,
        };
        return finish(model, summary, TempoStamp::NothingToKeep);
    }

    advance(active, now);
    model.last_error = None;
    persist_active(active)
}

pub(super) fn end_session_early(
    model: &mut Model,
    now: DateTime<Utc>,
    reading: TempoReading,
) -> Command<Effect, Event> {
    let SessionStatus::Active(ref mut active) = model.session_status else {
        model.raise_error("Not in active state".to_string());
        return crux_core::render::render();
    };

    let draft = active.reflection.take();
    let stamped = draft.is_some();
    let now = draft.map_or(now, |draft| draft.now);
    let (summary, stamp) = transition_to_summary(
        active,
        now,
        &reading,
        CompletionStatus::EndedEarly,
        stamped,
        &model.gone_back_from,
    );
    finish(model, summary, stamp)
}

pub(super) fn switch_play(
    model: &mut Model,
    entry_id: String,
    mut way: PlayWay,
    now: DateTime<Utc>,
    reading: TempoReading,
) -> Command<Effect, Event> {
    let SessionStatus::Active(ref active) = model.session_status else {
        model.raise_error("Not in active state".to_string());
        return crux_core::render::render();
    };
    // The stamped play is final while the sheet is open (#2137).
    if active.reflection.is_some() {
        return crux_core::render::render();
    }

    let Some(entry) = entry_for_plan(model, &entry_id) else {
        model.raise_error(format!("Entry '{entry_id}' not found"));
        return crux_core::render::render();
    };

    way.key = written_key_as_none(model, &entry.plan.item_id, way.key);

    // Switching to the way already open writes nothing, so a stray tap
    // cannot split the play (#1739 decision 6). Checked before capacity,
    // or a full entry could not re-tap its own row.
    let read = |way: PlayWay| PlayWay {
        key: item_reads_as(model, &entry.plan.item_id, way.key),
        ..way
    };
    let wanted = read(way.clone());
    if entry
        .open_play()
        .is_some_and(|p| read(p.way()).is_same_way(&wanted))
    {
        model.last_error = None;
        return crux_core::render::render();
    }

    if let Err(e) = validation::validate_play_way(&way, None, model) {
        model.raise_error(e.to_string());
        return crux_core::render::render();
    }

    if let Err(e) = validation::validate_play_capacity(entry) {
        model.raise_error(e.to_string());
        return crux_core::render::render();
    }

    let SessionStatus::Active(ref mut active) = model.session_status else {
        return crux_core::render::render();
    };
    let Some(entry) = active.entries.iter_mut().find(|e| e.id == entry_id) else {
        return crux_core::render::render();
    };

    let paused = entry
        .open_play()
        .is_some_and(|play| pause_open(play).is_some());
    let stamp = close_open_play(entry, now, &reading);
    let mut play = Play::opened(way, now);
    if paused {
        play.away.push(Away {
            left_at: now,
            back_at: None,
            left_out: true,
        });
    }
    entry.plays.push(play);

    model.last_error = None;
    let persist = persist_active(active);
    report_stamp(model, stamp);
    persist
}

pub(super) fn recover_session(
    model: &mut Model,
    session: ActiveSession,
    now: DateTime<Utc>,
) -> Command<Effect, Event> {
    if !matches!(model.session_status, SessionStatus::Idle) {
        model.raise_error("Cannot recover: a practice is already in progress".to_string());
        return crux_core::render::render();
    }

    // current_entry indexes len() - 1; the recovery blob is the one
    // input nothing keeps non-empty (#1807).
    if session.entries.is_empty() {
        model.raise_error(
            "Couldn't resume · the saved practice was empty, so it's been removed.".to_string(),
        );
        return Command::all([
            Command::notify_shell(AppEffect::ClearSessionInProgress).into(),
            crux_core::render::render(),
        ]);
    }

    // Re-anchor the running item's wall-clock timer: the blob's anchor
    // is from before the kill, so resuming hours later would otherwise
    // show that gap as elapsed practice (#962).
    // Backdated by what the plays already recorded, or a practice saved at the
    // item-complete sheet resumes with its time wiped (#2061).
    let mut session = session;
    // Closing at the resume instant against the backdated clocks below
    // records exactly the stamped seconds (#2137).
    if let Some(draft) = session.reflection.as_mut() {
        draft.now = now;
    }
    // A corrupt count falls back to the resume instant, or every Resume tap
    // would panic on a blob that outlives the crash.
    let recorded = |secs: u64| {
        i64::try_from(secs)
            .ok()
            .and_then(chrono::Duration::try_seconds)
            .and_then(|d| now.checked_sub_signed(d))
            .unwrap_or(now)
    };
    let entry = session.entries.get_mut(session.current_index);
    // An open pause already leaves the crash out as paused time, and a
    // re-anchored play would count its earlier left-out gaps twice (#1000).
    let paused = entry
        .as_deref()
        .and_then(SetlistEntry::open_play)
        .is_some_and(|play| pause_open(play).is_some());
    if !paused {
        let item_secs = entry.as_ref().map_or(0, |e| {
            e.plays
                .iter()
                .fold(0u64, |sum, p| sum.saturating_add(p.seconds))
        });
        session.current_item_started_at = recorded(item_secs);
        // The open play's clock is the same clock one level down: left
        // alone, its close would record the gap as practice (#1795).
        if let Some(play) = entry.and_then(SetlistEntry::open_play_mut) {
            play.started_at = recorded(play.seconds);
            // Nothing saved the return, so the time away closes as it opened.
            if let Some(away) = play.away.last_mut().filter(|a| a.back_at.is_none()) {
                away.back_at = Some(away.left_at);
            }
        }
    }
    model.session_status = SessionStatus::Active(Box::new(session));
    model.last_error = None;
    crux_core::render::render()
}

fn advance(active: &mut ActiveSession, started_at: DateTime<Utc>) {
    active.current_index += 1;
    active.current_item_started_at = started_at;
    active.reflection = None;
    if let Some(entry) = active.entries.get_mut(active.current_index) {
        active.current_item_started_at = carry_on(entry, started_at, false);
    }
}

// Returns the item's clock, backdated by what its plays already hold (#3066).
fn carry_on(entry: &mut SetlistEntry, now: DateTime<Utc>, paused: bool) -> DateTime<Utc> {
    if entry.plays.is_empty() {
        open_first_play(entry, now);
    } else if validation::validate_play_capacity(entry).is_ok() {
        let way = entry.open_play().map(Play::way).unwrap_or_default();
        entry.plays.push(Play::opened(way, now));
    } else if let Some(play) = entry.open_play_mut() {
        // Only a hand-made blob gets here: Go back is refused on a full entry (#3066).
        play.started_at = backdated(now, play.seconds);
    }
    let Some((open, closed)) = entry.plays.split_last_mut() else {
        return now;
    };
    if paused && pause_open(open).is_none() {
        open.away.push(Away {
            left_at: now,
            back_at: None,
            left_out: true,
        });
    }
    let before = closed
        .iter()
        .fold(0u64, |sum, p| sum.saturating_add(p.seconds));
    backdated(open.started_at, before)
}

fn backdated(at: DateTime<Utc>, secs: u64) -> DateTime<Utc> {
    i64::try_from(secs)
        .ok()
        .and_then(chrono::Duration::try_seconds)
        .and_then(|d| at.checked_sub_signed(d))
        .unwrap_or(at)
}

/// The key before the open one in today's order, else the item before (#3066).
#[derive(Debug, Clone, Copy, PartialEq)]
enum BackTo {
    Key(crate::domain::key::Key),
    Item,
}

fn back_to(active: &ActiveSession, item: Option<&crate::domain::item::Item>) -> Option<BackTo> {
    let entry = active.current_entry();
    let keys = &entry.plan.keys;
    let at = item
        .zip(entry.open_play())
        .and_then(|(item, open)| played_key(item, open.key))
        .and_then(|open| keys.iter().position(|k| k.same_key(&open)));
    match at {
        Some(i) if i > 0 => Some(BackTo::Key(keys[i - 1])),
        _ if active.current_index > 0 => Some(BackTo::Item),
        _ => None,
    }
}

// Every play a step back would open fits under the cap (#3066).
fn has_room(active: &ActiveSession, to: BackTo) -> bool {
    let index = active.current_index;
    let from = match to {
        BackTo::Key(_) => index,
        BackTo::Item => index - 1,
    };
    active.entries[from..=index]
        .iter()
        .all(|e| validation::validate_play_capacity(e).is_ok())
}

pub(crate) fn can_go_back(
    active: &ActiveSession,
    item: Option<&crate::domain::item::Item>,
) -> bool {
    active.reflection.is_none() && back_to(active, item).is_some_and(|to| has_room(active, to))
}

const NOTHING_TO_GO_BACK_TO: &str = "There's nothing before this to go back to.";
const GO_BACK_WHILE_SCORING: &str = "Finish scoring this item before you go back.";

// Going back never deletes recorded time (decided 27 November 2026, #3066).
pub(super) fn go_back(
    model: &mut Model,
    now: DateTime<Utc>,
    reading: TempoReading,
) -> Command<Effect, Event> {
    let SessionStatus::Active(ref active) = model.session_status else {
        model.raise_error("Not in active state".to_string());
        return crux_core::render::render();
    };
    if active.reflection.is_some() {
        model.raise_error(GO_BACK_WHILE_SCORING.to_string());
        return crux_core::render::render();
    }
    let entry = active.current_entry();
    let item = model.items.iter().find(|i| i.id == entry.plan.item_id);
    match back_to(active, item) {
        Some(BackTo::Key(key)) => {
            let entry_id = entry.id.clone();
            let left = entry.open_play().map(|p| p.id.clone());
            let variation_ids = entry
                .open_play()
                .map(|p| p.variation_ids.clone())
                .unwrap_or_default();
            let way = PlayWay {
                key: Some(key),
                variation_ids,
            };
            let command = switch_play(model, entry_id, way, now, reading);
            let SessionStatus::Active(ref active) = model.session_status else {
                return command;
            };
            let open = active.current_entry().open_play().map(|p| p.id.clone());
            if let Some(left) = left.filter(|left| open.as_ref() != Some(left)) {
                model.gone_back_from.push(left);
            }
            command
        }
        Some(BackTo::Item) => go_back_an_item(model, now, &reading),
        None => {
            model.raise_error(NOTHING_TO_GO_BACK_TO.to_string());
            crux_core::render::render()
        }
    }
}

fn go_back_an_item(
    model: &mut Model,
    now: DateTime<Utc>,
    reading: &TempoReading,
) -> Command<Effect, Event> {
    let SessionStatus::Active(ref mut active) = model.session_status else {
        return crux_core::render::render();
    };
    let index = active.current_index;
    // Both items open a play later, one now and one on the way forward again (#3066).
    let full = active.entries[index - 1..=index]
        .iter()
        .find_map(|e| validation::validate_play_capacity(e).err());
    if let Some(e) = full {
        model.raise_error(e.to_string());
        return crux_core::render::render();
    }
    let left = &mut active.entries[index];
    let paused = left
        .open_play()
        .is_some_and(|play| pause_open(play).is_some());
    let stamp = close_open_play(left, now, reading);
    left.duration_secs = item_seconds(left);

    active.current_index = index - 1;
    active.current_item_started_at = carry_on(&mut active.entries[index - 1], now, paused);
    model.last_error = None;
    let persist = persist_active(active);
    report_stamp(model, stamp);
    persist
}

fn finish(model: &mut Model, summary: SummarySession, stamp: TempoStamp) -> Command<Effect, Event> {
    model.session_status = SessionStatus::Summary(summary);
    model.gone_back_from.clear();
    model.last_error = None;
    report_stamp(model, stamp);
    crux_core::render::render()
}

pub(super) fn update_reflection_draft(
    model: &mut Model,
    mut answers: ReflectionAnswers,
) -> Command<Effect, Event> {
    let SessionStatus::Active(ref active) = model.session_status else {
        return crux_core::render::render();
    };
    let entry = active.current_entry();
    answers.marks.retain(|mark| mark.score != 0);
    tidy_answers_note(&mut answers);
    tidy_play_notes(&mut answers);
    let note_refusal = active
        .reflection
        .as_ref()
        .and_then(|draft| keep_last_good_notes(&mut answers, &draft.answers.notes));
    for way in &mut answers.ways {
        way.key = written_key_as_none(model, &entry.plan.item_id, way.key);
    }
    if active.reflection.is_none() {
        return crux_core::render::render();
    }
    // The key sheet closes only on a draft the core kept (#3004).
    if !draft_answers_valid(entry, &answers) || !draft_ways_valid(entry, &answers.ways, model) {
        model.raise_error(REFLECTION_REFUSED);
        return crux_core::render::render();
    }
    answers.ways.retain(|row| {
        !entry.play(&row.play_id).is_some_and(|play| {
            let read = |key| item_reads_as(model, &entry.plan.item_id, key);
            PlayWay {
                key: read(play.key),
                variation_ids: play.variation_ids.clone(),
            }
            .is_same_way(&PlayWay {
                key: read(row.key),
                variation_ids: row.variation_ids.clone(),
            })
        })
    });
    let SessionStatus::Active(ref mut active) = model.session_status else {
        return crux_core::render::render();
    };
    if let Some(draft) = active.reflection.as_mut() {
        draft.answers = answers;
    }
    let persist = persist_active(active);
    // A kept draft lifts an earlier refusal, or the key sheet's Done reads it.
    model.last_error = None;
    if let Some(refusal) = note_refusal {
        model.raise_error(refusal);
    }
    persist
}

/// A note over the limit keeps that key's last good one, so the rest of the
/// draft still reaches crash recovery (#3004).
fn keep_last_good_notes(answers: &mut ReflectionAnswers, drafted: &[DraftNote]) -> Option<String> {
    let mut refusal = None;
    answers.notes = std::mem::take(&mut answers.notes)
        .into_iter()
        .filter_map(|row| match validation::validate_play_note(&row.note) {
            Ok(()) => Some(row),
            Err(e) => {
                refusal.get_or_insert(e.to_string());
                drafted.iter().find(|d| d.play_id == row.play_id).cloned()
            }
        })
        .collect();
    refusal
}

const REFLECTION_REFUSED: &str = "Couldn't save the reflection.";

pub(super) fn submit_reflection(
    model: &mut Model,
    next_item_started_at: DateTime<Utc>,
    mut answers: ReflectionAnswers,
) -> Command<Effect, Event> {
    let SessionStatus::Active(ref active) = model.session_status else {
        model.raise_error("Not in active state".to_string());
        return crux_core::render::render();
    };
    let Some(draft) = active.reflection.clone() else {
        model.raise_error(REFLECTION_REFUSED);
        return crux_core::render::render();
    };
    let entry = active.current_entry();
    let entry_id = entry.id.clone();
    // The sheet's selector reads 0 as no mark, here and in the draft.
    answers.marks.retain(|mark| mark.score != 0);
    tidy_answers_note(&mut answers);
    tidy_play_notes(&mut answers);
    // Checked whole before the entry closes: once it has moved on, a refusal
    // would leave the sheet nothing to retry (#1945).
    let note_refused =
        validation::validate_entry_notes(&Some(answers.note.clone())).and_then(|()| {
            answers
                .notes
                .iter()
                .try_for_each(|n| validation::validate_play_note(&n.note))
        });
    if let Err(e) = note_refused {
        model.raise_error(e.to_string());
        return crux_core::render::render();
    }
    let markable = |play_id: &str| {
        entry
            .play(play_id)
            .is_some_and(|play| play_would_survive_drop(entry, play, &model.gone_back_from))
    };
    // A stray play offers Change but is dropped as the entry closes, so its
    // way has nothing left to land on.
    answers.ways.retain(|way| markable(&way.play_id));
    let valid = draft_answers_valid(entry, &answers)
        && draft_ways_valid(entry, &answers.ways, model)
        && answers.marks.iter().all(|m| markable(&m.play_id))
        && answers.tempos.iter().all(|t| markable(&t.play_id))
        && answers.notes.iter().all(|n| markable(&n.play_id));
    if !valid {
        model.raise_error(REFLECTION_REFUSED);
        return crux_core::render::render();
    }
    // A score left untouched keeps the one it started on, last time's or the
    // suggested, taken as agreement (decided 2026-11-25, #3004).
    let kept: Vec<DraftMark> = entry
        .plays
        .iter()
        .filter(|play| markable(&play.id))
        .filter(|play| !answers.marks.iter().any(|m| m.play_id == play.id))
        .map(|play| DraftMark {
            play_id: play.id.clone(),
            score: sheet_start_score(model, entry, play, &answers.way_of(play)),
        })
        .collect();
    answers.marks.extend(kept);

    let mut commands = Vec::new();
    if !answers.note.is_empty() {
        commands.push(super::summary::update_entry_notes(
            model,
            entry_id.clone(),
            Some(answers.note),
        ));
    }
    commands.push(next_item(
        model,
        draft.now,
        next_item_started_at,
        draft.reading,
    ));
    for mark in answers.marks {
        commands.push(super::summary::update_entry_score(
            model,
            entry_id.clone(),
            mark.play_id,
            Some(mark.score),
        ));
    }
    for way in answers.ways {
        let play_way = PlayWay {
            key: way.key,
            variation_ids: way.variation_ids,
        };
        commands.push(super::summary::update_play_way(
            model,
            entry_id.clone(),
            way.play_id,
            play_way,
        ));
    }
    for row in answers.notes {
        commands.push(super::summary::update_play_note(
            model,
            entry_id.clone(),
            row.play_id,
            row.note,
        ));
    }
    for row in answers.tempos {
        commands.push(super::summary::update_entry_tempo(
            model,
            entry_id.clone(),
            row.play_id,
            Some(row.tempo),
            true,
            row.click,
        ));
    }
    Command::all(commands)
}

fn tidy_answers_note(answers: &mut ReflectionAnswers) {
    answers.note =
        validation::trimmed_nonempty(Some(std::mem::take(&mut answers.note))).unwrap_or_default();
}

fn tidy_play_notes(answers: &mut ReflectionAnswers) {
    answers.notes = std::mem::take(&mut answers.notes)
        .into_iter()
        .filter_map(|row| {
            validation::trimmed_nonempty(Some(row.note)).map(|note| DraftNote {
                play_id: row.play_id,
                note,
            })
        })
        .collect();
}

fn draft_ways_valid(entry: &SetlistEntry, ways: &[DraftWay], model: &Model) -> bool {
    let mut seen = std::collections::HashSet::new();
    ways.iter().all(|row| {
        let way = PlayWay {
            key: row.key,
            variation_ids: row.variation_ids.clone(),
        };
        seen.insert(row.play_id.as_str())
            && validation::validate_play_belongs(entry, &row.play_id).is_ok()
            && validation::validate_play_way(&way, entry.play(&row.play_id), model).is_ok()
    })
}

fn draft_answers_valid(entry: &SetlistEntry, answers: &ReflectionAnswers) -> bool {
    let distinct = |ids: Vec<&str>| {
        let count = ids.len();
        ids.into_iter()
            .collect::<std::collections::HashSet<_>>()
            .len()
            == count
    };
    if !distinct(answers.marks.iter().map(|m| m.play_id.as_str()).collect())
        || !distinct(answers.tempos.iter().map(|t| t.play_id.as_str()).collect())
        || !distinct(answers.notes.iter().map(|n| n.play_id.as_str()).collect())
    {
        return false;
    }
    let marks_valid = answers.marks.iter().all(|mark| {
        validation::validate_score(mark.score).is_ok()
            && validation::validate_play_belongs(entry, &mark.play_id).is_ok()
    });
    let tempos_valid = answers.tempos.iter().all(|row| {
        let crotchets = row
            .click
            .as_ref()
            .map_or(row.tempo, |c| c.metre.crotchet_bpm(row.tempo));
        row.click
            .as_ref()
            .is_none_or(|c| validation::validate_click_state(c).is_ok())
            && validation::validate_achieved_tempo(&Some(crotchets)).is_ok()
            && validation::validate_play_belongs(entry, &row.play_id).is_ok()
    });
    let notes_valid = answers.notes.iter().all(|row| {
        validation::validate_play_note(&row.note).is_ok()
            && validation::validate_play_belongs(entry, &row.play_id).is_ok()
    });
    marks_valid
        && tempos_valid
        && notes_valid
        && validation::validate_entry_notes(&Some(answers.note.clone())).is_ok()
}

/// The written key is stored as `None`, so a way named in it reads the same
/// as one that never named a key.
pub(super) fn written_key_as_none(
    model: &Model,
    item_id: &str,
    key: Option<crate::domain::key::Key>,
) -> Option<crate::domain::key::Key> {
    let written = model
        .items
        .iter()
        .find(|i| i.id == item_id)
        .and_then(|i| i.key);
    key.filter(|named| !written.is_some_and(|written| named.same_key(&written)))
}
