use super::building::*;
use super::plays::*;
use super::summary::SAVE_FAILED;
use super::*;
use crate::app::AppEffect;
use crate::app::Intrada;
use crate::domain::item::Item;
use crate::domain::practice_defaults::{PracticeDefaults, PracticeDefaultsEvent};
use crux_core::App;

/// True when every `group_id` occupies a single contiguous run: the block
/// invariant a reorder must never break.
fn groups_contiguous(entries: &[SetlistEntry]) -> bool {
    let mut closed: std::collections::HashSet<&str> = std::collections::HashSet::new();
    let mut current: Option<&str> = None;
    for entry in entries {
        let g = entry.plan.group_id.as_deref();
        if g != current {
            if let Some(prev) = current {
                closed.insert(prev);
            }
            if let Some(g) = g {
                if closed.contains(g) {
                    return false;
                }
            }
            current = g;
        }
    }
    true
}

fn model_with_library() -> Model {
    let now = Utc::now();
    Model {
        items: vec![
            Item {
                id: "piece-1".to_string(),
                title: "Moonlight Sonata".to_string(),
                kind: ItemKind::Piece,
                composer: Some("Beethoven".to_string()),
                key: None,
                tempo: None,
                notes: None,
                tags: vec![],
                created_at: now,
                updated_at: now,
                exercise_links: vec![],
                priority: false,
                chord_chart: None,
                variation_ids: vec![],
                keys: vec![],
                photo_id: None,
                metre: None,
                include_in_warm_up: false,
            },
            Item {
                id: "piece-2".to_string(),
                title: "Clair de Lune".to_string(),
                kind: ItemKind::Piece,
                composer: Some("Debussy".to_string()),
                key: None,
                tempo: None,
                notes: None,
                tags: vec![],
                created_at: now,
                updated_at: now,
                exercise_links: vec![],
                priority: false,
                chord_chart: None,
                variation_ids: vec![],
                keys: vec![],
                photo_id: None,
                metre: None,
                include_in_warm_up: false,
            },
            Item {
                id: "exercise-1".to_string(),
                title: "C Major Scale".to_string(),
                kind: ItemKind::Exercise,
                composer: None,
                key: None,
                tempo: None,
                notes: None,
                tags: vec![],
                created_at: now,
                updated_at: now,
                exercise_links: vec![],
                priority: false,
                chord_chart: None,
                variation_ids: vec![],
                keys: vec![],
                photo_id: None,
                metre: None,
                include_in_warm_up: false,
            },
        ]
        .into(),
        ..Default::default()
    }
}

fn update(model: &mut Model, event: Event) {
    let app = Intrada;
    let _cmd = app.update(event, model);
}

// --- Block grouping (related exercises travel with a piece) ---

fn linked_model() -> Model {
    let now = Utc::now();
    let mk = |id: &str, title: &str, kind: ItemKind, linked: &[&str]| Item {
        id: id.to_string(),
        title: title.to_string(),
        kind,
        composer: None,
        key: None,
        tempo: None,
        notes: None,
        tags: vec![],
        exercise_links: crate::domain::link::links_to(linked, now),
        created_at: now,
        updated_at: now,
        priority: false,
        chord_chart: None,
        variation_ids: vec![],
        keys: vec![],
        photo_id: None,
        metre: None,
        include_in_warm_up: false,
    };
    Model {
        items: vec![
            mk("piece-P", "Sonata", ItemKind::Piece, &["ex-A", "ex-B"]),
            mk("piece-Q", "Nocturne", ItemKind::Piece, &[]),
            mk("piece-R", "Etude", ItemKind::Piece, &["ex-C"]),
            mk("ex-A", "Scales", ItemKind::Exercise, &[]),
            mk("ex-B", "Arpeggios", ItemKind::Exercise, &[]),
            mk("ex-C", "Sight-reading", ItemKind::Exercise, &[]),
            mk("ex-D", "Trills", ItemKind::Exercise, &[]),
        ]
        .into(),
        ..Default::default()
    }
}

fn building_entries(model: &Model) -> &[SetlistEntry] {
    match &model.session_status {
        SessionStatus::Building(b) => &b.entries,
        _ => panic!("expected Building state"),
    }
}

fn session_entries(model: &Model) -> &[SetlistEntry] {
    match &model.session_status {
        SessionStatus::Building(b) => &b.entries,
        SessionStatus::Active(a) => &a.entries,
        SessionStatus::Summary(s) => &s.entries,
        SessionStatus::Idle => panic!("expected a session"),
    }
}

fn play_of(entry: &SetlistEntry) -> &Play {
    entry.open_play().expect("the entry has an open play")
}

fn first_play_id(model: &Model, entry_id: &str) -> String {
    session_entries(model)
        .iter()
        .find(|e| e.id == entry_id)
        .expect("the entry is in the session")
        .plays
        .first()
        .expect("the entry has a play")
        .id
        .clone()
}

fn ids(model: &Model) -> Vec<String> {
    building_entries(model)
        .iter()
        .map(|e| e.plan.item_id.clone())
        .collect()
}

fn add(model: &mut Model, item_id: &str) {
    update(
        model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: item_id.to_string(),
        }),
    );
}

fn group_of(model: &Model, item_id: &str) -> Option<String> {
    building_entries(model)
        .iter()
        .find(|e| e.plan.item_id == item_id)
        .and_then(|e| e.plan.group_id.clone())
}

#[test]
fn start_building_with_seeds_exercise_from_idle() {
    let mut m = linked_model();
    update(
        &mut m,
        Event::Session(SessionEvent::StartBuildingWith {
            item_id: "ex-C".to_string(),
        }),
    );
    let e = building_entries(&m);
    assert_eq!(e.len(), 1);
    assert_eq!(e[0].plan.item_id, "ex-C");
    assert_eq!(e[0].plan.group_id, None);
    assert_eq!(m.last_error, None);
}

#[test]
fn start_building_with_piece_forms_block() {
    let mut m = linked_model();
    update(
        &mut m,
        Event::Session(SessionEvent::StartBuildingWith {
            item_id: "piece-P".to_string(),
        }),
    );
    assert_eq!(ids(&m), ["ex-A", "ex-B", "piece-P"]);
    let e = building_entries(&m);
    let block = group_of(&m, "piece-P").expect("the piece anchors a block");
    assert!(e
        .iter()
        .all(|x| x.plan.group_id.as_deref() == Some(block.as_str())));
}

#[test]
fn start_building_with_rejects_when_not_idle() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "ex-A");
    update(
        &mut m,
        Event::Session(SessionEvent::StartBuildingWith {
            item_id: "ex-C".to_string(),
        }),
    );
    assert_eq!(
        m.last_error.as_deref(),
        Some("A practice is already in progress")
    );
    assert_eq!(ids(&m), ["ex-A"], "existing setlist untouched");
}

#[test]
fn start_building_with_unknown_item_stays_idle() {
    let mut m = linked_model();
    update(
        &mut m,
        Event::Session(SessionEvent::StartBuildingWith {
            item_id: "nope".to_string(),
        }),
    );
    assert_eq!(m.last_error.as_deref(), Some("Item not found: nope"));
    assert!(
        matches!(m.session_status, SessionStatus::Idle),
        "a failed seed must not leave an empty building session"
    );
}

// ── An added item's time (#3111) ──────────────────────────────────

fn played_for(item_id: &str, kind: ItemKind, secs: u64) -> PracticeSession {
    let mut entry = SetlistEntry::from_plan(
        format!("entry-{item_id}"),
        0,
        "Played",
        PlannedItem::new(item_id, kind),
    );
    entry.status = EntryStatus::Completed;
    entry.duration_secs = secs;
    PracticeSession {
        entries: vec![entry],
        ..PracticeSession::fixture(&format!("played-{item_id}"))
    }
}

fn planned_secs(model: &Model, item_id: &str) -> Option<u32> {
    building_entries(model)
        .iter()
        .find(|e| e.plan.item_id == item_id)
        .and_then(|e| e.plan.duration_secs)
}

#[test]
fn an_item_never_played_arrives_with_the_default_item_time() {
    let mut m = model_with_library();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-1");
    assert_eq!(planned_secs(&m, "piece-1"), Some(600));
}

#[test]
fn an_item_played_before_arrives_with_its_usual_time() {
    let mut m = model_with_library();
    m.sessions = vec![played_for("piece-1", ItemKind::Piece, 720)].into();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-1");
    add(&mut m, "piece-2");
    assert_eq!(planned_secs(&m, "piece-1"), Some(11 * 60), "usual time 11");
    assert_eq!(planned_secs(&m, "piece-2"), Some(600), "never played");
}

#[test]
fn a_changed_default_reaches_the_next_added_item_only() {
    let mut m = model_with_library();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-1");
    update(
        &mut m,
        Event::PracticeDefaults(PracticeDefaultsEvent::Save(PracticeDefaults {
            item_minutes: Some(15),
            ..PracticeDefaults::default()
        })),
    );
    add(&mut m, "piece-2");
    assert_eq!(planned_secs(&m, "piece-1"), Some(600), "already added");
    assert_eq!(planned_secs(&m, "piece-2"), Some(900));
}

#[test]
fn practise_this_and_related_exercises_each_take_their_own_time() {
    let mut m = linked_model();
    m.sessions = vec![played_for("ex-A", ItemKind::Exercise, 240)].into();
    update(
        &mut m,
        Event::PracticeDefaults(PracticeDefaultsEvent::Save(PracticeDefaults {
            item_minutes: Some(5),
            ..PracticeDefaults::default()
        })),
    );
    update(
        &mut m,
        Event::Session(SessionEvent::StartBuildingWith {
            item_id: "piece-P".to_string(),
        }),
    );
    assert_eq!(ids(&m), ["ex-A", "ex-B", "piece-P"]);
    assert_eq!(planned_secs(&m, "ex-A"), Some(8 * 60), "usual time 8");
    assert_eq!(planned_secs(&m, "ex-B"), Some(300));
    assert_eq!(planned_secs(&m, "piece-P"), Some(300));
}

#[test]
fn a_usual_time_past_an_hour_arrives_at_the_hour() {
    let mut m = model_with_library();
    m.sessions = (0..20)
        .map(|d| PracticeSession {
            id: format!("long-{d}"),
            started_at: PracticeSession::fixture("x").started_at + chrono::Duration::days(d),
            ..played_for("piece-1", ItemKind::Piece, 4 * 3600)
        })
        .collect::<Vec<_>>()
        .into();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-1");
    assert_eq!(planned_secs(&m, "piece-1"), Some(3600));
}

#[test]
fn an_exercise_added_to_a_block_arrives_with_its_time() {
    let mut m = linked_model();
    m.sessions = vec![played_for("ex-A", ItemKind::Exercise, 240)].into();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    let entry_id = entry_id_of(&m, "ex-A");
    update(
        &mut m,
        Event::Session(SessionEvent::RemoveFromSetlist { entry_id }),
    );
    let g = group_of(&m, "piece-P").unwrap();
    for item in ["ex-A", "ex-D"] {
        update(
            &mut m,
            Event::Session(SessionEvent::AddExerciseToBlock {
                group_id: g.clone(),
                item_id: item.to_string(),
            }),
        );
    }
    assert_eq!(planned_secs(&m, "ex-A"), Some(8 * 60), "usual time 8");
    assert_eq!(planned_secs(&m, "ex-D"), Some(600), "never played");
}

fn active_secs(model: &Model, item_id: &str) -> Option<u32> {
    session_entries(model)
        .iter()
        .find(|e| e.plan.item_id == item_id)
        .and_then(|e| e.plan.duration_secs)
}

#[test]
fn a_start_stretches_an_untouched_time_and_leaves_a_hand_set_one() {
    let mut m = model_with_library();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut m,
        Event::Session(SessionEvent::SetSessionLength { length_mins: 40 }),
    );
    add(&mut m, "piece-1");
    add(&mut m, "piece-2");
    let set_by_hand = entry_id_of(&m, "piece-2");
    set_duration(&mut m, &set_by_hand, Some(300));

    update(
        &mut m,
        Event::Session(SessionEvent::StartSession { now: Utc::now() }),
    );
    assert_eq!(active_secs(&m, "piece-2"), Some(300), "set by hand");
    assert_eq!(active_secs(&m, "piece-1"), Some(35 * 60), "stretched");
}

#[test]
fn a_start_with_every_time_set_by_hand_stretches_nothing() {
    let mut m = model_with_library();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut m,
        Event::Session(SessionEvent::SetSessionLength { length_mins: 40 }),
    );
    add(&mut m, "piece-1");
    add(&mut m, "piece-2");
    for item in ["piece-1", "piece-2"] {
        let entry = entry_id_of(&m, item);
        set_duration(&mut m, &entry, Some(600));
    }

    update(
        &mut m,
        Event::Session(SessionEvent::StartSession { now: Utc::now() }),
    );
    assert_eq!(active_secs(&m, "piece-1"), Some(600));
    assert_eq!(active_secs(&m, "piece-2"), Some(600));
}

// ── The countdown clock (#2789) ──────────────────────────────────

fn start_with_length(length_mins: u16, now: DateTime<Utc>) -> Model {
    let mut m = model_with_library();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut m,
        Event::Session(SessionEvent::SetSessionLength { length_mins }),
    );
    update(
        &mut m,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-1".to_string(),
        }),
    );
    update(&mut m, Event::Session(SessionEvent::StartSession { now }));
    m
}

#[test]
fn starting_a_timed_session_carries_todays_length() {
    let m = start_with_length(30, Utc::now());
    let SessionStatus::Active(ref active) = m.session_status else {
        panic!("expected Active");
    };
    assert_eq!(active.length_mins, Some(30));
}

#[test]
fn a_timed_session_ends_at_its_start_plus_the_length() {
    let now = Utc::now();
    let m = start_with_length(30, now);
    let view = Intrada.view(&m).active_session.expect("active view");
    assert_eq!(
        view.ends_at,
        Some((now + chrono::Duration::minutes(30)).to_rfc3339())
    );
}

#[test]
fn the_end_instant_round_trips_on_ffi_bincode_wire() {
    let m = start_with_length(30, Utc::now());
    let view = Intrada.view(&m).active_session.expect("active view");
    assert!(view.ends_at.is_some());
    crate::domain::types::assert_round_trips(view);
}

/// A session started before #3110, recovered or stored, may have no length.
#[test]
fn a_session_with_no_length_has_no_end() {
    let mut m = start_with_length(30, Utc::now());
    let SessionStatus::Active(ref mut active) = m.session_status else {
        panic!("expected Active");
    };
    active.length_mins = None;
    let view = Intrada.view(&m).active_session.expect("active view");
    assert_eq!(view.ends_at, None);
}

// ── Reflection ───────────────────────────────────────────────────

#[test]
fn prepare_reflection_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::PrepareReflection {
        now: Utc::now(),
        reading: TempoReading::silent(),
    }));
}

#[test]
fn resume_from_reflection_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::ResumeFromReflection {
        now: Utc::now(),
    }));
}

// ── Building the setlist ─────────────────────────────────────────

#[test]
fn add_to_setlist_is_idempotent_by_item_id() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "ex-C");
    add(&mut m, "ex-C");
    assert_eq!(ids(&m), ["ex-C"], "second add of the same item is a no-op");
    assert_eq!(m.last_error, None);
}

#[test]
fn add_piece_twice_does_not_duplicate_block() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    add(&mut m, "piece-P");
    assert_eq!(ids(&m), ["ex-A", "ex-B", "piece-P"]);
    assert_eq!(m.last_error, None);
}

#[test]
fn re_adding_present_piece_is_a_full_no_op_even_with_new_relateds() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-Q");
    let Some(piece) = m.items.iter_mut().find(|i| i.id == "piece-Q") else {
        panic!("the fixture has piece-Q");
    };
    piece.exercise_links = crate::domain::link::links_to(&["ex-C"], chrono::Utc::now());
    add(&mut m, "piece-Q");
    assert_eq!(
        ids(&m),
        ["piece-Q"],
        "membership no-op wins; newly linked relateds come in by removing and re-adding"
    );
}

#[test]
fn add_piece_pulls_related_into_a_block_related_first() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    let e = building_entries(&m);
    assert_eq!(ids(&m), ["ex-A", "ex-B", "piece-P"]);
    let g = e[0].plan.group_id.clone();
    assert!(g.is_some(), "block has a group_id");
    assert!(
        e.iter().all(|x| x.plan.group_id == g),
        "all three share the group"
    );
    assert_eq!((e[0].position, e[1].position, e[2].position), (0, 1, 2));
}

#[test]
fn add_piece_without_related_is_standalone() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-Q");
    let e = building_entries(&m);
    assert_eq!(e.len(), 1);
    assert_eq!(e[0].plan.group_id, None);
}

#[test]
fn add_exercise_directly_is_standalone() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "ex-C");
    let e = building_entries(&m);
    assert_eq!(e.len(), 1);
    assert_eq!(e[0].plan.group_id, None);
}

#[test]
fn add_piece_skips_already_present_related() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "ex-A");
    add(&mut m, "piece-P");
    let e = building_entries(&m);
    assert_eq!(
        e.iter().filter(|x| x.plan.item_id == "ex-A").count(),
        1,
        "ex-A not duplicated"
    );
    assert_eq!(ids(&m), ["ex-A", "ex-B", "piece-P"]);
    assert_eq!(
        e[0].plan.group_id, None,
        "the pre-existing ex-A stays standalone"
    );
    let block = group_of(&m, "piece-P").expect("the piece anchors a block");
    assert_eq!(
        e[1].plan.group_id.as_deref(),
        Some(block.as_str()),
        "ex-B + piece form the block"
    );
}

#[test]
fn add_exercise_to_block_inserts_before_anchor_piece() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    let g = group_of(&m, "piece-P").unwrap();
    update(
        &mut m,
        Event::Session(SessionEvent::AddExerciseToBlock {
            group_id: g.clone(),
            item_id: "ex-D".to_string(),
        }),
    );
    assert_eq!(m.last_error, None);
    assert_eq!(ids(&m), ["ex-A", "ex-B", "ex-D", "piece-P"]);
    assert_eq!(group_of(&m, "ex-D"), Some(g.clone()));
    assert!(groups_contiguous(building_entries(&m)));
}

#[test]
fn add_exercise_to_block_rejects_unknown_group() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    update(
        &mut m,
        Event::Session(SessionEvent::AddExerciseToBlock {
            group_id: "no-such-group".to_string(),
            item_id: "ex-D".to_string(),
        }),
    );
    assert_eq!(
        m.last_error.as_deref(),
        Some("Block 'no-such-group' not found in setlist")
    );
    assert_eq!(ids(&m), ["ex-A", "ex-B", "piece-P"], "setlist untouched");
}

#[test]
fn add_exercise_to_block_rejects_non_exercise_item() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    let g = group_of(&m, "piece-P").unwrap();
    update(
        &mut m,
        Event::Session(SessionEvent::AddExerciseToBlock {
            group_id: g,
            item_id: "piece-Q".to_string(),
        }),
    );
    assert_eq!(
        m.last_error.as_deref(),
        Some("Only an exercise can be added to a block")
    );
    assert_eq!(ids(&m), ["ex-A", "ex-B", "piece-P"], "setlist untouched");
}

#[test]
fn add_exercise_to_block_is_idempotent_by_item_id() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    let g = group_of(&m, "piece-P").unwrap();
    for _ in 0..2 {
        update(
            &mut m,
            Event::Session(SessionEvent::AddExerciseToBlock {
                group_id: g.clone(),
                item_id: "ex-D".to_string(),
            }),
        );
    }
    assert_eq!(m.last_error, None);
    assert_eq!(ids(&m), ["ex-A", "ex-B", "ex-D", "piece-P"]);
}

#[test]
fn remove_block_removes_piece_and_related() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "ex-C");
    add(&mut m, "piece-P");
    let g = group_of(&m, "piece-P").unwrap();
    update(
        &mut m,
        Event::Session(SessionEvent::RemoveBlock { group_id: g }),
    );
    assert!(m.last_error.is_none());
    assert_eq!(ids(&m), ["ex-C"]);
}

#[test]
fn keep_only_piece_drops_related_and_destandalones() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    let g = group_of(&m, "piece-P").unwrap();
    update(
        &mut m,
        Event::Session(SessionEvent::KeepOnlyPiece { group_id: g }),
    );
    let e = building_entries(&m);
    assert_eq!(ids(&m), ["piece-P"]);
    assert_eq!(e[0].plan.group_id, None, "lone piece is no longer a block");
}

#[test]
fn ungroup_block_keeps_items_in_place() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    let g = group_of(&m, "piece-P").unwrap();
    update(
        &mut m,
        Event::Session(SessionEvent::UngroupBlock { group_id: g }),
    );
    let e = building_entries(&m);
    assert_eq!(ids(&m), ["ex-A", "ex-B", "piece-P"]);
    assert!(e.iter().all(|x| x.plan.group_id.is_none()));
}

#[test]
fn ungroup_all_clears_every_group() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    add(&mut m, "ex-C");
    update(&mut m, Event::Session(SessionEvent::UngroupAllBlocks));
    assert!(building_entries(&m)
        .iter()
        .all(|x| x.plan.group_id.is_none()));
}

#[test]
fn building_view_projects_blocks_and_standalones() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    add(&mut m, "ex-C");
    let vm = Intrada.view(&m);
    let b = vm.building_setlist.expect("building view");
    assert_eq!(b.item_count, 4);
    assert_eq!(b.blocks.len(), 2);
    let block = &b.blocks[0];
    let anchor = group_of(&m, "piece-P").expect("the piece anchors a block");
    assert_eq!(block.group_id.as_deref(), Some(anchor.as_str()));
    assert_eq!(block.piece_title.as_deref(), Some("Sonata"));
    assert_eq!(block.related_count, 2);
    assert_eq!(block.entries.len(), 3);
    let solo = &b.blocks[1];
    assert_eq!(solo.group_id, None);
    assert_eq!(solo.piece_title, None);
    assert_eq!(solo.related_count, 0);
}

#[test]
fn two_adjacent_blocks_project_separately() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P"); // block G1: ex-A, ex-B, piece-P
    add(&mut m, "piece-R"); // block G2: ex-C, piece-R
    assert_eq!(ids(&m), ["ex-A", "ex-B", "piece-P", "ex-C", "piece-R"]);
    let g1 = group_of(&m, "piece-P");
    let g2 = group_of(&m, "piece-R");
    assert!(g1.is_some() && g2.is_some() && g1 != g2, "distinct blocks");
    let b = Intrada.view(&m).building_setlist.unwrap();
    assert_eq!(b.blocks.len(), 2);
    assert_eq!(b.item_count, 5);
    assert_eq!(b.blocks[0].piece_title.as_deref(), Some("Sonata"));
    assert_eq!(b.blocks[0].related_count, 2);
    assert_eq!(b.blocks[1].piece_title.as_deref(), Some("Etude"));
    assert_eq!(b.blocks[1].related_count, 1);
}

#[test]
fn a_block_cannot_take_an_item_already_elsewhere_in_the_session() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P"); // block G1: ex-A, ex-B, piece-P
    add(&mut m, "piece-R"); // block G2: ex-C, piece-R
    add(&mut m, "ex-D");
    let b = Intrada.view(&m).building_setlist.unwrap();
    let taken = |i: usize| {
        let mut ids = b.blocks[i].taken_elsewhere.clone();
        ids.sort();
        ids
    };
    assert_eq!(taken(0), ["ex-C", "ex-D", "piece-R"]);
    assert_eq!(taken(1), ["ex-A", "ex-B", "ex-D", "piece-P"]);
    assert!(
        taken(2).is_empty(),
        "a standalone item is not a block, so nothing joins it"
    );
}

// ── The builder's drag moves (#1957) ──

/// Units in order: [ex-A ex-B piece-P] [ex-D] [ex-C piece-R] [piece-Q].
fn four_unit_model() -> Model {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P");
    add(&mut m, "ex-D");
    add(&mut m, "piece-R");
    add(&mut m, "piece-Q");
    assert_eq!(
        ids(&m),
        ["ex-A", "ex-B", "piece-P", "ex-D", "ex-C", "piece-R", "piece-Q"]
    );
    m
}

fn entry_id_of(model: &Model, item_id: &str) -> String {
    building_entries(model)
        .iter()
        .find(|e| e.plan.item_id == item_id)
        .map_or_else(|| format!("no-entry-{item_id}"), |e| e.id.clone())
}

fn move_unit(model: &mut Model, item_id: &str, new_position: usize) {
    let entry_id = entry_id_of(model, item_id);
    update(
        model,
        Event::Session(SessionEvent::MoveUnit {
            entry_id,
            new_position,
        }),
    );
}

fn move_related(model: &mut Model, item_id: &str, new_position: usize) {
    let entry_id = entry_id_of(model, item_id);
    update(
        model,
        Event::Session(SessionEvent::MoveRelated {
            entry_id,
            new_position,
        }),
    );
}

#[test]
fn move_unit_moves_the_unit_holding_the_entry() {
    let cases: &[(&str, usize, [&str; 7])] = &[
        (
            "ex-D",
            0,
            [
                "ex-D", "ex-A", "ex-B", "piece-P", "ex-C", "piece-R", "piece-Q",
            ],
        ),
        (
            "ex-D",
            2,
            [
                "ex-A", "ex-B", "piece-P", "ex-C", "piece-R", "ex-D", "piece-Q",
            ],
        ),
        (
            "piece-Q",
            0,
            [
                "piece-Q", "ex-A", "ex-B", "piece-P", "ex-D", "ex-C", "piece-R",
            ],
        ),
        (
            "ex-B",
            3,
            [
                "ex-D", "ex-C", "piece-R", "piece-Q", "ex-A", "ex-B", "piece-P",
            ],
        ),
        (
            "piece-P",
            1,
            [
                "ex-D", "ex-A", "ex-B", "piece-P", "ex-C", "piece-R", "piece-Q",
            ],
        ),
        (
            "piece-R",
            99,
            [
                "ex-A", "ex-B", "piece-P", "ex-D", "piece-Q", "ex-C", "piece-R",
            ],
        ),
        (
            "ex-D",
            1,
            [
                "ex-A", "ex-B", "piece-P", "ex-D", "ex-C", "piece-R", "piece-Q",
            ],
        ),
    ];
    for (item_id, new_position, expected) in cases {
        let mut m = four_unit_model();
        let groups_before: Vec<_> = building_entries(&m)
            .iter()
            .map(|e| (e.plan.item_id.clone(), e.plan.group_id.clone()))
            .collect();
        move_unit(&mut m, "ex-nowhere", 0);
        assert_eq!(
            m.last_error.as_deref(),
            Some("Entry 'no-entry-ex-nowhere' not found in setlist"),
            "a refused move first"
        );
        move_unit(&mut m, item_id, *new_position);
        assert!(
            m.last_error.is_none(),
            "{item_id} to {new_position}: {:?}",
            m.last_error
        );
        assert_eq!(ids(&m), expected, "{item_id} to {new_position}");
        assert!(groups_contiguous(building_entries(&m)));
        let mut groups_after: Vec<_> = building_entries(&m)
            .iter()
            .map(|e| (e.plan.item_id.clone(), e.plan.group_id.clone()))
            .collect();
        let mut groups_before = groups_before.clone();
        groups_before.sort();
        groups_after.sort();
        assert_eq!(groups_after, groups_before, "no entry changes block");
        let positions: Vec<_> = building_entries(&m).iter().map(|e| e.position).collect();
        assert_eq!(positions, (0..7).collect::<Vec<_>>(), "reindexed");
    }
}

#[test]
fn move_unit_with_an_unknown_entry_is_refused() {
    let mut m = four_unit_model();
    let before = ids(&m);
    move_unit(&mut m, "ex-nowhere", 0);
    assert_eq!(
        m.last_error.as_deref(),
        Some("Entry 'no-entry-ex-nowhere' not found in setlist")
    );
    assert_eq!(ids(&m), before);
}

#[test]
fn move_related_moves_an_exercise_within_its_block() {
    let cases: &[(&str, usize, [&str; 3])] = &[
        ("ex-B", 0, ["ex-B", "ex-A", "piece-P"]),
        ("ex-A", 1, ["ex-B", "ex-A", "piece-P"]),
        ("ex-A", 0, ["ex-A", "ex-B", "piece-P"]),
        ("ex-B", 1, ["ex-A", "ex-B", "piece-P"]),
    ];
    for (item_id, new_position, expected_block) in cases {
        let mut m = four_unit_model();
        move_related(&mut m, "piece-P", 0);
        assert_eq!(
            m.last_error.as_deref(),
            Some("Only a related exercise moves within its block"),
            "a refused move first"
        );
        move_related(&mut m, item_id, *new_position);
        assert!(
            m.last_error.is_none(),
            "{item_id} to {new_position}: {:?}",
            m.last_error
        );
        let got = ids(&m);
        assert_eq!(&got[..3], expected_block, "{item_id} to {new_position}");
        assert_eq!(
            &got[3..],
            ["ex-D", "ex-C", "piece-R", "piece-Q"],
            "the other units stay put"
        );
        assert!(groups_contiguous(building_entries(&m)));
        let group = group_of(&m, "piece-P");
        assert!(group.is_some());
        assert!(building_entries(&m)[..3]
            .iter()
            .all(|e| e.plan.group_id == group));
    }
}

#[test]
fn move_related_refuses_what_is_not_a_related_exercise_move() {
    let cases: &[(&str, usize, &str, &str)] = &[
        (
            "ex-A",
            2,
            "Invalid position: 2 (max: 1)",
            "past the related run, onto the anchor piece",
        ),
        (
            "ex-B",
            9,
            "Invalid position: 9 (max: 1)",
            "far past the run",
        ),
        (
            "piece-P",
            0,
            "Only a related exercise moves within its block",
            "the anchor piece itself",
        ),
        (
            "ex-D",
            0,
            "Only a related exercise moves within its block",
            "a standalone exercise",
        ),
        (
            "ex-nowhere",
            0,
            "Entry 'no-entry-ex-nowhere' not found in setlist",
            "an unknown entry",
        ),
    ];
    for (item_id, new_position, message, why) in cases {
        let mut m = four_unit_model();
        let before = ids(&m);
        move_related(&mut m, item_id, *new_position);
        assert_eq!(m.last_error.as_deref(), Some(*message), "{why}");
        assert_eq!(ids(&m), before, "{why}: order unchanged");
    }
}

// ── A drag in the builder's list (#2231) ──

/// A row named by item: an entry's row, or the header or add row of the block
/// anchored on that piece.
#[derive(Clone, Copy)]
enum Row {
    E(&'static str),
    H(&'static str),
    A(&'static str),
}

fn row_ref(model: &Model, row: Row) -> BuilderRowRef {
    let group_id = |piece| group_of(model, piece).unwrap_or_else(|| "no-group".to_string());
    match row {
        Row::E(item_id) => BuilderRowRef::Entry {
            entry_id: entry_id_of(model, item_id),
        },
        Row::H(piece) => BuilderRowRef::Header {
            group_id: group_id(piece),
        },
        Row::A(piece) => BuilderRowRef::AddRelated {
            group_id: group_id(piece),
        },
    }
}

/// The dragged row, then the rows it lands before and after.
type Drop = (Row, Option<Row>, Option<Row>);

fn move_row(model: &mut Model, (moved, before, after): Drop) {
    let event = SessionEvent::MoveRow {
        moved: row_ref(model, moved),
        before: before.map(|r| row_ref(model, r)),
        after: after.map(|r| row_ref(model, r)),
    };
    update(model, Event::Session(event));
}

/// Rows as the builder lists them: H(P) A B A(P) D H(R) C A(R) Q.
#[test]
fn a_dropped_row_moves_what_the_musician_dragged() {
    use Row::*;
    let cases: &[(Drop, [&str; 7], &str)] = &[
        (
            (E("ex-D"), Some(H("piece-P")), None),
            [
                "ex-D", "ex-A", "ex-B", "piece-P", "ex-C", "piece-R", "piece-Q",
            ],
            "a standalone item to the top",
        ),
        (
            (E("piece-Q"), Some(E("ex-C")), Some(H("piece-R"))),
            [
                "ex-A", "ex-B", "piece-P", "ex-D", "piece-Q", "ex-C", "piece-R",
            ],
            "dragged up into a block, it lands before that block",
        ),
        (
            (E("ex-D"), Some(E("ex-C")), Some(H("piece-R"))),
            [
                "ex-A", "ex-B", "piece-P", "ex-C", "piece-R", "ex-D", "piece-Q",
            ],
            "dragged down into a block, it lands after that block",
        ),
        (
            (H("piece-P"), None, Some(E("piece-Q"))),
            [
                "ex-D", "ex-C", "piece-R", "piece-Q", "ex-A", "ex-B", "piece-P",
            ],
            "a block by its header to the end",
        ),
        (
            (H("piece-R"), Some(H("piece-P")), None),
            [
                "ex-C", "piece-R", "ex-A", "ex-B", "piece-P", "ex-D", "piece-Q",
            ],
            "a block by its header to the top",
        ),
        (
            (E("ex-B"), Some(E("ex-A")), Some(H("piece-P"))),
            [
                "ex-B", "ex-A", "piece-P", "ex-D", "ex-C", "piece-R", "piece-Q",
            ],
            "a related exercise up within its block",
        ),
        (
            (E("ex-A"), Some(A("piece-P")), Some(E("ex-B"))),
            [
                "ex-B", "ex-A", "piece-P", "ex-D", "ex-C", "piece-R", "piece-Q",
            ],
            "a related exercise down within its block",
        ),
    ];
    for (drop, expected, why) in cases {
        let mut m = four_unit_model();
        move_unit(&mut m, "ex-nowhere", 0);
        assert!(m.last_error.is_some(), "a refused move first");
        move_row(&mut m, *drop);
        assert!(m.last_error.is_none(), "{why}: {:?}", m.last_error);
        assert_eq!(ids(&m), expected, "{why}");
        assert!(groups_contiguous(building_entries(&m)));
    }
}

#[test]
fn a_drop_that_changes_nothing_moves_nothing() {
    use Row::*;
    let cases: &[(Drop, &str)] = &[
        (
            (H("piece-P"), Some(A("piece-P")), Some(E("ex-B"))),
            "a header dropped among its own exercises",
        ),
        (
            (H("piece-P"), Some(E("ex-A")), None),
            "a header dropped at its own place",
        ),
        (
            (H("piece-P"), Some(E("ex-D")), Some(A("piece-P"))),
            "a header dropped just below its own block",
        ),
        (
            (E("ex-A"), Some(H("piece-P")), None),
            "a related exercise dropped above its block",
        ),
        (
            (E("ex-A"), Some(A("piece-R")), Some(E("ex-C"))),
            "a related exercise dropped in another block",
        ),
        (
            (E("ex-A"), Some(E("ex-B")), Some(H("piece-P"))),
            "a related exercise dropped where it was",
        ),
        (
            (E("ex-D"), Some(H("piece-R")), Some(A("piece-P"))),
            "a standalone item dropped where it was",
        ),
        (
            (E("ex-B"), Some(A("piece-P")), Some(E("ex-A"))),
            "the second related exercise dropped where it was",
        ),
        (
            (A("piece-P"), None, Some(E("piece-Q"))),
            "the add row does not move",
        ),
    ];
    for (drop, why) in cases {
        let mut m = four_unit_model();
        let order = ids(&m);
        move_unit(&mut m, "ex-nowhere", 0);
        let banner = m.last_error.clone();
        move_row(&mut m, *drop);
        assert_eq!(m.last_error, banner, "{why}: the banner stays");
        assert_eq!(ids(&m), order, "{why}");
    }
}

#[test]
fn a_drop_naming_a_row_not_in_the_list_is_refused() {
    let cases: &[(BuilderRowRef, &str)] = &[
        (
            BuilderRowRef::Entry {
                entry_id: "e-nowhere".to_string(),
            },
            "Entry 'e-nowhere' not found in setlist",
        ),
        (
            BuilderRowRef::Header {
                group_id: "g-nowhere".to_string(),
            },
            "Block 'g-nowhere' not found in setlist",
        ),
    ];
    for (unknown, message) in cases {
        let mut m = four_unit_model();
        let order = ids(&m);
        let moved = row_ref(&m, Row::E("ex-D"));
        for (moved, after) in [(unknown.clone(), None), (moved, Some(unknown.clone()))] {
            m.last_error = None;
            update(
                &mut m,
                Event::Session(SessionEvent::MoveRow {
                    moved,
                    before: None,
                    after,
                }),
            );
            assert_eq!(m.last_error.as_deref(), Some(*message));
            assert_eq!(ids(&m), order);
        }
    }
}

#[test]
fn a_block_names_its_piece_and_related_exercises() {
    let m = four_unit_model();
    let b = Intrada.view(&m).building_setlist.unwrap();
    let items = |entries: &[crate::model::SetlistEntryView]| -> Vec<String> {
        entries.iter().map(|e| e.item_id.clone()).collect()
    };
    assert_eq!(
        b.blocks[0].piece.as_ref().map(|e| e.item_id.as_str()),
        Some("piece-P")
    );
    assert_eq!(items(&b.blocks[0].related), ["ex-A", "ex-B"]);
    assert_eq!(
        b.blocks[1].piece, None,
        "a standalone exercise is not a piece"
    );
    assert!(b.blocks[1].related.is_empty());
    assert_eq!(
        b.blocks[3].piece, None,
        "a standalone piece anchors no block"
    );
}

#[test]
fn only_a_grouped_piece_cannot_be_removed_on_its_own() {
    let m = four_unit_model();
    let b = Intrada.view(&m).building_setlist.unwrap();
    let removable: Vec<(&str, bool)> = b
        .entries
        .iter()
        .map(|e| (e.item_id.as_str(), e.removable))
        .collect();
    assert_eq!(
        removable,
        [
            ("ex-A", true),
            ("ex-B", true),
            ("piece-P", false),
            ("ex-D", true),
            ("ex-C", true),
            ("piece-R", false),
            ("piece-Q", true),
        ]
    );
}

#[test]
fn moves_outside_building_are_refused() {
    let mut m = linked_model();
    update(
        &mut m,
        Event::Session(SessionEvent::MoveUnit {
            entry_id: "e".to_string(),
            new_position: 0,
        }),
    );
    assert_eq!(m.last_error.as_deref(), Some("Not in building state"));
    m.last_error = None;
    update(
        &mut m,
        Event::Session(SessionEvent::MoveRelated {
            entry_id: "e".to_string(),
            new_position: 0,
        }),
    );
    assert_eq!(m.last_error.as_deref(), Some("Not in building state"));
    m.last_error = None;
    update(
        &mut m,
        Event::Session(SessionEvent::MoveRow {
            moved: BuilderRowRef::Entry {
                entry_id: "e".to_string(),
            },
            before: None,
            after: None,
        }),
    );
    assert_eq!(m.last_error.as_deref(), Some("Not in building state"));
}

#[test]
fn drag_moves_round_trip_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::MoveUnit {
        entry_id: "e1".to_string(),
        new_position: 3,
    }));
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::MoveRelated {
        entry_id: "e2".to_string(),
        new_position: 1,
    }));
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::MoveRow {
        moved: BuilderRowRef::Header {
            group_id: "g1".to_string(),
        },
        before: Some(BuilderRowRef::AddRelated {
            group_id: "g2".to_string(),
        }),
        after: Some(BuilderRowRef::Entry {
            entry_id: "e1".to_string(),
        }),
    }));
}

#[test]
fn removing_the_piece_dissolves_the_block_to_standalone() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P"); // ex-A, ex-B, piece-P (group)
    let piece = building_entries(&m)
        .iter()
        .find(|e| e.plan.item_id == "piece-P")
        .unwrap()
        .id
        .clone();
    update(
        &mut m,
        Event::Session(SessionEvent::RemoveFromSetlist { entry_id: piece }),
    );
    assert!(m.last_error.is_none());
    assert_eq!(ids(&m), ["ex-A", "ex-B"]);
    assert!(
        building_entries(&m)
            .iter()
            .all(|x| x.plan.group_id.is_none()),
        "related become standalone when their piece is removed"
    );
    let b = Intrada.view(&m).building_setlist.unwrap();
    assert_eq!(
        b.blocks.len(),
        2,
        "two standalone units, not one pieceless block"
    );
}

#[test]
fn removing_a_related_keeps_the_block() {
    let mut m = linked_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "piece-P"); // ex-A, ex-B, piece-P
    let ex_a = building_entries(&m)[0].id.clone();
    update(
        &mut m,
        Event::Session(SessionEvent::RemoveFromSetlist { entry_id: ex_a }),
    );
    assert!(m.last_error.is_none());
    assert_eq!(ids(&m), ["ex-B", "piece-P"]);
    let e = building_entries(&m);
    let block = group_of(&m, "piece-P").expect("the piece still anchors a block");
    assert_eq!(
        e[0].plan.group_id.as_deref(),
        Some(block.as_str()),
        "the piece + remaining related stay one block"
    );
}

// --- Building Phase Tests ---

#[test]
fn test_start_building() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));

    assert!(model.last_error.is_none());
    assert!(matches!(model.session_status, SessionStatus::Building(_)));
}

#[test]
fn test_start_building_when_already_building() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(&mut model, Event::Session(SessionEvent::StartBuilding));

    assert_eq!(
        model.last_error.as_deref(),
        Some("A practice is already in progress")
    );
}

#[test]
fn test_add_to_setlist() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-1".to_string(),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Building(ref b) = model.session_status {
        assert_eq!(b.entries.len(), 1);
        assert_eq!(b.entries[0].item_title, "Moonlight Sonata");
        assert_eq!(b.entries[0].plan.item_type, ItemKind::Piece);
        assert_eq!(b.entries[0].position, 0);
    } else {
        panic!("Expected Building state");
    }
}

#[test]
fn test_add_to_setlist_item_not_found() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "nonexistent".to_string(),
        }),
    );

    assert_eq!(
        model.last_error.as_deref(),
        Some("Item not found: nonexistent")
    );
}

#[test]
fn test_remove_from_setlist() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-1".to_string(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-2".to_string(),
        }),
    );

    let entry_id = if let SessionStatus::Building(ref b) = model.session_status {
        b.entries[0].id.clone()
    } else {
        panic!("Expected Building state");
    };

    update(
        &mut model,
        Event::Session(SessionEvent::RemoveFromSetlist { entry_id }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Building(ref b) = model.session_status {
        assert_eq!(b.entries.len(), 1);
        assert_eq!(b.entries[0].item_title, "Clair de Lune");
        assert_eq!(b.entries[0].position, 0); // Re-indexed
    } else {
        panic!("Expected Building state");
    }
}

#[test]
fn test_start_session_empty_setlist() {
    let mut model = model_with_library();
    let now = Utc::now();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );

    assert_eq!(
        model.last_error.as_deref(),
        Some("Setlist must have at least one entry")
    );
    assert!(matches!(model.session_status, SessionStatus::Building(_)));
}

#[test]
fn test_start_session_with_items() {
    let mut model = model_with_library();
    let now = Utc::now();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-1".to_string(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Active(ref active) = model.session_status {
        assert_eq!(active.current_index, 0);
        assert_eq!(active.entries.len(), 1);
        assert_eq!(active.session_started_at, now);
    } else {
        panic!("Expected Active state");
    }
}

// --- The first play (#2246) ---

/// No current step and no default order (#2246): the first play is the
/// whole item, plain, with no key, whatever the plan and the item's set say.
#[test]
fn test_start_session_opens_the_first_play_plain_whatever_the_plan() {
    let (mut model, entry_id) = model_with_exercise_building();
    update(
        &mut model,
        Event::Session(SessionEvent::SetEntryVariations {
            entry_id: entry_id.clone(),
            variation_ids: vec!["v-f".to_string()],
        }),
    );
    let now = Utc::now();

    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );

    let entry = session_entries(&model)
        .iter()
        .find(|e| e.id == entry_id)
        .expect("the entry is in the session");
    let play = play_of(entry);
    assert!(play.is_plain_run_through());
    assert_eq!(play.key, None);
    assert_eq!(entry.plan.variation_ids, vec!["v-f".to_string()]);
}

#[test]
fn test_next_item_opens_the_new_entry_plain() {
    let mut model = model_with_library();
    give_exercise_a_ladder(&mut model);
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    for item_id in ["piece-1", "exercise-1"] {
        update(
            &mut model,
            Event::Session(SessionEvent::AddToSetlist {
                item_id: item_id.to_string(),
            }),
        );
    }
    let now = Utc::now();
    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: now + chrono::Duration::seconds(30),
            next_item_started_at: now + chrono::Duration::seconds(30),
            reading: TempoReading::silent(),
        }),
    );

    let entries = session_entries(&model);
    assert!(play_of(&entries[1]).is_plain_run_through());
}

#[test]
fn test_switching_to_the_way_already_open_writes_nothing() {
    let (mut model, entry_id) = model_with_exercise_building();
    let now = Utc::now();
    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );

    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id: entry_id.clone(),
            key: None,
            variation_ids: vec![],
            now: now + chrono::Duration::seconds(10),
            reading: TempoReading::silent(),
        }),
    );

    let entry = session_entries(&model)
        .iter()
        .find(|e| e.id == entry_id)
        .expect("the entry is in the session");
    assert_eq!(entry.plays.len(), 1, "plain was already open");
}

#[test]
fn test_cancel_building() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(&mut model, Event::Session(SessionEvent::CancelBuilding));

    assert!(model.last_error.is_none());
    assert!(matches!(model.session_status, SessionStatus::Idle));
}

#[test]
fn test_cancel_building_when_idle_is_noop_success() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::CancelBuilding));

    assert!(model.last_error.is_none());
    assert!(matches!(model.session_status, SessionStatus::Idle));
}

#[test]
fn test_cancel_building_is_idempotent_when_called_twice() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(&mut model, Event::Session(SessionEvent::CancelBuilding));
    update(&mut model, Event::Session(SessionEvent::CancelBuilding));

    assert!(model.last_error.is_none());
    assert!(matches!(model.session_status, SessionStatus::Idle));
}

#[test]
fn test_cancel_building_from_active_is_a_wrong_state_error() {
    // Cancelling the builder must not silently nuke an Active session (#944).
    let (mut model, _) = model_with_active_session(2);

    update(&mut model, Event::Session(SessionEvent::CancelBuilding));

    assert_eq!(model.last_error.as_deref(), Some("Not in building state"));
    assert!(matches!(model.session_status, SessionStatus::Active(_)));
}

// --- Active Phase Tests ---

fn model_with_active_session(item_count: usize) -> (Model, DateTime<Utc>) {
    let mut model = model_with_library();
    let now = Utc::now();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));

    let items = ["piece-1", "piece-2", "exercise-1"];
    for item_id in items.iter().take(item_count.min(3)) {
        update(
            &mut model,
            Event::Session(SessionEvent::AddToSetlist {
                item_id: (*item_id).to_string(),
            }),
        );
    }

    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );
    (model, now)
}

#[test]
fn test_next_item() {
    let (mut model, start) = model_with_active_session(3);
    let now = start + chrono::Duration::seconds(30);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now,
            next_item_started_at: now,
            reading: TempoReading::silent(),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Active(ref active) = model.session_status {
        assert_eq!(active.current_index, 1);
        assert_eq!(active.entries[0].duration_secs, 30);
        assert_eq!(active.entries[0].status, EntryStatus::Completed);
    } else {
        panic!("Expected Active state");
    }
}

/// A reflection sheet's dwell must not read as practice on the item that
/// follows (#1758).
#[test]
fn next_item_started_at_not_now_opens_the_next_item_clock() {
    let (mut model, start) = model_with_active_session(3);
    let closed_at = start + chrono::Duration::seconds(30);
    let opened_at = closed_at + chrono::Duration::seconds(45);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: closed_at,
            next_item_started_at: opened_at,
            reading: TempoReading::silent(),
        }),
    );

    {
        let SessionStatus::Active(ref active) = model.session_status else {
            panic!("Expected Active state");
        };
        assert_eq!(
            active.entries[0].duration_secs, 30,
            "the finished item's duration uses the closing instant, not the dwell"
        );
    }

    // Ten real seconds on item two, no reflection sheet in between this
    // time: if item two's clock had started at `closed_at` (the bug),
    // this would read 55, the 45 second dwell included.
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: opened_at + chrono::Duration::seconds(10),
            next_item_started_at: opened_at + chrono::Duration::seconds(10),
            reading: TempoReading::silent(),
        }),
    );
    let SessionStatus::Active(ref active) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(
        active.entries[1].duration_secs, 10,
        "item two's own duration excludes the dwell on item one's sheet"
    );
    assert_eq!(
        active.entries[1].plays[0].seconds, 10,
        "item two's first play is stamped from the advance, not from item one's close"
    );
}

#[test]
fn test_next_item_on_last_transitions_to_summary() {
    let (mut model, start) = model_with_active_session(1);
    let now = start + chrono::Duration::seconds(60);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now,
            next_item_started_at: now,
            reading: TempoReading::silent(),
        }),
    );

    assert!(model.last_error.is_none());
    assert!(matches!(model.session_status, SessionStatus::Summary(_)));
}

#[test]
fn test_next_item_on_the_last_item_records_both_durations() {
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(30);
    let t2 = t1 + chrono::Duration::seconds(45);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t2,
            next_item_started_at: t2,
            reading: TempoReading::silent(),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Summary(ref summary) = model.session_status {
        assert_eq!(summary.entries[0].duration_secs, 30);
        assert_eq!(summary.entries[1].duration_secs, 45);
        assert_eq!(summary.completion_status, CompletionStatus::Completed);
    } else {
        panic!("Expected Summary state");
    }
}

#[test]
fn test_end_session_early() {
    let (mut model, start) = model_with_active_session(3);
    let t1 = start + chrono::Duration::seconds(30);
    let t2 = t1 + chrono::Duration::seconds(20);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::EndSessionEarly {
            now: t2,
            reading: TempoReading::silent(),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Summary(ref summary) = model.session_status {
        assert_eq!(summary.entries[0].duration_secs, 30);
        assert_eq!(summary.entries[0].status, EntryStatus::Completed);
        assert_eq!(summary.entries[1].duration_secs, 20);
        assert_eq!(summary.entries[1].status, EntryStatus::Completed);
        assert_eq!(summary.entries[2].duration_secs, 0);
        assert_eq!(summary.entries[2].status, EntryStatus::NotAttempted);
        assert_eq!(summary.completion_status, CompletionStatus::EndedEarly);
    } else {
        panic!("Expected Summary state");
    }
}

#[test]
fn test_skip_item() {
    let (mut model, start) = model_with_active_session(3);
    let now = start + chrono::Duration::seconds(2);

    update(&mut model, Event::Session(SessionEvent::SkipItem { now }));

    assert!(model.last_error.is_none());
    if let SessionStatus::Active(ref active) = model.session_status {
        assert_eq!(active.current_index, 1);
        assert_eq!(active.entries[0].duration_secs, 0);
        assert_eq!(active.entries[0].status, EntryStatus::Skipped);
    } else {
        panic!("Expected Active state");
    }
}

#[test]
fn test_skip_last_item_transitions_to_summary() {
    let (mut model, start) = model_with_active_session(1);
    let now = start + chrono::Duration::seconds(2);

    update(&mut model, Event::Session(SessionEvent::SkipItem { now }));

    assert!(model.last_error.is_none());
    if let SessionStatus::Summary(ref summary) = model.session_status {
        assert_eq!(summary.entries[0].status, EntryStatus::Skipped);
        assert_eq!(summary.entries[0].duration_secs, 0);
    } else {
        panic!("Expected Summary state");
    }
}

// --- Go back (#3066) ---

fn go_back(model: &mut Model, now: DateTime<Utc>) {
    update(
        model,
        Event::Session(SessionEvent::GoBack {
            now,
            reading: TempoReading::silent(),
        }),
    );
}

fn next_at(model: &mut Model, now: DateTime<Utc>) {
    update(
        model,
        Event::Session(SessionEvent::NextItem {
            now,
            next_item_started_at: now,
            reading: TempoReading::silent(),
        }),
    );
}

fn shown_item_start(model: &Model) -> String {
    Intrada
        .view(model)
        .active_session
        .expect("active view")
        .current_item_started_at
}

/// Thirty seconds on the first item, then five minutes on the second.
fn five_minutes_into_the_second() -> (Model, DateTime<Utc>) {
    let (mut model, start) = model_with_active_session(3);
    next_at(&mut model, start + chrono::Duration::seconds(30));
    (model, start + chrono::Duration::seconds(330))
}

#[test]
fn go_back_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::GoBack {
        now: Utc::now(),
        reading: TempoReading::silent(),
    }));
}

#[test]
fn going_back_an_item_leaves_its_time_with_the_item_left() {
    let (mut model, back) = five_minutes_into_the_second();

    go_back(&mut model, back);

    assert!(model.last_error.is_none());
    let SessionStatus::Active(ref active) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(active.current_index, 0);
    assert_eq!(active.entries[1].duration_secs, 300);
    assert_eq!(active.entries[1].plays[0].seconds, 300);
    assert_eq!(
        active.entries[0]
            .plays
            .iter()
            .map(|p| p.seconds)
            .collect::<Vec<_>>(),
        vec![30, 0],
        "the earlier play is kept and a new one carries on from it"
    );
    assert_eq!(
        shown_item_start(&model),
        (back - chrono::Duration::seconds(30)).to_rfc3339()
    );
}

#[test]
fn moving_forward_again_carries_on_the_item_left() {
    let (mut model, back) = five_minutes_into_the_second();
    go_back(&mut model, back);
    let forward = back + chrono::Duration::seconds(60);

    next_at(&mut model, forward);

    let SessionStatus::Active(ref active) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(active.current_index, 1);
    assert_eq!(active.entries[0].duration_secs, 90);
    assert_eq!(
        shown_item_start(&model),
        (forward - chrono::Duration::seconds(300)).to_rfc3339(),
        "the item's clock shows the five minutes it already holds"
    );

    next_at(&mut model, forward + chrono::Duration::seconds(20));
    assert_eq!(session_entries(&model)[1].duration_secs, 320);
}

#[test]
fn ending_early_after_going_back_keeps_the_later_item_s_time() {
    let (mut model, back) = five_minutes_into_the_second();
    go_back(&mut model, back);

    update(
        &mut model,
        Event::Session(SessionEvent::EndSessionEarly {
            now: back + chrono::Duration::seconds(10),
            reading: TempoReading::silent(),
        }),
    );

    let SessionStatus::Summary(ref summary) = model.session_status else {
        panic!("Expected Summary state");
    };
    assert_eq!(summary.entries[0].duration_secs, 40);
    assert_eq!(summary.entries[1].duration_secs, 300);
    assert_eq!(summary.entries[1].status, EntryStatus::Completed);
    assert_eq!(summary.entries[2].status, EntryStatus::NotAttempted);
}

#[test]
fn going_back_from_the_first_item_is_refused() {
    let (mut model, start) = model_with_active_session(3);
    let before = model.session_status.clone();
    assert!(
        !Intrada
            .view(&model)
            .active_session
            .expect("active view")
            .can_go_back
    );

    go_back(&mut model, start + chrono::Duration::seconds(30));

    assert!(model.last_error.is_some());
    let (SessionStatus::Active(after), SessionStatus::Active(before)) =
        (&model.session_status, &before)
    else {
        panic!("Expected Active state");
    };
    assert_eq!(after, before);
}

#[test]
fn going_back_is_refused_while_the_sheet_is_open() {
    let (mut model, back) = five_minutes_into_the_second();
    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: back,
            reading: TempoReading::silent(),
        }),
    );
    assert!(
        !Intrada
            .view(&model)
            .active_session
            .expect("active view")
            .can_go_back
    );

    go_back(&mut model, back + chrono::Duration::seconds(5));

    assert_eq!(
        model.last_error.as_deref(),
        Some("Finish scoring this item before you go back.")
    );
    assert_eq!(active_index(&model), 1);
}

fn fill_to_the_cap(model: &mut Model, index: usize, at: DateTime<Utc>) {
    let SessionStatus::Active(ref mut active) = model.session_status else {
        panic!("Expected Active state");
    };
    let entry = &mut active.entries[index];
    while entry.plays.len() < crate::validation::MAX_PLAYS_PER_ENTRY {
        let mut play = Play::opened(PlayWay::default(), at);
        play.seconds = 10;
        entry.plays.insert(0, play);
    }
}

#[test]
fn going_back_to_a_full_item_is_refused_and_not_offered() {
    let (mut model, back) = five_minutes_into_the_second();
    fill_to_the_cap(&mut model, 0, back);
    assert!(
        !Intrada
            .view(&model)
            .active_session
            .expect("active view")
            .can_go_back
    );

    go_back(&mut model, back);

    assert!(model
        .last_error
        .as_deref()
        .is_some_and(|e| e.contains("at most")));
    assert_eq!(active_index(&model), 1);
}

#[test]
fn a_full_item_moved_forward_to_reopens_its_last_play() {
    let (mut model, back) = five_minutes_into_the_second();
    go_back(&mut model, back);
    fill_to_the_cap(&mut model, 1, back);
    let forward = back + chrono::Duration::seconds(60);

    next_at(&mut model, forward);

    let entry = &session_entries(&model)[1];
    assert_eq!(entry.plays.len(), crate::validation::MAX_PLAYS_PER_ENTRY);
    let held: u64 = entry.plays.iter().map(|p| p.seconds).sum();
    assert_eq!(
        shown_item_start(&model),
        (forward - chrono::Duration::seconds(held as i64)).to_rfc3339()
    );
}

#[test]
fn ending_early_keeps_a_skip_gone_back_past() {
    let (mut model, start) = model_with_active_session(3);
    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem { now: start }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem { now: start }),
    );
    go_back(&mut model, start);
    go_back(&mut model, start);
    assert_eq!(active_index(&model), 0);

    update(
        &mut model,
        Event::Session(SessionEvent::EndSessionEarly {
            now: start + chrono::Duration::seconds(30),
            reading: TempoReading::silent(),
        }),
    );

    let entries = session_entries(&model);
    assert_eq!(entries[1].status, EntryStatus::Skipped);
    assert!(entries[1].plays.is_empty());
    assert_eq!(entries[2].status, EntryStatus::NotAttempted);
}

fn active_index(model: &Model) -> usize {
    let SessionStatus::Active(ref active) = model.session_status else {
        panic!("Expected Active state");
    };
    active.current_index
}

#[test]
fn going_back_a_skipped_item_opens_its_first_play() {
    let (mut model, start) = model_with_active_session(3);
    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem { now: start }),
    );
    let back = start + chrono::Duration::seconds(60);

    go_back(&mut model, back);

    let entry = &session_entries(&model)[0];
    assert_eq!(active_index(&model), 0);
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(entry.plays[0].started_at, back);
    assert_eq!(shown_item_start(&model), back.to_rfc3339());
}

#[test]
fn going_back_while_paused_stays_paused() {
    let (mut model, back) = five_minutes_into_the_second();
    update(
        &mut model,
        Event::Session(SessionEvent::Pause {
            at: back - chrono::Duration::seconds(60),
        }),
    );

    go_back(&mut model, back);

    assert_eq!(session_entries(&model)[1].plays[0].seconds, 240);
    let away = play_of(&session_entries(&model)[0]).away.last().cloned();
    assert_eq!(
        away,
        Some(Away {
            left_at: back,
            back_at: None,
            left_out: true,
        })
    );
    assert!(Intrada
        .view(&model)
        .active_session
        .expect("active view")
        .paused_at
        .is_some());
}

// --- Summary Phase Tests ---

fn model_with_summary() -> Model {
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(30);
    let t2 = t1 + chrono::Duration::seconds(45);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t2,
            next_item_started_at: t2,
            reading: TempoReading::silent(),
        }),
    );
    model
}

#[test]
fn test_update_entry_notes() {
    let mut model = model_with_summary();

    let entry_id = if let SessionStatus::Summary(ref s) = model.session_status {
        s.entries[0].id.clone()
    } else {
        panic!("Expected Summary state");
    };

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryNotes {
            entry_id,
            notes: Some("Needs more practice".to_string()),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Summary(ref s) = model.session_status {
        assert_eq!(s.entries[0].notes, Some("Needs more practice".to_string()));
    } else {
        panic!("Expected Summary state");
    }
}

#[test]
fn test_update_entry_notes_too_long() {
    let mut model = model_with_summary();

    let entry_id = if let SessionStatus::Summary(ref s) = model.session_status {
        s.entries[0].id.clone()
    } else {
        panic!("Expected Summary state");
    };

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryNotes {
            entry_id,
            notes: Some("x".repeat(5001)),
        }),
    );

    assert_eq!(
        model.last_error.as_deref(),
        Some("Notes must not exceed 5000 characters")
    );
}

#[test]
fn test_update_session_notes() {
    let mut model = model_with_summary();

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateSessionNotes {
            notes: Some("Great practice today".to_string()),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Summary(ref s) = model.session_status {
        assert_eq!(s.session_notes, Some("Great practice today".to_string()));
    } else {
        panic!("Expected Summary state");
    }
}

#[test]
fn entry_and_session_notes_are_trimmed_by_one_rule() {
    for (typed, stored) in [
        ("  Needs more practice\n", Some("Needs more practice")),
        ("Steady at 84", Some("Steady at 84")),
        ("   \n", None),
        ("", None),
    ] {
        let mut model = model_with_summary();
        let SessionStatus::Summary(ref s) = model.session_status else {
            panic!("Expected Summary state");
        };
        let entry_id = s.entries[0].id.clone();

        update(
            &mut model,
            Event::Session(SessionEvent::UpdateEntryNotes {
                entry_id,
                notes: Some(typed.to_string()),
            }),
        );
        update(
            &mut model,
            Event::Session(SessionEvent::UpdateSessionNotes {
                notes: Some(typed.to_string()),
            }),
        );

        let SessionStatus::Summary(ref s) = model.session_status else {
            panic!("Expected Summary state");
        };
        assert_eq!(
            s.entries[0].notes.as_deref(),
            stored,
            "entry, typed {typed:?}"
        );
        assert_eq!(
            s.session_notes.as_deref(),
            stored,
            "session, typed {typed:?}"
        );
    }
}

#[test]
fn test_update_session_notes_rejected_outside_summary() {
    let (mut model, _start) = model_with_active_session(2);

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateSessionNotes {
            notes: Some("mid-session thought".to_string()),
        }),
    );

    assert_eq!(model.last_error, Some("Not in summary state".to_string()));
    let SessionStatus::Active(_) = model.session_status else {
        panic!("Active session must be untouched");
    };
}

fn saves_session(cmd: &mut Command<Effect, Event>) -> bool {
    cmd.effects().any(|e| {
        matches!(e, Effect::Persistence(req)
        if matches!(&req.operation, crate::persistence::PersistenceOperation::SaveSession(_)))
    })
}

fn clears_recovery_copy(cmd: &mut Command<Effect, Event>) -> bool {
    cmd.effects().any(|e| {
        matches!(e, Effect::App(req)
        if matches!(req.operation, AppEffect::ClearSessionInProgress))
    })
}

fn reloads_sessions(cmd: &mut Command<Effect, Event>) -> bool {
    cmd.effects().any(|e| {
        matches!(e, Effect::Persistence(req)
        if req.operation == crate::persistence::PersistenceOperation::LoadSessions)
    })
}

#[test]
fn save_session_parks_the_practice_until_the_store_answers() {
    let mut model = model_with_summary();
    let summary_id = match model.session_status {
        SessionStatus::Summary(ref s) => s.id.clone(),
        _ => panic!("fixture is in Summary"),
    };
    let mut cmd = Intrada.update(
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
        &mut model,
    );

    assert!(saves_session(&mut cmd), "the write is sent");
    assert!(
        !clears_recovery_copy(&mut cmd),
        "the recovery copy outlives the write until the store confirms it (#974)"
    );
    assert!(matches!(model.session_status, SessionStatus::Summary(_)));
    assert!(
        model.sessions.is_empty(),
        "nothing is pushed before the ack"
    );
    assert_eq!(
        model.saving_session.as_ref().map(|s| s.id.as_str()),
        Some(summary_id.as_str())
    );
    assert!(model.last_error.is_none());
}

#[test]
fn acknowledged_save_pushes_the_session_clears_the_copy_and_closes_the_summary() {
    let mut model = model_with_summary();
    model.error_muted = true;
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
    );
    let mut cmd = Intrada.update(
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Ack),
        &mut model,
    );

    assert!(matches!(model.session_status, SessionStatus::Idle));
    assert_eq!(model.sessions.len(), 1);
    assert_eq!(model.sessions[0].total_duration_secs, 75); // 30 + 45
    assert_eq!(
        model.sessions[0].completion_status,
        CompletionStatus::Completed
    );
    assert!(model.saving_session.is_none());
    assert!(
        !model.practice_summaries.is_empty(),
        "practice data is visible without a re-fetch (#247)"
    );
    assert!(clears_recovery_copy(&mut cmd));
    assert!(
        !model.error_muted,
        "an acknowledged write lifts the mute (#1936)"
    );
    assert!(model.last_error.is_none());
}

#[test]
fn failed_save_keeps_the_summary_and_the_copy_and_shows_the_banner() {
    let mut model = model_with_summary();
    model.error_muted = true;
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
    );
    let mut cmd = Intrada.update(
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Failed),
        &mut model,
    );

    assert!(
        matches!(model.session_status, SessionStatus::Summary(_)),
        "the summary stays so Save can be tapped again"
    );
    assert!(model.sessions.is_empty());
    assert!(model.saving_session.is_none());
    assert_eq!(
        model.last_error.as_deref(),
        Some(SAVE_FAILED),
        "the musician's own tap is never muted"
    );
    assert!(
        !reloads_sessions(&mut cmd),
        "nothing was pushed, so there is nothing to roll back"
    );
    assert!(!clears_recovery_copy(&mut cmd));
}

#[test]
fn save_can_be_tapped_again_after_a_failure() {
    let mut model = model_with_summary();
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
    );
    update(
        &mut model,
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Failed),
    );
    let mut cmd = Intrada.update(
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
        &mut model,
    );
    assert!(saves_session(&mut cmd));
    assert!(model.last_error.is_none());
}

#[test]
fn a_second_save_while_one_is_in_flight_sends_nothing() {
    let mut model = model_with_summary();
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
    );
    let mut cmd = Intrada.update(
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
        &mut model,
    );
    assert!(!saves_session(&mut cmd), "one write in flight at a time");
    assert!(model.saving_session.is_some());
    assert!(model.last_error.is_none());
}

#[test]
fn ack_after_discard_still_records_the_session() {
    let mut model = model_with_summary();
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
    );
    update(&mut model, Event::Session(SessionEvent::DiscardSession));
    let mut cmd = Intrada.update(
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Ack),
        &mut model,
    );
    assert_eq!(
        model.sessions.len(),
        1,
        "the row is on disk, so the model says what the disk says"
    );
    assert!(matches!(model.session_status, SessionStatus::Idle));
    assert!(
        !clears_recovery_copy(&mut cmd),
        "discard already cleared it; a later practice's copy must survive"
    );
}

#[test]
fn failed_save_after_discard_says_nothing() {
    let mut model = model_with_summary();
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
    );
    update(&mut model, Event::Session(SessionEvent::DiscardSession));
    update(
        &mut model,
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Failed),
    );
    assert!(model.last_error.is_none(), "the musician chose to drop it");
    assert!(model.saving_session.is_none());
    assert!(model.sessions.is_empty());
}

#[test]
fn test_save_session_updates_practice_summaries_in_view() {
    // Regression test for #247: practice data must be visible in the
    // ViewModel immediately after the save is acknowledged, without a re-fetch.
    let mut model = model_with_summary();

    // Score the first entry before saving
    let SessionStatus::Summary(ref mut summary) = model.session_status else {
        panic!("Expected Summary state");
    };
    summary.entries[0]
        .open_play_mut()
        .expect("the practised entry has a play")
        .score = Some(4);

    let now = Utc::now();
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now }),
    );
    update(
        &mut model,
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Ack),
    );

    // Build the view: this is what the shell sees
    let vm = crate::view::rendered(&model);

    // Find the item that was practised (piece-1)
    let practised_item = vm.items.iter().find(|i| i.id == "piece-1");
    assert!(
        practised_item.is_some(),
        "piece-1 should be in the ViewModel"
    );

    let practice = practised_item.unwrap().practice.as_ref();
    assert!(
        practice.is_some(),
        "piece-1 should have practice data after SaveSession"
    );

    let practice = practice.unwrap();
    assert_eq!(practice.session_count, 1);
    assert_eq!(practice.latest_score, Some(4));
}

#[test]
fn test_discard_session() {
    let mut model = model_with_summary();

    update(&mut model, Event::Session(SessionEvent::DiscardSession));

    assert!(model.last_error.is_none());
    assert!(matches!(model.session_status, SessionStatus::Idle));
    assert!(model.sessions.is_empty());
}

// --- Recovery Tests ---

#[test]
fn test_recover_session() {
    let mut model = model_with_library();
    let now = Utc::now();

    let active = ActiveSession {
        id: "recovered-session".to_string(),
        entries: vec![create_entry(
            "piece-1",
            "Moonlight Sonata",
            ItemKind::Piece,
            0,
        )],
        current_index: 0,
        current_item_started_at: now,
        session_started_at: now,
        reflection: None,
        length_mins: None,
        finish_on_time: true,
    };

    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: active,
            now,
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Active(ref a) = model.session_status {
        assert_eq!(a.id, "recovered-session");
    } else {
        panic!("Expected Active state");
    }
}

/// The reason the length rides on the blob: a resumed timed session keeps
/// counting down from its own start, and time away counts against it (#2789).
#[test]
fn a_recovered_timed_session_keeps_its_end() {
    let mut model = model_with_library();
    let now = Utc::now();
    let started = now - chrono::Duration::minutes(10);
    let active = ActiveSession {
        id: "timed".to_string(),
        entries: vec![create_entry(
            "piece-1",
            "Moonlight Sonata",
            ItemKind::Piece,
            0,
        )],
        current_index: 0,
        current_item_started_at: started,
        session_started_at: started,
        reflection: None,
        length_mins: Some(30),
        finish_on_time: true,
    };
    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: active,
            now,
        }),
    );
    let view = Intrada.view(&model).active_session.expect("active view");
    assert_eq!(
        view.ends_at,
        Some((started + chrono::Duration::minutes(30)).to_rfc3339())
    );
}

#[test]
fn test_recover_session_reanchors_current_item_timer() {
    let mut model = model_with_library();
    let started_yesterday = Utc::now() - chrono::Duration::hours(20);
    let now = Utc::now();

    let active = ActiveSession {
        id: "stale-session".to_string(),
        entries: vec![create_entry(
            "piece-1",
            "Moonlight Sonata",
            ItemKind::Piece,
            0,
        )],
        current_index: 0,
        current_item_started_at: started_yesterday,
        session_started_at: started_yesterday,
        reflection: None,
        length_mins: None,
        finish_on_time: true,
    };

    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: active,
            now,
        }),
    );

    let SessionStatus::Active(ref a) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(
        a.current_item_started_at, now,
        "resume must re-anchor the running item's timer, not show 20h elapsed"
    );
    assert_eq!(
        a.session_started_at, started_yesterday,
        "the session's historical start stays untouched"
    );
}

#[test]
fn a_corrupt_play_time_in_the_saved_copy_resumes_from_now() {
    let mut model = model_with_library();
    let now = Utc::now();
    let mut entry = create_entry("piece-1", "Moonlight Sonata", ItemKind::Piece, 0);
    let mut earlier = Play::opened(PlayWay::default(), now);
    earlier.seconds = u64::MAX;
    entry.plays.push(earlier);
    let mut open = Play::opened(PlayWay::default(), now);
    open.seconds = u64::MAX / 2;
    entry.plays.push(open);

    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: ActiveSession {
                id: "corrupt".to_string(),
                entries: vec![entry],
                current_index: 0,
                current_item_started_at: now,
                session_started_at: now,
                reflection: None,
                length_mins: None,
                finish_on_time: true,
            },
            now,
        }),
    );

    let SessionStatus::Active(ref a) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(a.current_item_started_at, now);
    assert_eq!(a.entries[0].plays[1].started_at, now);
}

#[test]
fn test_recover_session_reanchors_open_play_so_close_excludes_dead_time() {
    let mut model = model_with_library();
    let started_yesterday = Utc::now() - chrono::Duration::hours(20);
    let now = Utc::now();
    let closed_seconds = 90;

    let mut entry = create_entry("piece-1", "Moonlight Sonata", ItemKind::Piece, 0);
    let mut earlier = Play::opened(PlayWay::default(), started_yesterday);
    earlier.seconds = closed_seconds;
    entry.plays.push(earlier);
    entry
        .plays
        .push(Play::opened(PlayWay::default(), started_yesterday));

    let active = ActiveSession {
        id: "stale-session".to_string(),
        entries: vec![entry],
        current_index: 0,
        current_item_started_at: started_yesterday,
        session_started_at: started_yesterday,
        reflection: None,
        length_mins: None,
        finish_on_time: true,
    };

    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: active,
            now,
        }),
    );

    let closed_at = now + chrono::Duration::seconds(3);
    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: closed_at,
            reading: TempoReading::silent(),
        }),
    );

    let SessionStatus::Active(ref a) = model.session_status else {
        panic!("Expected Active state");
    };
    let plays = &a.entries[0].plays;
    assert_eq!(
        plays[1].seconds, 3,
        "the open play counts from the resume, not from before the kill (#1795)"
    );
    assert!(
        plays[1].is_incidental(),
        "three seconds after resume is a stray play, not one to offer a mark for"
    );
    assert_eq!(
        plays[0].seconds, closed_seconds,
        "a play closed before the kill keeps its recorded time"
    );
    assert_eq!(
        a.current_item_started_at,
        now - chrono::Duration::seconds(closed_seconds as i64),
        "the item's clock keeps the time its plays recorded (#2061)"
    );
    assert_eq!(
        plays[0].started_at, started_yesterday,
        "a closed play keeps its historical start"
    );
}

#[test]
fn test_recover_session_reanchors_only_the_current_entry_play() {
    let mut model = model_with_library();
    let started_yesterday = Utc::now() - chrono::Duration::hours(20);
    let now = Utc::now();

    let mut done = create_entry("piece-1", "Moonlight Sonata", ItemKind::Piece, 0);
    done.status = EntryStatus::Completed;
    let mut done_play = Play::opened(PlayWay::default(), started_yesterday);
    done_play.seconds = 90;
    done.plays.push(done_play);
    let mut current = create_entry("piece-2", "Clair de Lune", ItemKind::Piece, 1);
    current
        .plays
        .push(Play::opened(PlayWay::default(), started_yesterday));

    let active = ActiveSession {
        id: "stale-session".to_string(),
        entries: vec![done, current],
        current_index: 1,
        current_item_started_at: started_yesterday,
        session_started_at: started_yesterday,
        reflection: None,
        length_mins: None,
        finish_on_time: true,
    };

    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: active,
            now,
        }),
    );

    let SessionStatus::Active(ref a) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(
        a.entries[1].plays[0].started_at, now,
        "the current entry's open play counts from the resume"
    );
    assert_eq!(
        a.entries[0].plays[0].started_at, started_yesterday,
        "a completed entry's play keeps its historical start"
    );
    assert_eq!(a.entries[0].plays[0].seconds, 90);
}

#[test]
fn test_recover_session_when_not_idle() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));

    let now = Utc::now();
    let active = ActiveSession {
        id: "recovered".to_string(),
        entries: vec![],
        current_index: 0,
        current_item_started_at: now,
        session_started_at: now,
        reflection: None,
        length_mins: None,
        finish_on_time: true,
    };

    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: active,
            now,
        }),
    );

    assert_eq!(
        model.last_error.as_deref(),
        Some("Cannot recover: a practice is already in progress")
    );
}

#[test]
fn test_recover_session_refuses_empty_setlist_and_clears_blob() {
    let mut model = model_with_library();
    let now = Utc::now();
    let active = ActiveSession {
        id: "empty-snapshot".to_string(),
        entries: vec![],
        current_index: 0,
        current_item_started_at: now,
        session_started_at: now,
        reflection: None,
        length_mins: None,
        finish_on_time: true,
    };

    let app = Intrada;
    let mut cmd = app.update(
        Event::Session(SessionEvent::RecoverSession {
            session: active,
            now,
        }),
        &mut model,
    );

    assert!(
        matches!(model.session_status, SessionStatus::Idle),
        "an empty setlist never becomes Active: current_entry would index it (#1807)"
    );
    assert_eq!(
        model.last_error.as_deref(),
        Some("Couldn't resume · the saved practice was empty, so it's been removed.")
    );
    assert!(
        cmd.effects().any(|e| matches!(e, Effect::App(req)
            if matches!(req.operation, AppEffect::ClearSessionInProgress))),
        "the unusable snapshot is cleared so Resume does not reappear at next launch"
    );
}

// --- Edge Case Tests ---

#[test]
fn test_all_items_skipped() {
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(2);
    let t2 = t1 + chrono::Duration::seconds(2);

    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem { now: t1 }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem { now: t2 }),
    );

    assert!(matches!(model.session_status, SessionStatus::Summary(_)));

    let save_time = Utc::now();
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now: save_time }),
    );
    update(
        &mut model,
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Ack),
    );

    assert_eq!(model.sessions.len(), 1);
    assert_eq!(model.sessions[0].total_duration_secs, 0);
}

#[test]
fn test_single_item_setlist() {
    let (mut model, start) = model_with_active_session(1);
    let now = start + chrono::Duration::seconds(120);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now,
            next_item_started_at: now,
            reading: TempoReading::silent(),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Summary(ref s) = model.session_status {
        assert_eq!(s.entries.len(), 1);
        assert_eq!(s.entries[0].duration_secs, 120);
    } else {
        panic!("Expected Summary state");
    }
}

#[test]
fn test_complete_lifecycle() {
    let mut model = model_with_library();
    let t0 = Utc::now();

    // 1. Start building
    update(&mut model, Event::Session(SessionEvent::StartBuilding));

    // 2. Add 3 items
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-1".to_string(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-2".to_string(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "exercise-1".to_string(),
        }),
    );

    // 3. Start session
    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now: t0 }),
    );

    // 4. Practice first item for 30s, then Next
    let t1 = t0 + chrono::Duration::seconds(30);
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );

    // 5. Skip second item
    let t2 = t1 + chrono::Duration::seconds(2);
    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem { now: t2 }),
    );

    // 6. Finish on third item after 60s
    let t3 = t2 + chrono::Duration::seconds(60);
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t3,
            next_item_started_at: t3,
            reading: TempoReading::silent(),
        }),
    );

    // 7. Add notes
    let entry_id_0 = if let SessionStatus::Summary(ref s) = model.session_status {
        s.entries[0].id.clone()
    } else {
        panic!("Expected Summary");
    };
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryNotes {
            entry_id: entry_id_0,
            notes: Some("Good tempo control".to_string()),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateSessionNotes {
            notes: Some("Focused session".to_string()),
        }),
    );

    // 8. Save
    let t_save = Utc::now();
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now: t_save }),
    );
    update(
        &mut model,
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Ack),
    );

    // Verify final state
    assert!(matches!(model.session_status, SessionStatus::Idle));
    assert_eq!(model.sessions.len(), 1);

    let session = &model.sessions[0];
    assert_eq!(session.entries.len(), 3);
    assert_eq!(session.entries[0].duration_secs, 30);
    assert_eq!(session.entries[0].status, EntryStatus::Completed);
    assert_eq!(
        session.entries[0].notes,
        Some("Good tempo control".to_string())
    );
    assert_eq!(session.entries[1].duration_secs, 0);
    assert_eq!(session.entries[1].status, EntryStatus::Skipped);
    assert_eq!(session.entries[2].duration_secs, 60);
    assert_eq!(session.entries[2].status, EntryStatus::Completed);
    assert_eq!(session.session_notes, Some("Focused session".to_string()));
    assert_eq!(session.total_duration_secs, 90); // 30 + 0 + 60
    assert_eq!(session.completion_status, CompletionStatus::Completed);
}

// --- UpdateEntryScore Tests ---

#[test]
fn test_update_entry_score_on_completed_entry() {
    let mut model = model_with_summary();

    let entry_id = if let SessionStatus::Summary(ref s) = model.session_status {
        s.entries[0].id.clone()
    } else {
        panic!("Expected Summary state");
    };

    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: entry_id.clone(),
            play_id,
            score: Some(4),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Summary(ref s) = model.session_status {
        assert_eq!(play_of(&s.entries[0]).score, Some(4));
    } else {
        panic!("Expected Summary state");
    }
}

#[test]
fn test_update_entry_score_toggle_clears_score() {
    let mut model = model_with_summary();

    let entry_id = if let SessionStatus::Summary(ref s) = model.session_status {
        s.entries[0].id.clone()
    } else {
        panic!("Expected Summary state");
    };

    // Set score to 4
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: entry_id.clone(),
            play_id,
            score: Some(4),
        }),
    );

    // Clear score by setting to None (toggle)
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: entry_id.clone(),
            play_id,
            score: None,
        }),
    );

    if let SessionStatus::Summary(ref s) = model.session_status {
        assert_eq!(play_of(&s.entries[0]).score, None);
    } else {
        panic!("Expected Summary state");
    }
}

#[test]
fn test_update_entry_score_ignored_on_skipped_entry() {
    // Create a session where one item is skipped
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(2);
    let t2 = t1 + chrono::Duration::seconds(30);

    // Skip the first item
    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem { now: t1 }),
    );
    // Finish the second item
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t2,
            next_item_started_at: t2,
            reading: TempoReading::silent(),
        }),
    );

    let (skipped_entry_id, practised_entry_id) =
        if let SessionStatus::Summary(ref s) = model.session_status {
            assert_eq!(s.entries[0].status, EntryStatus::Skipped);
            (s.entries[0].id.clone(), s.entries[1].id.clone())
        } else {
            panic!("Expected Summary state");
        };

    // A skipped entry keeps no play of its own (#1739 decision 3), so the
    // only real id the sheet could send is one from the practised item.
    let play_id = first_play_id(&model, &practised_entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: skipped_entry_id.clone(),
            play_id,
            score: Some(3),
        }),
    );

    assert_eq!(
        model.last_error, None,
        "turned away by its status, before the play id is checked"
    );

    if let SessionStatus::Summary(ref s) = model.session_status {
        assert_eq!(s.entries[0].score_summary(), None, "score not set");
        assert!(s.entries[0].plays.is_empty());
    } else {
        panic!("Expected Summary state");
    }
}

#[test]
fn test_update_entry_score_out_of_range_rejected() {
    let mut model = model_with_summary();

    let entry_id = if let SessionStatus::Summary(ref s) = model.session_status {
        s.entries[0].id.clone()
    } else {
        panic!("Expected Summary state");
    };

    // Score 0: out of range
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: entry_id.clone(),
            play_id,
            score: Some(0),
        }),
    );

    let SessionStatus::Summary(ref s) = model.session_status else {
        panic!("Expected Summary state");
    };
    assert_eq!(play_of(&s.entries[0]).score, None);

    // Score 11: out of range
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: entry_id.clone(),
            play_id,
            score: Some(11),
        }),
    );

    let SessionStatus::Summary(ref s) = model.session_status else {
        panic!("Expected Summary state");
    };
    assert_eq!(play_of(&s.entries[0]).score, None);
}

#[test]
fn test_update_entry_score_rejected_on_pending_entry() {
    // The current item (the one in progress) has status NotAttempted
    // until NextItem / SkipItem flips it. Scoring it would let the user
    // rate work they haven't done. Invariant: only Completed entries
    // can be scored, regardless of session phase.
    let (mut model, _start) = model_with_active_session(2);

    let entry_id = if let SessionStatus::Active(ref a) = model.session_status {
        a.entries[0].id.clone()
    } else {
        panic!("Expected Active state");
    };

    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: entry_id.clone(),
            play_id,
            score: Some(3),
        }),
    );

    // Score not set: entry is still NotAttempted
    if let SessionStatus::Active(ref a) = model.session_status {
        assert_eq!(play_of(&a.entries[0]).score, None);
        assert_eq!(a.entries[0].status, EntryStatus::NotAttempted);
    } else {
        panic!("Expected Active state");
    }
}

#[test]
fn test_update_entry_score_works_mid_session_on_completed_entry() {
    // The mid-session reflection sheet's flow: NextItem flips the
    // just-completed entry to Completed, THEN the sheet dispatches
    // UpdateEntryScore for that entry. Session is still Active (we're
    // moving on to item 2, not finishing). The score should land.
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(45);

    // Advance: entry[0] becomes Completed, current_index moves to 1
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );

    // Capture the just-completed entry id (still in Active phase)
    let entry_id = if let SessionStatus::Active(ref a) = model.session_status {
        assert_eq!(a.entries[0].status, EntryStatus::Completed);
        assert_eq!(a.current_index, 1);
        a.entries[0].id.clone()
    } else {
        panic!("Expected Active state: only one of two items advanced");
    };

    // Score the just-completed entry mid-session
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: entry_id.clone(),
            play_id,
            score: Some(4),
        }),
    );

    // Score persisted, session still Active
    assert!(model.last_error.is_none());
    if let SessionStatus::Active(ref a) = model.session_status {
        assert_eq!(play_of(&a.entries[0]).score, Some(4));
    } else {
        panic!("Expected Active state: session shouldn't have ended");
    }
}

#[test]
fn test_mid_session_entry_score_survives_into_summary() {
    // A per-entry score set mid-session must still be present once the
    // session finishes and projects into the Summary: the reconciliation
    // the reflection hand-off (Phase 6) relies on.
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(45);
    let t2 = t1 + chrono::Duration::seconds(30);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );
    let entry_id = if let SessionStatus::Active(ref a) = model.session_status {
        a.entries[0].id.clone()
    } else {
        panic!("Expected Active state after advancing one of two items");
    };

    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id,
            play_id,
            score: Some(4),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t2,
            next_item_started_at: t2,
            reading: TempoReading::silent(),
        }),
    );

    if let SessionStatus::Summary(ref summary) = model.session_status {
        assert_eq!(play_of(&summary.entries[0]).score, Some(4));
    } else {
        panic!("Expected Summary state after finishing the session");
    }
}

#[test]
fn test_update_entry_tempo_works_mid_session_on_completed_entry() {
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(45);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );

    let entry_id = if let SessionStatus::Active(ref a) = model.session_status {
        a.entries[0].id.clone()
    } else {
        panic!("Expected Active state");
    };

    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id,
            play_id,
            tempo: Some(120),
            user_set: true,
            click: None,
        }),
    );

    assert!(model.last_error.is_none());
    let SessionStatus::Active(ref a) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(play_of(&a.entries[0]).achieved_tempo, Some(120));
}

#[test]
fn test_update_entry_notes_works_mid_session_on_completed_entry() {
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(45);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );

    let entry_id = if let SessionStatus::Active(ref a) = model.session_status {
        a.entries[0].id.clone()
    } else {
        panic!("Expected Active state");
    };

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryNotes {
            entry_id,
            notes: Some("felt solid".to_string()),
        }),
    );

    assert!(model.last_error.is_none());
    let SessionStatus::Active(ref a) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(a.entries[0].notes.as_deref(), Some("felt solid"));
}

#[test]
fn test_update_entry_score_works_on_last_item_after_finishing() {
    // The last-item path through the reflection sheet: NextItem to the
    // final item, NextItem again → transitions to Summary, then the sheet
    // dispatches UpdateEntryScore. `transition_to_summary` clones entries
    // into `summary.entries`, so the entry id must still resolve via
    // `entry_for_update_mut`. Pinning this so a future refactor of the
    // transition can't silently drop scoring on the last item.
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(45);
    let t2 = t1 + chrono::Duration::seconds(60);

    // Advance to the last item, then finish the session
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t2,
            next_item_started_at: t2,
            reading: TempoReading::silent(),
        }),
    );

    // Should be in Summary phase now
    let last_entry_id = if let SessionStatus::Summary(ref s) = model.session_status {
        assert_eq!(s.entries[1].status, EntryStatus::Completed);
        s.entries[1].id.clone()
    } else {
        panic!("Expected Summary state after finishing on the last item");
    };

    // Score the last item: same code path the reflection sheet takes
    let play_id = first_play_id(&model, &last_entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: last_entry_id,
            play_id,
            score: Some(5),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Summary(ref s) = model.session_status {
        assert_eq!(play_of(&s.entries[1]).score, Some(5));
    } else {
        panic!("Expected Summary state");
    }
}

#[test]
fn test_update_entry_score_unknown_entry_id_is_silent_noop() {
    // The sheet snapshots the entry id at open time. If the session is
    // cleared (recovery, new session) before Continue, the id won't
    // match anything in the new model. `entry_for_update_mut` returns
    // None: the dispatch must be silent (no last_error, no panic).
    let mut model = model_with_summary();
    let live_entry_id = match model.session_status {
        SessionStatus::Summary(ref s) => s.entries[0].id.clone(),
        _ => panic!("Expected Summary state"),
    };
    let play_id = first_play_id(&model, &live_entry_id);

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: "no-such-entry".to_string(),
            play_id: play_id.clone(),
            score: Some(3),
        }),
    );

    // Same shape for tempo
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: "no-such-entry".to_string(),
            play_id,
            tempo: Some(120),
            user_set: true,
            click: None,
        }),
    );

    // Score and tempo handlers don't surface an error for unknown ids
    // (they're silent no-ops, matching the existing pattern).
    assert!(model.last_error.is_none());
}

#[test]
fn test_update_entry_score_rejected_on_skipped_entry_in_active_phase() {
    // SkipItem produces EntryStatus::Skipped, not Completed. The
    // status gate in the handlers should reject scoring a skipped
    // entry mid-session, just as it does in the summary phase.
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(2);

    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem { now: t1 }),
    );

    let (skipped_entry_id, running_entry_id) =
        if let SessionStatus::Active(ref a) = model.session_status {
            assert_eq!(a.entries[0].status, EntryStatus::Skipped);
            assert_eq!(a.current_index, 1, "Should have advanced past skipped item");
            (a.entries[0].id.clone(), a.entries[1].id.clone())
        } else {
            panic!("Expected Active state: second item should still be running");
        };

    // A skipped entry keeps no play of its own (#1739 decision 3).
    let play_id = first_play_id(&model, &running_entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: skipped_entry_id,
            play_id,
            score: Some(3),
        }),
    );

    assert_eq!(
        model.last_error, None,
        "turned away by its status, before the play id is checked"
    );

    // Score not applied: entry is Skipped, not Completed
    let SessionStatus::Active(ref a) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(a.entries[0].score_summary(), None);
    assert!(a.entries[0].plays.is_empty());
    assert_eq!(a.entries[0].status, EntryStatus::Skipped);
}

#[test]
fn test_update_entry_score_boundary_values() {
    let mut model = model_with_summary();

    let entry_id = if let SessionStatus::Summary(ref s) = model.session_status {
        s.entries[0].id.clone()
    } else {
        panic!("Expected Summary state");
    };

    // Score 1: minimum valid
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: entry_id.clone(),
            play_id,
            score: Some(1),
        }),
    );

    let SessionStatus::Summary(ref s) = model.session_status else {
        panic!("Expected Summary state");
    };
    assert_eq!(play_of(&s.entries[0]).score, Some(1));

    // Score 10: maximum valid
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: entry_id.clone(),
            play_id,
            score: Some(10),
        }),
    );

    let SessionStatus::Summary(ref s) = model.session_status else {
        panic!("Expected Summary state");
    };
    assert_eq!(play_of(&s.entries[0]).score, Some(10));
}

// --- SetEntryPlan Tests (#2246) ---

pub(super) fn library_variation(id: &str, label: &str) -> crate::domain::variation::Variation {
    crate::domain::variation::Variation {
        id: id.to_string(),
        label: label.to_string(),
        updated_at: Utc::now(),
        deleted_at: None,
    }
}

/// Two library variations the fixture exercise uses.
fn give_exercise_a_ladder(model: &mut Model) -> (String, String) {
    model.variations.extend([
        library_variation("v-c", "Hands separately"),
        library_variation("v-f", "Dotted rhythms"),
    ]);
    let ex = model
        .items
        .iter_mut()
        .find(|i| i.id == "exercise-1")
        .expect("fixture exercise");
    ex.variation_ids = vec!["v-c".to_string(), "v-f".to_string()];
    ("v-c".to_string(), "v-f".to_string())
}

/// Building state whose single entry is the laddered exercise. Local-first,
/// as on iOS; variations are gated to that mode (#1083).
fn model_with_exercise_building() -> (Model, String) {
    let mut model = model_with_library();
    give_exercise_a_ladder(&mut model);
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "exercise-1".to_string(),
        }),
    );
    let entry_id = building_entries(&model)[0].id.clone();
    (model, entry_id)
}

/// The same setlist carried through to Summary.
fn model_with_exercise_summary() -> (Model, String) {
    let (mut model, _) = model_with_exercise_building();
    let now = Utc::now();
    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: now + chrono::Duration::seconds(60),
            next_item_started_at: now + chrono::Duration::seconds(60),
            reading: TempoReading::silent(),
        }),
    );
    let entry_id = if let SessionStatus::Summary(ref s) = model.session_status {
        s.entries[0].id.clone()
    } else {
        panic!("Expected Summary state");
    };
    (model, entry_id)
}

fn set_plan(model: &mut Model, entry_id: &str, variations: &[&str]) {
    update(
        model,
        Event::Session(SessionEvent::SetEntryVariations {
            entry_id: entry_id.to_string(),
            variation_ids: variations.iter().map(|s| s.to_string()).collect(),
        }),
    );
}

fn planned(model: &Model) -> Vec<String> {
    session_entries(model)[0].plan.variation_ids.clone()
}

#[test]
fn a_plan_names_variations_while_building() {
    let (mut model, entry_id) = model_with_exercise_building();

    set_plan(&mut model, &entry_id, &["v-c", "v-f"]);

    assert!(model.last_error.is_none());
    assert_eq!(planned(&model), ["v-c", "v-f"]);

    set_plan(&mut model, &entry_id, &[]);
    assert_eq!(
        planned(&model),
        Vec::<String>::new(),
        "an empty list clears"
    );
}

/// Planning is a Building-phase move (#1739 decision 5): once the entry has
/// been practised the record is its plays, and `SwitchPlay` changes them.
#[test]
fn a_plan_is_rejected_on_a_completed_entry() {
    let (mut model, entry_id) = model_with_exercise_summary();

    set_plan(&mut model, &entry_id, &["v-c"]);

    assert_eq!(
        model.last_error.as_deref(),
        Some("An entry can only be planned while building"),
        "surfaced, not silent"
    );
    assert_eq!(planned(&model), Vec::<String>::new());
}

#[test]
fn a_plan_is_refused_whole_on_any_bad_name() {
    let cases: &[(&[&str], &str)] = &[
        (&["v-dead"], "That variation is no longer in the library"),
        (&["v-unknown"], "That variation is no longer in the library"),
        (&["v-c", "v-c"], "A variation is listed twice"),
    ];
    for (variations, message) in cases {
        let (mut model, entry_id) = model_with_exercise_building();
        model.variations.push(crate::domain::variation::Variation {
            deleted_at: Some(Utc::now()),
            ..library_variation("v-dead", "Slow")
        });

        set_plan(&mut model, &entry_id, variations);

        assert_eq!(
            model.last_error.as_deref(),
            Some(*message),
            "{variations:?}"
        );
        assert_eq!(planned(&model), Vec::<String>::new(), "{variations:?}");
    }
}

/// A library variation the item does not use can still be planned: the set
/// is what the item screen offers, not a fence (#2246).
#[test]
fn a_plan_may_name_any_live_library_variation() {
    let (mut model, entry_id) = model_with_exercise_building();
    model.variations.push(library_variation("v-other", "Slow"));

    set_plan(&mut model, &entry_id, &["v-other"]);

    assert!(model.last_error.is_none());
    assert_eq!(planned(&model), ["v-other"]);
}

#[test]
fn a_skipped_entry_keeps_its_plan() {
    let mut model = model_with_library();
    give_exercise_a_ladder(&mut model);
    let now = Utc::now();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    for id in ["exercise-1", "piece-1"] {
        update(
            &mut model,
            Event::Session(SessionEvent::AddToSetlist {
                item_id: id.to_string(),
            }),
        );
    }
    let entry_id = building_entries(&model)[0].id.clone();
    set_plan(&mut model, &entry_id, &["v-c"]);
    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem {
            now: now + chrono::Duration::seconds(2),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: now + chrono::Duration::seconds(60),
            next_item_started_at: now + chrono::Duration::seconds(60),
            reading: TempoReading::silent(),
        }),
    );

    let SessionStatus::Summary(ref s) = model.session_status else {
        panic!("Expected Summary state");
    };
    assert_eq!(s.entries[0].status, EntryStatus::Skipped);
    assert_eq!(s.entries[0].plan.variation_ids, vec!["v-c".to_string()]);
    assert!(s.entries[0].plays.is_empty());
}

/// Planned against played is the clearest sign of avoiding a hard part, and
/// it cannot be recovered later, so both ride the saved record (#2246).
#[test]
fn the_plan_and_what_was_played_both_reach_the_saved_session() {
    let (mut model, entry_id) = model_with_exercise_building();
    set_plan(&mut model, &entry_id, &["v-c"]);
    let now = Utc::now();
    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: now + chrono::Duration::seconds(60),
            next_item_started_at: now + chrono::Duration::seconds(60),
            reading: TempoReading::silent(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession {
            now: now + chrono::Duration::seconds(65),
        }),
    );
    update(
        &mut model,
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Ack),
    );

    assert_eq!(model.sessions.len(), 1);
    assert_eq!(model.sessions[0].capture_version, Some(CAPTURE_VERSION));
    let saved = &model.sessions[0].entries[0];
    assert_eq!(saved.plan.variation_ids, vec!["v-c".to_string()]);
    assert!(
        play_of(saved).variation_ids.is_empty(),
        "planned variations stay a plan: the play is what was played"
    );
}

#[test]
fn a_plan_for_an_unknown_entry_surfaces_an_error() {
    let (mut model, _) = model_with_exercise_building();

    set_plan(&mut model, "no-such-entry", &["v-c"]);

    assert_eq!(
        model.last_error.as_deref(),
        Some("Entry 'no-such-entry' not found in setlist")
    );
}

// --- UpdateEntryTempo Tests ---

// --- Tempo evidence (#1420, roadmap Q3) ---

fn tempo_entry_id(model: &Model) -> String {
    match model.session_status {
        SessionStatus::Summary(ref s) => s.entries[0].id.clone(),
        _ => panic!("Expected Summary state"),
    }
}

fn achieved_tempo(model: &Model, entry_id: &str) -> Option<u16> {
    match model.session_status {
        SessionStatus::Summary(ref s) => {
            let entry = s.entries.iter().find(|e| e.id == entry_id).unwrap();
            // Without this the negative tests would also pass against a
            // skipped entry, which the handler rejects for another reason.
            assert_eq!(entry.status, EntryStatus::Completed);
            play_of(entry).achieved_tempo
        }
        _ => panic!("Expected Summary state"),
    }
}

fn seven_eight_on_group_starts() -> ClickState {
    ClickState {
        metre: Metre {
            beats: 7,
            unit: 8,
            groups: Some(vec![3, 2, 2]),
        },
        sounding: 0b0101001,
    }
}

fn click_pattern(model: &Model, entry_id: &str) -> Option<ClickState> {
    match model.session_status {
        SessionStatus::Summary(ref s) => {
            let entry = s.entries.iter().find(|e| e.id == entry_id).unwrap();
            play_of(entry).click_pattern.clone()
        }
        _ => panic!("Expected Summary state"),
    }
}

// --- A tempo is stamped as its play closes (#1761) ---

fn sounding(bpm: u16, click: Option<ClickState>) -> TempoReading {
    TempoReading {
        bpm,
        click_sounding: true,
        click,
    }
}

fn every_beat_in_common_time() -> ClickState {
    ClickState {
        metre: Metre::default(),
        sounding: 0b1111,
    }
}

/// Two pieces, the first closed with `reading` and the second finished
/// silently: the summary the item-complete sheet writes to.
fn summary_closed_with(reading: TempoReading) -> Model {
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(30);
    let t2 = t1 + chrono::Duration::seconds(45);
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading,
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t2,
            next_item_started_at: t2,
            reading: TempoReading::silent(),
        }),
    );
    model
}

fn switch_to_d(model: &mut Model, at: DateTime<Utc>, reading: TempoReading) {
    let entry_id = only_entry(model).id.clone();
    update(
        model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: at,
            reading,
        }),
    );
}

fn hand_off(model: &mut Model, at: DateTime<Utc>, reading: TempoReading) {
    update(
        model,
        Event::Session(SessionEvent::PrepareReflection {
            now: at,
            reading: reading.clone(),
        }),
    );
    update(
        model,
        Event::Session(SessionEvent::NextItem {
            now: at,
            next_item_started_at: at,
            reading,
        }),
    );
}

fn set_tempo(model: &mut Model, tempo: Option<u16>, user_set: bool, click: Option<ClickState>) {
    let entry_id = tempo_entry_id(model);
    let play_id = first_play_id(model, &entry_id);
    update(
        model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id,
            play_id,
            tempo,
            user_set,
            click,
        }),
    );
}

fn tempos(entry: &SetlistEntry) -> Vec<(Option<&str>, u64, Option<u16>)> {
    entry
        .plays
        .iter()
        .map(|p| {
            (
                p.variation_ids.first().map(String::as_str),
                p.seconds,
                p.achieved_tempo,
            )
        })
        .collect()
}

#[test]
fn a_switch_with_the_click_sounding_stamps_the_play_it_closes_not_the_one_it_opens() {
    let (mut model, start) = model_with_variations();

    switch_to_d(
        &mut model,
        start + chrono::Duration::seconds(180),
        sounding(108, Some(every_beat_in_common_time())),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays[0].achieved_tempo, Some(108));
    assert_eq!(
        entry.plays[0].click_pattern,
        Some(every_beat_in_common_time())
    );
    assert_eq!(
        entry.plays[1].achieved_tempo, None,
        "the play the switch opened has not closed yet"
    );
    assert_eq!(entry.plays[1].click_pattern, None);
}

#[test]
fn re_tapping_the_open_way_with_the_click_sounding_stamps_nothing() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();

    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec![],
            now: start + chrono::Duration::seconds(180),
            reading: sounding(108, Some(every_beat_in_common_time())),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(play_of(entry).achieved_tempo, None);
    assert_eq!(play_of(entry).seconds, 0, "nothing closed");
}

/// The issue's case: six minutes of C at 108, then thirty seconds of D.
/// D reads 108 only because the click was still sounding at the hand-off.
#[test]
fn each_play_is_credited_with_the_click_that_sounded_as_it_closed() {
    let (mut model, start) = model_with_variations();
    let click = Some(every_beat_in_common_time());

    switch_to_d(
        &mut model,
        start + chrono::Duration::seconds(360),
        sounding(108, click.clone()),
    );
    hand_off(
        &mut model,
        start + chrono::Duration::seconds(390),
        sounding(108, click),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.status, EntryStatus::Completed);
    assert_eq!(
        tempos(entry),
        vec![(None, 360, Some(108)), (Some("v-d"), 30, Some(108))]
    );
}

#[test]
fn a_click_stopped_before_the_hand_off_leaves_the_last_play_unstamped() {
    let (mut model, start) = model_with_variations();

    switch_to_d(
        &mut model,
        start + chrono::Duration::seconds(360),
        sounding(108, Some(every_beat_in_common_time())),
    );
    hand_off(
        &mut model,
        start + chrono::Duration::seconds(390),
        TempoReading::silent(),
    );

    assert_eq!(
        tempos(only_entry(&model)),
        vec![(None, 360, Some(108)), (Some("v-d"), 30, None)]
    );
}

#[test]
fn a_silent_close_after_a_stamp_leaves_the_stamp() {
    let (mut model, start) = model_with_active_session(1);
    let ended = start + chrono::Duration::seconds(60);

    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: ended,
            reading: sounding(96, Some(every_beat_in_common_time())),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: ended,
            next_item_started_at: ended,
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.status, EntryStatus::Completed);
    assert_eq!(play_of(entry).achieved_tempo, Some(96));
    assert_eq!(
        play_of(entry).click_pattern,
        Some(every_beat_in_common_time())
    );
}

#[test]
fn a_later_sounding_close_overwrites_an_earlier_stamp() {
    let (mut model, start) = model_with_active_session(1);
    let ended = start + chrono::Duration::seconds(60);

    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: ended,
            reading: sounding(96, Some(every_beat_in_common_time())),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: ended,
            next_item_started_at: ended,
            reading: sounding(100, None),
        }),
    );

    let play = play_of(only_entry(&model));
    assert_eq!(play.achieved_tempo, Some(100));
    assert_eq!(play.click_pattern, None, "the later instant wins whole");
}

#[test]
fn prepare_reflection_then_next_item_with_the_same_reading_stamps_once() {
    let (mut model, start) = model_with_active_session(1);
    let ended = start + chrono::Duration::seconds(60);
    let reading = sounding(168, Some(seven_eight_on_group_starts()));

    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: ended,
            reading: reading.clone(),
        }),
    );
    let prefilled = play_of(only_entry(&model)).clone();
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: ended,
            next_item_started_at: ended,
            reading,
        }),
    );

    assert_eq!(
        prefilled.achieved_tempo,
        Some(84),
        "the sheet's rows read the stamp before the terminal event"
    );
    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(play_of(entry).achieved_tempo, prefilled.achieved_tempo);
    assert_eq!(play_of(entry).click_pattern, prefilled.click_pattern);
}

/// The row read `♪ = 168` in 7/8; the trend must see 84 crotchets, the
/// pattern that earned it rides alongside (#1499), and the sheet reads it
/// back in quavers (#1761).
#[test]
fn a_quaver_reading_is_stamped_as_crotchets_and_displayed_in_quavers() {
    let model = summary_closed_with(sounding(168, Some(seven_eight_on_group_starts())));
    let entry_id = tempo_entry_id(&model);

    assert_eq!(achieved_tempo(&model, &entry_id), Some(84));
    assert_eq!(
        click_pattern(&model, &entry_id),
        Some(seven_eight_on_group_starts())
    );
    let summary = Intrada.view(&model).summary.expect("in Summary");
    assert_eq!(summary.entries[0].plays[0].tempo_display, Some(168));
}

/// A sparse pattern never divides the bpm: the click on beat 4 at 120 is
/// still 120 (T19).
#[test]
fn a_sparse_pattern_leaves_a_crotchet_tempo_alone() {
    let model = summary_closed_with(sounding(
        120,
        Some(ClickState {
            metre: Metre::default(),
            sounding: 0b1000,
        }),
    ));

    assert_eq!(achieved_tempo(&model, &tempo_entry_id(&model)), Some(120));
}

#[test]
fn a_sounding_reading_with_no_click_state_is_stamped_in_crotchets() {
    let model = summary_closed_with(sounding(120, None));
    let entry_id = tempo_entry_id(&model);

    assert_eq!(achieved_tempo(&model, &entry_id), Some(120));
    assert_eq!(click_pattern(&model, &entry_id), None);
}

#[test]
fn ending_early_stamps_the_play_it_closes() {
    let (mut model, start) = model_with_active_session(2);

    update(
        &mut model,
        Event::Session(SessionEvent::EndSessionEarly {
            now: start + chrono::Duration::seconds(60),
            reading: sounding(92, None),
        }),
    );

    let entry = &session_entries(&model)[0];
    assert_eq!(entry.status, EntryStatus::Completed);
    assert_eq!(play_of(entry).achieved_tempo, Some(92));
}

/// A close is not a user action (#944): a reading that fails validation
/// stamps nothing and raises nothing, and the play still closes.
#[test]
fn an_invalid_reading_stamps_nothing_and_the_play_still_closes() {
    let minims = ClickState {
        metre: Metre {
            beats: 2,
            unit: 2,
            groups: None,
        },
        sounding: 0b11,
    };
    let no_beat = ClickState {
        metre: Metre::default(),
        sounding: 0,
    };
    let readings = [
        ("a click sounding no beat", sounding(108, Some(no_beat))),
        ("no tempo at all", sounding(0, None)),
        (
            "a tempo past the ceiling",
            sounding(validation::MAX_ACHIEVED_TEMPO + 1, None),
        ),
        (
            "a minim tempo past the ceiling once in crotchets",
            sounding(260, Some(minims)),
        ),
    ];
    for (case, reading) in readings {
        let (mut model, start) = model_with_variations();

        switch_to_d(&mut model, start + chrono::Duration::seconds(180), reading);

        let entry = only_entry(&model);
        assert_eq!(entry.plays.len(), 2, "{case}: the switch still happened");
        assert_eq!(entry.plays[0].seconds, 180, "{case}");
        assert_eq!(entry.plays[0].achieved_tempo, None, "{case}");
        assert_eq!(entry.plays[0].click_pattern, None, "{case}");
        assert!(
            model.last_error.is_none(),
            "{case}: a close raises no error"
        );
        assert_eq!(
            model.last_notice.as_deref(),
            Some(UNUSABLE_TEMPO_NOTICE),
            "{case}: the musician hears why the play has no tempo (#1325)"
        );
    }
}

fn minims_past_the_ceiling() -> TempoReading {
    sounding(
        260,
        Some(ClickState {
            metre: Metre {
                beats: 2,
                unit: 2,
                groups: None,
            },
            sounding: 0b11,
        }),
    )
}

#[test]
fn every_close_path_reports_a_reading_it_could_not_keep() {
    type Close = fn(&mut Model, DateTime<Utc>, TempoReading);
    let closes: [(&str, Close); 4] = [
        ("a switch", switch_to_d),
        ("the reflection sheet opening", |model, at, reading| {
            update(
                model,
                Event::Session(SessionEvent::PrepareReflection { now: at, reading }),
            );
        }),
        ("the last item", |model, at, reading| {
            update(
                model,
                Event::Session(SessionEvent::NextItem {
                    now: at,
                    next_item_started_at: at,
                    reading,
                }),
            );
        }),
        ("ending early", |model, at, reading| {
            update(
                model,
                Event::Session(SessionEvent::EndSessionEarly { now: at, reading }),
            );
        }),
    ];
    for (case, close) in closes {
        let (mut model, start) = model_with_variations();
        let error_seq = model.error_seq;
        let notice_seq = model.notice_seq;

        close(
            &mut model,
            start + chrono::Duration::seconds(180),
            minims_past_the_ceiling(),
        );

        assert_eq!(
            model.last_notice.as_deref(),
            Some(UNUSABLE_TEMPO_NOTICE),
            "{case}"
        );
        assert!(model.notice_seq > notice_seq, "{case}: a notice is a raise");
        assert_eq!(
            model.error_seq, error_seq,
            "{case}: a notice is not a refusal, so the haptic still fires"
        );
        assert!(model.last_error.is_none(), "{case}");
    }
}

#[test]
fn the_next_item_mid_session_reports_a_reading_it_could_not_keep() {
    let (mut model, start) = model_with_active_session(2);
    let error_seq = model.error_seq;

    let at = start + chrono::Duration::seconds(180);
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: at,
            next_item_started_at: at,
            reading: minims_past_the_ceiling(),
        }),
    );

    assert!(
        matches!(model.session_status, SessionStatus::Active(_)),
        "the session went on to the second item"
    );
    assert_eq!(model.last_notice.as_deref(), Some(UNUSABLE_TEMPO_NOTICE));
    assert_eq!(model.notice_seq, 1);
    assert_eq!(model.error_seq, error_seq);
}

#[test]
fn a_reading_the_core_keeps_or_ignores_raises_no_notice() {
    let readings = [
        ("silent", TempoReading::silent()),
        (
            "crotchets",
            sounding(108, Some(every_beat_in_common_time())),
        ),
        ("no click state", sounding(108, None)),
    ];
    for (case, reading) in readings {
        let (mut model, start) = model_with_variations();

        switch_to_d(&mut model, start + chrono::Duration::seconds(180), reading);

        assert_eq!(model.last_notice, None, "{case}");
        assert_eq!(model.notice_seq, 0, "{case}");
    }
}

#[test]
fn a_skip_carries_no_reading_and_raises_no_notice() {
    let (mut model, start) = model_with_variations();

    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem {
            now: start + chrono::Duration::seconds(180),
        }),
    );

    assert_eq!(model.last_notice, None);
    assert_eq!(model.notice_seq, 0);
}

#[test]
fn a_stamped_stray_tap_is_still_dropped() {
    let (mut model, start) = model_with_variations();
    let opened = only_entry(&model).plays[0].id.clone();
    switch_to_d(
        &mut model,
        start + chrono::Duration::seconds(298),
        TempoReading::silent(),
    );

    let ended = start + chrono::Duration::seconds(300);
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: ended,
            next_item_started_at: ended,
            reading: sounding(108, None),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 1, "a stamp is not a record");
    assert_eq!(entry.plays[0].id, opened);
}

/// Once played, a skip keeps each key's time without the scoring sheet (#3010).
#[test]
fn a_skip_after_playing_keeps_each_keys_time() {
    let (mut model, start) = model_with_variations();
    switch_to_d(
        &mut model,
        start + chrono::Duration::seconds(60),
        sounding(108, Some(every_beat_in_common_time())),
    );
    assert_eq!(
        only_entry(&model).plays[0].achieved_tempo,
        Some(108),
        "fixture: the switch stamped C"
    );

    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem {
            now: start + chrono::Duration::seconds(90),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.status, EntryStatus::Completed);
    assert_eq!(
        entry.plays.iter().map(|p| p.seconds).collect::<Vec<_>>(),
        vec![60, 30]
    );
    assert_eq!(entry.duration_secs, 90);
}

#[test]
fn a_tempo_nobody_set_leaves_a_stamp_alone() {
    let mut model = summary_closed_with(sounding(108, Some(every_beat_in_common_time())));

    set_tempo(&mut model, Some(96), false, None);

    let entry_id = tempo_entry_id(&model);
    assert_eq!(achieved_tempo(&model, &entry_id), Some(108));
    assert_eq!(
        click_pattern(&model, &entry_id),
        Some(every_beat_in_common_time())
    );
}

#[test]
fn a_tempo_the_musician_set_overwrites_a_stamp_and_keeps_its_pattern() {
    let mut model = summary_closed_with(sounding(168, Some(seven_eight_on_group_starts())));

    set_tempo(
        &mut model,
        Some(176),
        true,
        Some(every_beat_in_common_time()),
    );

    let entry_id = tempo_entry_id(&model);
    assert_eq!(
        achieved_tempo(&model, &entry_id),
        Some(176),
        "counted in the crotchets the row sent, the stamp's pattern kept"
    );
    assert_eq!(
        click_pattern(&model, &entry_id),
        Some(seven_eight_on_group_starts())
    );
}

#[test]
fn clearing_the_tempo_clears_a_stamped_pattern_with_it() {
    let mut model = summary_closed_with(sounding(168, Some(seven_eight_on_group_starts())));

    set_tempo(&mut model, None, false, Some(seven_eight_on_group_starts()));

    let entry_id = tempo_entry_id(&model);
    assert_eq!(achieved_tempo(&model, &entry_id), None);
    assert_eq!(click_pattern(&model, &entry_id), None);
}

#[test]
fn the_four_closing_events_round_trip_a_reading_on_the_bincode_wire() {
    let reading = sounding(168, Some(seven_eight_on_group_starts()));
    let events = [
        SessionEvent::SwitchPlay {
            entry_id: "e1".to_string(),
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: tap_at(),
            reading: reading.clone(),
        },
        SessionEvent::NextItem {
            now: tap_at(),
            next_item_started_at: tap_at(),
            reading: reading.clone(),
        },
        SessionEvent::EndSessionEarly {
            now: tap_at(),
            reading: reading.clone(),
        },
        SessionEvent::PrepareReflection {
            now: tap_at(),
            reading,
        },
    ];
    for event in events {
        crate::domain::types::assert_round_trips(Event::Session(event));
    }
}

/// A tempo set by hand records no pattern, since only a close stamps one
/// (#1761); the unit still names what the row displayed.
#[test]
fn a_silent_click_normalises_the_unit_but_records_no_pattern() {
    let mut model = model_with_summary();
    let entry_id = tempo_entry_id(&model);

    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: entry_id.clone(),
            play_id,
            tempo: Some(169),
            user_set: true,
            click: Some(seven_eight_on_group_starts()),
        }),
    );

    assert_eq!(achieved_tempo(&model, &entry_id), Some(85));
    assert_eq!(click_pattern(&model, &entry_id), None);
}

#[test]
fn a_click_that_sounds_no_beat_is_rejected_and_writes_nothing() {
    let mut model = model_with_summary();
    let entry_id = tempo_entry_id(&model);

    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: entry_id.clone(),
            play_id,
            tempo: Some(120),
            user_set: true,
            click: Some(ClickState {
                metre: Metre::default(),
                sounding: 0,
            }),
        }),
    );

    assert_eq!(
        model.last_error.as_deref(),
        Some("The click must sound on at least one beat of the bar")
    );
    assert_eq!(achieved_tempo(&model, &entry_id), None);
}

#[test]
fn tempo_the_user_set_themselves_is_recorded() {
    let mut model = model_with_summary();
    let entry_id = tempo_entry_id(&model);

    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: entry_id.clone(),
            play_id,
            tempo: Some(120),
            user_set: true,
            click: None,
        }),
    );

    assert_eq!(achieved_tempo(&model, &entry_id), Some(120));
}

#[test]
fn an_untouched_default_is_not_recorded() {
    let mut model = model_with_summary();
    let entry_id = tempo_entry_id(&model);

    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: entry_id.clone(),
            play_id,
            tempo: Some(96),
            user_set: false,
            click: None,
        }),
    );

    assert_eq!(
        achieved_tempo(&model, &entry_id),
        None,
        "a pre-fill nobody looked at is not a measurement"
    );
}

#[test]
fn an_untouched_default_does_not_erase_a_measured_tempo() {
    let mut model = model_with_summary();
    let entry_id = tempo_entry_id(&model);

    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: entry_id.clone(),
            play_id,
            tempo: Some(120),
            user_set: true,
            click: None,
        }),
    );
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: entry_id.clone(),
            play_id,
            tempo: Some(96),
            user_set: false,
            click: None,
        }),
    );

    assert_eq!(
        achieved_tempo(&model, &entry_id),
        Some(120),
        "a report that is not a measurement must not destroy one that was"
    );
}

#[test]
fn clearing_the_tempo_needs_no_evidence() {
    for user_set in [false, true] {
        let mut model = model_with_summary();
        let entry_id = tempo_entry_id(&model);

        let play_id = first_play_id(&model, &entry_id);
        update(
            &mut model,
            Event::Session(SessionEvent::UpdateEntryTempo {
                entry_id: entry_id.clone(),
                play_id,
                tempo: Some(120),
                user_set: true,
                click: None,
            }),
        );
        assert_eq!(
            achieved_tempo(&model, &entry_id),
            Some(120),
            "user_set {user_set}"
        );

        let play_id = first_play_id(&model, &entry_id);
        update(
            &mut model,
            Event::Session(SessionEvent::UpdateEntryTempo {
                entry_id: entry_id.clone(),
                play_id,
                tempo: None,
                user_set,
                click: None,
            }),
        );

        assert_eq!(
            achieved_tempo(&model, &entry_id),
            None,
            "user_set {user_set}"
        );
    }
}

#[test]
fn update_entry_tempo_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::UpdateEntryTempo {
        entry_id: "entry-1".to_string(),
        play_id: "play-1".to_string(),
        tempo: Some(132),
        user_set: true,
        click: None,
    }));
}

#[test]
fn test_update_entry_tempo_rejected_on_skipped() {
    // Build a summary with a skipped entry: skip item 1, complete item 2
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(2);
    let t2 = t1 + chrono::Duration::seconds(30);

    // Skip first item
    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem { now: t1 }),
    );
    // Finish session (completes second item, transitions to summary)
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t2,
            next_item_started_at: t2,
            reading: TempoReading::silent(),
        }),
    );

    // Find the skipped entry
    let (skipped_entry_id, practised_entry_id) =
        if let SessionStatus::Summary(ref s) = model.session_status {
            let skipped = s
                .entries
                .iter()
                .find(|e| e.status == EntryStatus::Skipped)
                .expect("Should have a skipped entry");
            let practised = s
                .entries
                .iter()
                .find(|e| e.status == EntryStatus::Completed)
                .expect("Should have a completed entry");
            (skipped.id.clone(), practised.id.clone())
        } else {
            panic!("Expected Summary state");
        };

    // A skipped entry keeps no play of its own (#1739 decision 3), so the
    // sheet can only ever send a play id from the practised item.
    let play_id = first_play_id(&model, &practised_entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: skipped_entry_id.clone(),
            play_id,
            tempo: Some(100),
            user_set: true,
            click: None,
        }),
    );

    assert_eq!(
        model.last_error, None,
        "turned away by its status, before the play id is checked"
    );

    let SessionStatus::Summary(ref s) = model.session_status else {
        panic!("Expected Summary state");
    };
    let skipped = s.entries.iter().find(|e| e.id == skipped_entry_id).unwrap();
    assert!(skipped.plays.is_empty(), "no play means no tempo recorded");
}

#[test]
fn test_update_entry_tempo_rejected_out_of_range() {
    let mut model = model_with_summary();

    let entry_id = if let SessionStatus::Summary(ref s) = model.session_status {
        s.entries[0].id.clone()
    } else {
        panic!("Expected Summary state");
    };

    // Tempo 0: out of range
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: entry_id.clone(),
            play_id,
            tempo: Some(0),
            user_set: true,
            click: None,
        }),
    );

    let SessionStatus::Summary(ref s) = model.session_status else {
        panic!("Expected Summary state");
    };
    assert_eq!(play_of(&s.entries[0]).achieved_tempo, None);

    // Tempo 501: out of range
    let play_id = first_play_id(&model, &entry_id);
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryTempo {
            entry_id: entry_id.clone(),
            play_id,
            tempo: Some(501),
            user_set: true,
            click: None,
        }),
    );

    let SessionStatus::Summary(ref s) = model.session_status else {
        panic!("Expected Summary state");
    };
    assert_eq!(play_of(&s.entries[0]).achieved_tempo, None);
}

// --- SessionsData Serialization Test ---

#[test]
fn test_sessions_data_serialization() {
    use crate::domain::types::SessionsData;

    let data = SessionsData { sessions: vec![] };
    let json = serde_json::to_string(&data).unwrap();
    let parsed: SessionsData = serde_json::from_str(&json).unwrap();
    assert!(parsed.sessions.is_empty());
}

// --- Intention Tests ---

#[test]
fn test_set_entry_intention() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-1".to_string(),
        }),
    );

    let entry_id = if let SessionStatus::Building(ref b) = model.session_status {
        b.entries[0].id.clone()
    } else {
        panic!("Expected Building state");
    };

    update(
        &mut model,
        Event::Session(SessionEvent::SetEntryIntention {
            entry_id,
            intention: Some("Work on left hand".to_string()),
        }),
    );

    assert!(model.last_error.is_none());
    if let SessionStatus::Building(ref b) = model.session_status {
        assert_eq!(
            b.entries[0].plan.intention,
            Some("Work on left hand".to_string())
        );
    } else {
        panic!("Expected Building state");
    }
}

/// The aim box sends every keystroke; the core keeps the trimmed text and
/// treats a blank aim as none, so neither phone repeats the rule (#2467).
#[test]
fn an_aim_is_kept_trimmed_and_a_blank_one_is_none() {
    let cases = [
        (Some("  Work on left hand \n"), Some("Work on left hand")),
        (Some("Even quavers"), Some("Even quavers")),
        (Some("   "), None),
        (Some(""), None),
        (None, None),
    ];
    for (typed, kept) in cases {
        let mut model = model_with_library();
        update(&mut model, Event::Session(SessionEvent::StartBuilding));
        update(
            &mut model,
            Event::Session(SessionEvent::AddToSetlist {
                item_id: "piece-1".to_string(),
            }),
        );
        let SessionStatus::Building(ref b) = model.session_status else {
            panic!("Expected Building state");
        };
        let entry_id = b.entries[0].id.clone();
        update(
            &mut model,
            Event::Session(SessionEvent::SetEntryIntention {
                entry_id: entry_id.clone(),
                intention: Some("Earlier aim".to_string()),
            }),
        );

        update(
            &mut model,
            Event::Session(SessionEvent::SetEntryIntention {
                entry_id,
                intention: typed.map(str::to_string),
            }),
        );

        assert!(model.last_error.is_none(), "{typed:?}");
        let SessionStatus::Building(ref b) = model.session_status else {
            panic!("Expected Building state");
        };
        assert_eq!(b.entries[0].plan.intention.as_deref(), kept, "{typed:?}");
    }
}

/// The length check reads what is kept, so padding cannot push an aim over.
#[test]
fn an_aim_at_the_limit_with_padding_is_accepted() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-1".to_string(),
        }),
    );
    let SessionStatus::Building(ref b) = model.session_status else {
        panic!("Expected Building state");
    };
    let entry_id = b.entries[0].id.clone();
    let full = "a".repeat(crate::validation::MAX_INTENTION);

    update(
        &mut model,
        Event::Session(SessionEvent::SetEntryIntention {
            entry_id,
            intention: Some(format!("  {full}  ")),
        }),
    );

    assert!(model.last_error.is_none());
    let SessionStatus::Building(ref b) = model.session_status else {
        panic!("Expected Building state");
    };
    assert_eq!(b.entries[0].plan.intention.as_deref(), Some(full.as_str()));
}

/// The tags read the picker's own list, so a variation deleted or taken off
/// the item since it was planned, which the picker can no longer untick, is
/// not shown (#2467).
#[test]
fn tags_name_only_the_variations_still_on_the_item() {
    use crate::domain::item::ItemEvent;
    use crate::domain::item::VariationEvent;
    let mut model = model_with_library();
    let set_variations = |ids: Vec<String>, new: Vec<&str>| {
        Event::Item(ItemEvent::UpdateItemVariations {
            id: "piece-1".to_string(),
            variation_ids: ids,
            new_labels: new.into_iter().map(str::to_string).collect(),
        })
    };
    update(
        &mut model,
        set_variations(vec![], vec!["Dotted", "Swung", "Legato"]),
    );
    let id = |model: &Model, label: &str| {
        model
            .variations
            .iter()
            .find(|v| v.label == label)
            .map(|v| v.id.clone())
            .expect("minted")
    };
    let (dotted, swung, legato) = (
        id(&model, "Dotted"),
        id(&model, "Swung"),
        id(&model, "Legato"),
    );
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-1".to_string(),
        }),
    );
    let entry_id = crate::view::rendered(&model)
        .view
        .building_setlist
        .expect("building")
        .entries[0]
        .id
        .clone();
    update(
        &mut model,
        Event::Session(SessionEvent::SetEntryVariations {
            entry_id,
            variation_ids: vec![dotted.clone(), swung.clone(), legato],
        }),
    );
    let tags = |model: &Model| {
        crate::view::rendered(model)
            .view
            .building_setlist
            .expect("building")
            .entries[0]
            .plan_tags
            .clone()
    };
    assert!(model.last_error.is_none(), "{:?}", model.last_error);
    assert_eq!(tags(&model), ["Dotted", "Swung", "Legato"]);

    update(
        &mut model,
        set_variations(vec![dotted, swung.clone()], vec![]),
    );
    update(
        &mut model,
        Event::Variation(VariationEvent::Delete { id: swung }),
    );

    assert_eq!(tags(&model), ["Dotted"]);
}

const TAP_AT: &str = "2026-09-03T09:00:00Z";

fn tap_at() -> DateTime<Utc> {
    TAP_AT.parse().expect("fixed timestamp")
}

fn active_entry(model: &Model, index: usize) -> &SetlistEntry {
    let SessionStatus::Active(ref a) = model.session_status else {
        panic!("Expected Active state");
    };
    &a.entries[index]
}

// ── SetEntryDuration (Building phase) tests ──────────────────────

fn building_with_one_entry() -> (Model, String) {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    add(&mut model, "piece-1");
    let entry_id = building_entries(&model)[0].id.clone();
    (model, entry_id)
}

fn set_duration(model: &mut Model, entry_id: &str, duration_secs: Option<u32>) {
    update(
        model,
        Event::Session(SessionEvent::SetEntryDuration {
            entry_id: entry_id.to_string(),
            duration_secs,
        }),
    );
}

#[test]
fn set_entry_duration_lands_at_either_bound() {
    let (mut model, entry_id) = building_with_one_entry();
    assert_eq!(building_entries(&model)[0].plan.duration_secs, Some(600));

    set_duration(&mut model, &entry_id, Some(60));
    assert!(model.last_error.is_none());
    assert_eq!(building_entries(&model)[0].plan.duration_secs, Some(60));

    set_duration(&mut model, &entry_id, Some(3600));
    assert!(model.last_error.is_none());
    assert_eq!(building_entries(&model)[0].plan.duration_secs, Some(3600));
}

#[test]
fn set_entry_duration_outside_the_range_is_refused_and_keeps_the_plan() {
    for out_of_range in [0, 59, 3601] {
        let (mut model, entry_id) = building_with_one_entry();
        set_duration(&mut model, &entry_id, Some(600));

        set_duration(&mut model, &entry_id, Some(out_of_range));

        assert_eq!(
            model.last_error.as_deref(),
            Some("Planned duration must be between 60 and 3600 seconds"),
            "{out_of_range} was accepted"
        );
        assert_eq!(building_entries(&model)[0].plan.duration_secs, Some(600));
    }
}

#[test]
fn set_entry_duration_none_clears_the_plan() {
    let (mut model, entry_id) = building_with_one_entry();
    set_duration(&mut model, &entry_id, Some(600));
    assert_eq!(building_entries(&model)[0].plan.duration_secs, Some(600));

    set_duration(&mut model, &entry_id, None);

    assert!(model.last_error.is_none());
    assert_eq!(building_entries(&model)[0].plan.duration_secs, None);
}

#[test]
fn test_update_session_score_sets_and_validates() {
    let mut model = model_with_summary();

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateSessionScore { score: Some(8) }),
    );
    assert!(model.last_error.is_none());
    if let SessionStatus::Summary(ref s) = model.session_status {
        assert_eq!(s.session_score, Some(8));
    } else {
        panic!("Expected Summary state");
    }

    // Out of range is rejected, leaving the prior value intact.
    update(
        &mut model,
        Event::Session(SessionEvent::UpdateSessionScore { score: Some(11) }),
    );
    assert!(model.last_error.is_none());
    let SessionStatus::Summary(ref s) = model.session_status else {
        panic!("Expected Summary state");
    };
    assert_eq!(s.session_score, Some(8));
}

/// `group_id` rides `SetlistEntry` across the bincode FFI wire (in the
/// persisted `PracticeSession` and the ViewModel). It is the sole input to
/// the B1 context derivation, so a silent drop on the wire would erase every
/// piece context. Guard the whole entry, with `group_id` set, against the
/// #846 class.
#[test]
fn setlist_entry_with_group_id_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(SetlistEntry {
        id: "e1".to_string(),
        plan: PlannedItem {
            item_id: "ex-1".to_string(),
            item_type: ItemKind::Exercise,
            intention: Some("even tone".to_string()),
            duration_secs: Some(300),
            group_id: Some("g1".to_string()),
            variation_ids: vec!["v-2".to_string()],
            key: None,
            keys: Vec::new(),
        },
        item_title: "Scales".to_string(),
        position: 0,
        duration_secs: 300,
        status: EntryStatus::Completed,
        notes: Some("warm up".to_string()),
        plays: vec![Play {
            id: "e1-play".to_string(),
            key: crate::domain::key::Key::parse("Eb major"),
            variation_ids: vec!["v-1".to_string(), "v-2".to_string()],
            started_at: tap_at(),
            seconds: 300,
            tempo_changes: vec![TempoChange {
                at: tap_at(),
                tempo: 84,
                click_sounding: true,
            }],
            achieved_tempo: Some(96),
            click_pattern: None,
            score: Some(6),
            away: Vec::new(),
            note: None,
        }],
    });
}

fn pinned_active_session() -> ActiveSession {
    let started: DateTime<Utc> = "2026-09-03T08:47:00Z".parse().expect("fixed");
    let mut touched = create_entry("p1", "Clair de Lune", ItemKind::Piece, 0);
    touched.id = "e1".to_string();
    touched.status = EntryStatus::Completed;
    touched.duration_secs = 300;
    touched.notes = Some("phrasing".to_string());
    touched.plan.intention = Some("evenness".to_string());
    touched.plan.duration_secs = Some(300);
    touched.plan.group_id = Some("g1".to_string());
    touched.plan.variation_ids = vec!["v-1".to_string()];
    touched.plan.key = crate::domain::key::Key::parse("G major");
    touched.plan.keys = vec![key("G major"), key("D major")];
    touched.plays = vec![Play {
        id: "e1-play".to_string(),
        key: crate::domain::key::Key::parse("C# minor"),
        variation_ids: vec!["v-1".to_string(), "v-2".to_string()],
        started_at: tap_at(),
        seconds: 300,
        tempo_changes: vec![TempoChange {
            at: tap_at() + chrono::Duration::seconds(20),
            tempo: 120,
            click_sounding: true,
        }],
        achieved_tempo: Some(120),
        click_pattern: Some(seven_eight_on_group_starts()),
        score: Some(4),
        away: vec![
            Away {
                left_at: tap_at() + chrono::Duration::seconds(60),
                back_at: Some(tap_at() + chrono::Duration::seconds(420)),
                left_out: true,
            },
            Away {
                left_at: tap_at() + chrono::Duration::seconds(500),
                back_at: None,
                left_out: false,
            },
        ],
        note: Some("thumb under".to_string()),
    }];
    let mut untouched = create_entry("x1", "Scales", ItemKind::Exercise, 1);
    untouched.id = "e2".to_string();
    ActiveSession {
        id: "s1".to_string(),
        entries: vec![touched, untouched],
        current_index: 1,
        current_item_started_at: tap_at(),
        session_started_at: started,
        reflection: Some(ReflectionDraft {
            now: tap_at(),
            reading: TempoReading {
                bpm: 168,
                click_sounding: true,
                click: Some(seven_eight_on_group_starts()),
            },
            answers: ReflectionAnswers {
                marks: vec![DraftMark {
                    play_id: "e2-play".to_string(),
                    score: 6,
                }],
                note: "steady".to_string(),
                tempos: vec![DraftTempo {
                    play_id: "e2-play".to_string(),
                    tempo: 150,
                    click: None,
                }],
                ways: vec![DraftWay {
                    play_id: "e2-play".to_string(),
                    key: crate::domain::key::Key::parse("D major"),
                    variation_ids: vec!["v-1".to_string()],
                }],
                notes: vec![DraftNote {
                    play_id: "e2-play".to_string(),
                    note: "lighter".to_string(),
                }],
            },
        }),
        length_mins: Some(30),
        finish_on_time: true,
    }
}

const PINNED_ACTIVE_SESSION_HEX: &str = concat!(
    "020000000000000073310200000000000000020000000000000065310200000000000000703100",
    "0000000108000000000000006576656e6e657373012c0100000102000000000000006731010000",
    "00000000000300000000000000762d310104000000000000000100000000020000000000000004",
    "000000000000000100000000010000000000000001000000000d00000000000000436c61697220",
    "6465204c756e6500000000000000002c0100000000000000000000010800000000000000706872",
    "6173696e670100000000000000070000000000000065312d706c61790100000000010000000101",
    "00000002000000000000000300000000000000762d310300000000000000762d32140000000000",
    "0000323032362d30392d30335430393a30303a30305a2c01000000000000010000000000000014",
    "00000000000000323032362d30392d30335430393a30303a32305a780001017800010708010300",
    "0000000000000302022900010402000000000000001400000000000000323032362d30392d3033",
    "5430393a30313a30305a011400000000000000323032362d30392d30335430393a30373a30305a",
    "011400000000000000323032362d30392d30335430393a30383a32305a0000010b000000000000",
    "007468756d6220756e646572020000000000000065320200000000000000783101000000000000",
    "000000000000000000000000000000000006000000000000005363616c65730100000000000000",
    "000000000000000002000000000000000000000000010000000000000014000000000000003230",
    "32362d30392d30335430393a30303a30305a1400000000000000323032362d30392d3033543038",
    "3a34373a30305a011400000000000000323032362d30392d30335430393a30303a30305aa80001",
    "01070801030000000000000003020229000100000000000000070000000000000065322d706c61",
    "790606000000000000007374656164790100000000000000070000000000000065322d706c6179",
    "9600000100000000000000070000000000000065322d706c617901010000000000000001000000",
    "0001000000000000000300000000000000762d310100000000000000070000000000000065322d",
    "706c617907000000000000006c696768746572011e0001",
);

const PINNED_BLOB_VERSION: u32 = 15;

/// The blob is positional bincode written by one build and read by the
/// next (#1345); the shell's storage key follows `BLOB_VERSION`, so a bump
/// here is what retires the old blob (#1116). The test cannot tell a
/// re-pin with a bump from one without: the failure message is the protocol.
#[test]
fn active_session_blob_wire_is_pinned() {
    use crux_core::bridge::{BincodeFfiFormat, FfiFormat};
    let session = pinned_active_session();
    let mut bytes = Vec::new();
    BincodeFfiFormat::serialize(&mut bytes, &session).expect("serialize");
    let hex: String = bytes.iter().map(|b| format!("{b:02x}")).collect();
    assert_eq!(
        (ActiveSession::BLOB_VERSION, hex.as_str()),
        (PINNED_BLOB_VERSION, PINNED_ACTIVE_SESSION_HEX),
        "the crash-recovery blob changed shape: bump ActiveSession::BLOB_VERSION and PINNED_BLOB_VERSION, then re-pin the hex. Never only the hex."
    );
    let back: ActiveSession =
        BincodeFfiFormat::deserialize(&bytes).expect("must decode on the FFI wire (#846)");
    assert_eq!(back, session);
}

/// The extended tempo payload crosses the bridge with the click state on
/// both its `Some` and `None` sides (#846 class), pinned before any screen
/// sends it.
#[test]
fn update_entry_tempo_with_click_state_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::UpdateEntryTempo {
        entry_id: "e1".to_string(),
        play_id: "play-1".to_string(),
        tempo: Some(168),
        user_set: false,
        click: Some(seven_eight_on_group_starts()),
    }));
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::UpdateEntryTempo {
        entry_id: "e1".to_string(),
        play_id: "play-1".to_string(),
        tempo: None,
        user_set: true,
        click: None,
    }));
}

/// The plan and every new event cross the bridge (#846 class), pinned
/// before any screen sends them (#2246, #2107).
#[test]
fn plan_switch_and_tap_events_round_trip_on_ffi_bincode_wire() {
    use crate::app::Event::Session as S;
    let reading = TempoReading {
        bpm: 168,
        click_sounding: true,
        click: Some(seven_eight_on_group_starts()),
    };
    for event in [
        SessionEvent::SetEntryVariations {
            entry_id: "e1".to_string(),
            variation_ids: vec!["v1".to_string(), "v2".to_string()],
        },
        SessionEvent::SwitchPlay {
            entry_id: "e1".to_string(),
            key: crate::domain::key::Key::parse("F# minor"),
            variation_ids: vec!["v1".to_string(), "v2".to_string()],
            now: tap_at(),
            reading: reading.clone(),
        },
        SessionEvent::TempoChanged {
            now: tap_at(),
            reading,
        },
        SessionEvent::RetiredSessionFound,
    ] {
        crate::domain::types::assert_round_trips(S(event));
    }
}

// ── Variations and plays (#1739) ───────────────────────────────────

/// An exercise with two live variations and one tombstoned, in a session
/// that has already started on the plain first play. `v-gone` is the dead one.
fn model_with_variations() -> (Model, DateTime<Utc>) {
    let (model, now) = building_with_variations();
    let mut model = model;
    update(
        &mut model,
        Event::Session(SessionEvent::StartSession { now }),
    );
    (model, now)
}

fn building_with_variations() -> (Model, DateTime<Utc>) {
    let mut model = model_with_library();
    let now = Utc::now();
    model.variations.extend([
        library_variation("v-c", "Hands separately"),
        library_variation("v-d", "Dotted rhythms"),
        crate::domain::variation::Variation {
            deleted_at: Some(now),
            ..library_variation("v-gone", "Back to front")
        },
    ]);
    let exercise = model
        .items
        .iter_mut()
        .find(|i| i.id == "exercise-1")
        .expect("the library fixture has exercise-1");
    exercise.variation_ids = vec!["v-c".to_string(), "v-d".to_string(), "v-gone".to_string()];

    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "exercise-1".to_string(),
        }),
    );
    (model, now)
}

fn only_entry(model: &Model) -> &SetlistEntry {
    &session_entries(model)[0]
}

#[test]
fn a_piece_records_exactly_one_unattributed_play() {
    let (model, _) = model_with_active_session(1);

    let entry = only_entry(&model);
    assert_eq!(entry.plan.item_type, ItemKind::Piece);
    assert_eq!(entry.plays.len(), 1);
    assert!(play_of(entry).is_plain_run_through());
}

#[test]
fn switching_mid_item_closes_the_open_play_and_opens_another() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    let switched_at = start + chrono::Duration::seconds(180);

    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: switched_at,
            reading: TempoReading::silent(),
        }),
    );

    assert!(model.last_error.is_none());
    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 2);
    assert_eq!(entry.plays[0].seconds, 180);
    assert_eq!(entry.plays[1].variation_ids, vec!["v-d".to_string()]);
    assert_eq!(entry.plays[1].seconds, 0);
}

#[test]
fn switching_to_the_variation_already_open_writes_nothing() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id: entry_id.clone(),
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(60),
            reading: TempoReading::silent(),
        }),
    );
    let open = play_of(only_entry(&model)).id.clone();

    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(80),
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 2, "the stray tap opened nothing");
    assert_eq!(play_of(entry).id, open, "the open play carries on");
}

#[test]
fn naming_the_open_key_in_its_other_spelling_writes_nothing() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    let switch = |key: &str, secs: i64| {
        Event::Session(SessionEvent::SwitchPlay {
            entry_id: entry_id.clone(),
            key: crate::domain::key::Key::parse(key),
            variation_ids: vec![],
            now: start + chrono::Duration::seconds(secs),
            reading: TempoReading::silent(),
        })
    };
    update(&mut model, switch("Eb major", 60));

    update(&mut model, switch("D# major", 90));

    assert_eq!(only_entry(&model).plays.len(), 2, "one key, two spellings");
}

#[test]
fn naming_the_written_key_is_the_play_already_open() {
    let mut model = model_with_library();
    model
        .items
        .iter_mut()
        .find(|i| i.id == "exercise-1")
        .expect("the library fixture has exercise-1")
        .key = crate::domain::key::Key::parse("Eb major");
    let (mut model, start) = {
        let now = Utc::now();
        update(&mut model, Event::Session(SessionEvent::StartBuilding));
        update(
            &mut model,
            Event::Session(SessionEvent::AddToSetlist {
                item_id: "exercise-1".to_string(),
            }),
        );
        update(
            &mut model,
            Event::Session(SessionEvent::StartSession { now }),
        );
        (model, now)
    };
    let entry_id = only_entry(&model).id.clone();
    let open = play_of(only_entry(&model)).id.clone();

    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: crate::domain::key::Key::parse("D# major"),
            variation_ids: vec![],
            now: start + chrono::Duration::seconds(20),
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 1, "the written key is already open");
    assert_eq!(play_of(entry).id, open);
}

#[test]
fn scoring_names_the_play_it_marks() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id: entry_id.clone(),
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(60),
            reading: TempoReading::silent(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(600),
            next_item_started_at: start + chrono::Duration::seconds(600),
            reading: TempoReading::silent(),
        }),
    );
    let first = only_entry(&model).plays[0].id.clone();

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id,
            play_id: first,
            score: Some(7),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays[0].score, Some(7));
    assert_eq!(entry.plays[1].score, None, "only the named play is marked");
}

#[test]
fn a_play_id_from_another_entry_is_rejected() {
    let (mut model, start) = model_with_active_session(2);
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(300),
            next_item_started_at: start + chrono::Duration::seconds(300),
            reading: TempoReading::silent(),
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(600),
            next_item_started_at: start + chrono::Duration::seconds(600),
            reading: TempoReading::silent(),
        }),
    );
    let first_entry = session_entries(&model)[0].id.clone();
    let second_entry = session_entries(&model)[1].id.clone();
    let foreign = first_play_id(&model, &second_entry);

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id: first_entry.clone(),
            play_id: foreign,
            score: Some(7),
        }),
    );

    assert_eq!(
        model.last_error.as_deref(),
        Some("That play doesn't belong to this item")
    );
    let entry = session_entries(&model)
        .iter()
        .find(|e| e.id == first_entry)
        .expect("the entry is there");
    assert!(entry.plays.iter().all(|p| p.score.is_none()));
}

#[test]
fn switching_to_a_dead_variation_is_rejected() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();

    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-gone".to_string()],
            now: start + chrono::Duration::seconds(60),
            reading: TempoReading::silent(),
        }),
    );

    assert_eq!(
        model.last_error.as_deref(),
        Some("That variation is no longer in the library")
    );
    assert_eq!(only_entry(&model).plays.len(), 1);
}

#[test]
fn an_entry_stops_at_the_play_cap() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();

    // Alternate, so every switch is a real one rather than a no-op.
    for i in 0..validation::MAX_PLAYS_PER_ENTRY + 4 {
        let variation = if i % 2 == 0 { "v-d" } else { "v-c" };
        update(
            &mut model,
            Event::Session(SessionEvent::SwitchPlay {
                entry_id: entry_id.clone(),
                key: None,
                variation_ids: vec![variation.to_string()],
                now: start + chrono::Duration::seconds(60 * (i as i64 + 1)),
                reading: TempoReading::silent(),
            }),
        );
    }

    assert_eq!(
        only_entry(&model).plays.len(),
        validation::MAX_PLAYS_PER_ENTRY
    );
    assert_eq!(
        model.last_error.as_deref(),
        Some("An item can record at most 24 plays")
    );
}

#[test]
fn finishing_drops_a_play_that_recorded_nothing() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    let opened = only_entry(&model).plays[0].id.clone();
    // A stray tap on the picker, two seconds before the end.
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(298),
            reading: TempoReading::silent(),
        }),
    );

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(300),
            next_item_started_at: start + chrono::Duration::seconds(300),
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(
        entry.plays[0].id, opened,
        "the stray tap's play went, not the real one"
    );
}

/// The drop must never empty a practised entry, or the item-complete sheet
/// would hold a `play_id` the core has just deleted and every mark it sent
/// would be refused (#1739 decision 3's invariant).
#[test]
fn finishing_keeps_the_only_play_however_short() {
    let (mut model, start) = model_with_variations();
    let opened = only_entry(&model).plays[0].id.clone();

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(2),
            next_item_started_at: start + chrono::Duration::seconds(2),
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.status, EntryStatus::Completed);
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(entry.plays[0].id, opened);
}

// --- PrepareReflection and play_would_survive_drop (#1758) -------------

fn play_by_id<'a>(entry: &'a SetlistEntry, id: &str) -> &'a Play {
    entry
        .plays
        .iter()
        .find(|p| p.id == id)
        .expect("the play is still in the entry")
}

#[test]
fn a_stray_tap_predicts_as_unmarkable_and_is_dropped() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    let opened = only_entry(&model).plays[0].id.clone();
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id: entry_id.clone(),
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(298),
            reading: TempoReading::silent(),
        }),
    );
    let stray_tap = only_entry(&model).plays[1].id.clone();

    // The picker tap two seconds before the end: still the open play, so
    // its true duration is unknown until this stamps it.
    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: start + chrono::Duration::seconds(300),
            reading: TempoReading::silent(),
        }),
    );
    let entry = only_entry(&model);
    assert_eq!(
        play_by_id(entry, &stray_tap).seconds,
        2,
        "PrepareReflection stamped the real duration, not the open play's 0"
    );
    assert!(!play_would_survive_drop(
        entry,
        play_by_id(entry, &stray_tap),
        &[]
    ));
    assert!(play_would_survive_drop(
        entry,
        play_by_id(entry, &opened),
        &[]
    ));

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(300),
            next_item_started_at: start + chrono::Duration::seconds(300),
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(entry.plays[0].id, opened, "the prediction matched the drop");
}

#[test]
fn the_sole_play_predicts_as_markable_however_short() {
    let entry = SetlistEntry {
        plays: vec![Play {
            seconds: 2,
            ..Play::fixture()
        }],
        ..SetlistEntry::fixture()
    };

    assert!(play_would_survive_drop(&entry, &entry.plays[0], &[]));
}

#[test]
fn when_every_play_is_incidental_only_the_first_predicts_as_markable() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    let opened = only_entry(&model).plays[0].id.clone();
    // A switch two seconds in, then PrepareReflection a second later:
    // both plays run under the five second threshold with no mark or
    // repetitions, so both are incidental and only the fallback survivor
    // should predict markable.
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(2),
            reading: TempoReading::silent(),
        }),
    );
    let second = only_entry(&model).plays[1].id.clone();
    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: start + chrono::Duration::seconds(3),
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert!(play_would_survive_drop(
        entry,
        play_by_id(entry, &opened),
        &[]
    ));
    assert!(!play_would_survive_drop(
        entry,
        play_by_id(entry, &second),
        &[]
    ));

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(3),
            next_item_started_at: start + chrono::Duration::seconds(3),
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(entry.plays[0].id, opened, "the prediction matched the drop");
}

/// Mutation coverage for the fallback's `all(is_incidental)` conjunct: a
/// later play that genuinely ran must survive even though the first,
/// incidental play sits at `entry.plays[0]`, the fallback's own slot.
#[test]
fn a_later_real_play_predicts_as_markable_even_when_the_first_was_incidental() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    let opened = only_entry(&model).plays[0].id.clone();
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(2),
            reading: TempoReading::silent(),
        }),
    );
    let real_play = only_entry(&model).plays[1].id.clone();
    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: start + chrono::Duration::seconds(302),
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert!(!play_would_survive_drop(
        entry,
        play_by_id(entry, &opened),
        &[]
    ));
    assert!(play_would_survive_drop(
        entry,
        play_by_id(entry, &real_play),
        &[]
    ));

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(302),
            next_item_started_at: start + chrono::Duration::seconds(302),
            reading: TempoReading::silent(),
        }),
    );

    let entry = only_entry(&model);
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(
        entry.plays[0].id, real_play,
        "the prediction matched the drop"
    );
}

#[test]
fn prepare_reflection_does_not_advance_or_drop() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    // A stray tap, so drop_incidental_play would have something to drop
    // if PrepareReflection called it: proves the non-drop, not just an
    // entry too short to exercise it.
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id: entry_id.clone(),
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(1),
            reading: TempoReading::silent(),
        }),
    );

    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: start + chrono::Duration::seconds(2),
            reading: TempoReading::silent(),
        }),
    );

    let SessionStatus::Active(active) = &model.session_status else {
        panic!("still active: PrepareReflection is not terminal");
    };
    assert_eq!(active.current_index, 0);
    let entry = session_entries(&model)
        .iter()
        .find(|e| e.id == entry_id)
        .expect("the entry is unchanged");
    assert_eq!(entry.status, EntryStatus::NotAttempted);
    assert_eq!(
        entry.plays.len(),
        2,
        "nothing was dropped early, though the open play is incidental"
    );
    assert_eq!(entry.plays[1].seconds, 1, "the open play's real duration");
}

#[test]
fn moving_off_an_item_keeps_its_only_play_however_short() {
    let (mut model, start) = model_with_active_session(2);
    let entry_id = session_entries(&model)[0].id.clone();
    let opened = session_entries(&model)[0].plays[0].id.clone();

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(2),
            next_item_started_at: start + chrono::Duration::seconds(2),
            reading: TempoReading::silent(),
        }),
    );

    let entry = session_entries(&model)
        .iter()
        .find(|e| e.id == entry_id)
        .expect("the entry is still in the session");
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(entry.plays[0].id, opened);
}

#[test]
fn a_skipped_entry_that_recorded_nothing_keeps_no_play() {
    let (mut model, start) = model_with_variations();

    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem {
            now: start + chrono::Duration::seconds(3),
        }),
    );

    assert!(only_entry(&model).plays.is_empty());
}

#[test]
fn score_summary_is_the_mean_of_the_plays_that_carry_a_mark() {
    let mut entry = SetlistEntry::fixture();
    entry.plays = vec![
        Play {
            score: Some(8),
            ..Play::fixture()
        },
        Play {
            score: Some(5),
            ..Play::fixture()
        },
        Play {
            score: None,
            ..Play::fixture()
        },
    ];

    assert_eq!(entry.score_summary(), Some(7), "13 over 2 rounds to 7");
}

#[test]
fn score_summary_is_none_when_no_play_carries_a_mark() {
    let mut entry = SetlistEntry::fixture();
    entry.plays = vec![Play::fixture()];

    assert_eq!(entry.score_summary(), None);
}

#[test]
fn switch_variation_and_the_play_id_events_round_trip_on_the_bincode_wire() {
    crate::domain::types::assert_round_trips(crate::app::Event::Session(
        SessionEvent::SwitchPlay {
            entry_id: "e1".to_string(),
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: tap_at(),
            reading: TempoReading::silent(),
        },
    ));
    crate::domain::types::assert_round_trips(crate::app::Event::Session(
        SessionEvent::UpdateEntryScore {
            entry_id: "e1".to_string(),
            play_id: "e1-play".to_string(),
            score: Some(7),
        },
    ));
    crate::domain::types::assert_round_trips(crate::app::Event::Session(
        SessionEvent::UpdateEntryTempo {
            entry_id: "e1".to_string(),
            play_id: "e1-play".to_string(),
            tempo: Some(120),
            user_set: true,
            click: None,
        },
    ));
}

// ── Crash-recovery saves (#1997) ───────────────────────────────────

fn recovery_saves(cmd: &mut Command<Effect, Event>) -> Vec<ActiveSession> {
    cmd.effects()
        .filter_map(|e| match e {
            Effect::App(req) => match req.operation {
                AppEffect::SaveSessionInProgress(ref active) => Some(active.clone()),
                _ => None,
            },
            _ => None,
        })
        .collect()
}

fn run(model: &mut Model, event: Event) -> Vec<ActiveSession> {
    let mut cmd = Intrada.update(event, model);
    recovery_saves(&mut cmd)
}

fn assert_saved_what_is_active(saves: &[ActiveSession], model: &Model) {
    let SessionStatus::Active(ref active) = model.session_status else {
        panic!("Expected Active state");
    };
    assert_eq!(saves, std::slice::from_ref(active.as_ref()));
}

#[test]
fn starting_a_session_saves_the_recovery_copy() {
    let mut model = model_with_library();
    update(&mut model, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut model,
        Event::Session(SessionEvent::AddToSetlist {
            item_id: "piece-1".to_string(),
        }),
    );

    let saves = run(
        &mut model,
        Event::Session(SessionEvent::StartSession { now: Utc::now() }),
    );

    assert_saved_what_is_active(&saves, &model);
}

#[test]
fn moving_to_the_next_item_saves_the_recovery_copy() {
    let (mut model, start) = model_with_active_session(2);
    let now = start + chrono::Duration::seconds(30);
    let next_started = now + chrono::Duration::seconds(5);

    let saves = run(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now,
            next_item_started_at: next_started,
            reading: TempoReading::silent(),
        }),
    );

    assert_saved_what_is_active(&saves, &model);
    assert_eq!(saves[0].current_index, 1);
    assert_eq!(saves[0].current_item_started_at, next_started);
    assert_eq!(saves[0].entries[0].status, EntryStatus::Completed);
}

#[test]
fn skipping_an_item_saves_the_recovery_copy() {
    let (mut model, start) = model_with_active_session(2);
    let now = start + chrono::Duration::seconds(2);

    let saves = run(&mut model, Event::Session(SessionEvent::SkipItem { now }));

    assert_saved_what_is_active(&saves, &model);
    assert_eq!(saves[0].current_index, 1);
    assert_eq!(saves[0].current_item_started_at, now);
    assert_eq!(saves[0].entries[0].status, EntryStatus::Skipped);
}

#[test]
fn switching_variation_saves_the_recovery_copy() {
    let (mut model, now) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();

    let saves = run(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: now + chrono::Duration::seconds(20),
            reading: TempoReading::silent(),
        }),
    );

    assert_saved_what_is_active(&saves, &model);
    let open = saves[0].entries[0].open_play().expect("a play is open");
    assert_eq!(open.variation_ids, vec!["v-d".to_string()]);
}

#[test]
fn finishing_a_session_saves_no_recovery_copy() {
    let finishes: [fn(DateTime<Utc>) -> Event; 3] = [
        |now| {
            Event::Session(SessionEvent::NextItem {
                now,
                next_item_started_at: now,
                reading: TempoReading::silent(),
            })
        },
        |now| Event::Session(SessionEvent::SkipItem { now }),
        |now| {
            Event::Session(SessionEvent::EndSessionEarly {
                now,
                reading: TempoReading::silent(),
            })
        },
    ];
    for finish in finishes {
        let (mut model, start) = model_with_active_session(1);
        let saves = run(&mut model, finish(start + chrono::Duration::seconds(30)));
        assert!(saves.is_empty());
        assert!(matches!(model.session_status, SessionStatus::Summary(_)));
    }
}

#[test]
fn stamping_before_the_item_complete_sheet_saves_the_recovery_copy() {
    let (mut model, start) = model_with_active_session(2);

    let saves = run(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: start + chrono::Duration::seconds(40),
            reading: TempoReading::silent(),
        }),
    );

    assert_saved_what_is_active(&saves, &model);
    assert_eq!(play_of(&saves[0].entries[0]).seconds, 40);
}

fn model_past_the_first_of_two_items() -> (Model, String, String) {
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(45);
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );
    let entry_id = session_entries(&model)[0].id.clone();
    let play_id = first_play_id(&model, &entry_id);
    (model, entry_id, play_id)
}

#[test]
fn a_mark_tempo_or_note_written_mid_session_saves_the_recovery_copy() {
    let writes: [fn(String, String) -> Event; 3] = [
        |entry_id, play_id| {
            Event::Session(SessionEvent::UpdateEntryScore {
                entry_id,
                play_id,
                score: Some(4),
            })
        },
        |entry_id, play_id| {
            Event::Session(SessionEvent::UpdateEntryTempo {
                entry_id,
                play_id,
                tempo: Some(96),
                user_set: true,
                click: None,
            })
        },
        |entry_id, _| {
            Event::Session(SessionEvent::UpdateEntryNotes {
                entry_id,
                notes: Some("Left hand rushed".to_string()),
            })
        },
    ];
    for write in writes {
        let (mut model, entry_id, play_id) = model_past_the_first_of_two_items();
        let saves = run(&mut model, write(entry_id, play_id));
        assert_saved_what_is_active(&saves, &model);
    }
    let (mut model, entry_id, play_id) = model_past_the_first_of_two_items();
    let saves = run(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id,
            play_id,
            score: Some(4),
        }),
    );
    assert_eq!(play_of(&saves[0].entries[0]).score, Some(4));
}

#[test]
fn a_mark_written_on_the_summary_saves_no_recovery_copy() {
    let (mut model, start) = model_with_active_session(1);
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(30),
            next_item_started_at: start + chrono::Duration::seconds(30),
            reading: TempoReading::silent(),
        }),
    );
    let entry_id = session_entries(&model)[0].id.clone();
    let play_id = first_play_id(&model, &entry_id);

    let saves = run(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id,
            play_id,
            score: Some(4),
        }),
    );

    assert!(saves.is_empty());
}

#[test]
fn a_refused_mark_saves_no_recovery_copy() {
    let (mut model, entry_id, _) = model_past_the_first_of_two_items();

    let saves = run(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id,
            play_id: "not-a-play".to_string(),
            score: Some(4),
        }),
    );

    assert!(saves.is_empty());
}

#[test]
fn a_stamped_tempo_and_time_survive_a_resume_from_the_item_complete_sheet() {
    let (mut model, start) = model_with_active_session(2);
    let saves = run(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: start + chrono::Duration::seconds(40),
            reading: sounding(88, None),
        }),
    );
    let blob = saves.into_iter().next().expect("the stamp was saved");
    let stamped = play_of(&blob.entries[0]).achieved_tempo;
    assert!(stamped.is_some(), "the click's tempo was stamped");

    let mut resumed = model_with_library();
    let later = start + chrono::Duration::hours(2);
    update(
        &mut resumed,
        Event::Session(SessionEvent::RecoverSession {
            session: blob,
            now: later,
        }),
    );
    update(
        &mut resumed,
        Event::Session(SessionEvent::NextItem {
            now: later,
            next_item_started_at: later,
            reading: TempoReading::silent(),
        }),
    );

    let entry = &session_entries(&resumed)[0];
    assert_eq!(play_of(entry).achieved_tempo, stamped);
    assert_eq!(play_of(entry).seconds, 40, "the gap is not practice");
    assert_eq!(entry.duration_secs, 40);
}

#[test]
fn skipping_the_last_item_drops_the_play_that_recorded_nothing() {
    let (mut model, start) = model_with_active_session(2);
    let t1 = start + chrono::Duration::seconds(30);
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: t1,
            next_item_started_at: t1,
            reading: TempoReading::silent(),
        }),
    );

    update(
        &mut model,
        Event::Session(SessionEvent::SkipItem {
            now: t1 + chrono::Duration::seconds(2),
        }),
    );

    let SessionStatus::Summary(ref summary) = model.session_status else {
        panic!("Expected Summary state");
    };
    let skipped = &summary.entries[1];
    assert_eq!(skipped.status, EntryStatus::Skipped);
    assert_eq!(skipped.duration_secs, 0);
    assert!(skipped.plays.is_empty());
    assert_eq!(summary.entries[0].status, EntryStatus::Completed);
}

#[test]
fn planning_setters_are_refused_outside_building() {
    let setters: [fn(String) -> Event; 2] = [
        |entry_id| {
            Event::Session(SessionEvent::SetEntryIntention {
                entry_id,
                intention: Some("Slow hands".to_string()),
            })
        },
        |entry_id| {
            Event::Session(SessionEvent::SetEntryDuration {
                entry_id,
                duration_secs: Some(600),
            })
        },
    ];
    for setter in setters {
        let (mut model, _) = model_with_active_session(1);
        let before = active_entry(&model, 0).clone();

        update(&mut model, setter(before.id.clone()));

        assert_eq!(
            model.last_error.as_deref(),
            Some("An entry can only be planned while building")
        );
        assert_eq!(active_entry(&model, 0), &before);
    }
}

// --- A history load never overwrites a newer save (#2067) ---

#[test]
fn a_history_load_out_when_a_save_is_acknowledged_is_dropped_and_asked_again() {
    let mut model = model_with_summary();
    update(&mut model, Event::StartApp);
    update(
        &mut model,
        Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
    );
    update(
        &mut model,
        Event::SessionStoreWritten(crate::persistence::PersistenceOutput::Ack),
    );
    assert_eq!(model.sessions.len(), 1);

    let mut landed = Intrada.update(
        Event::SessionsStoreLoaded(crate::persistence::PersistenceOutput::Sessions(vec![])),
        &mut model,
    );
    assert_eq!(
        model.sessions.len(),
        1,
        "the older history must not drop the saved practice"
    );
    assert!(landed
        .effects()
        .any(|e| matches!(e, Effect::Persistence(req)
        if req.operation == crate::persistence::PersistenceOperation::LoadSessions)));
}

#[test]
fn a_history_load_that_brings_back_no_list_is_no_longer_out() {
    use crate::persistence::{PersistenceOperation, PersistenceOutput};
    for (arm, no_list) in [
        ("failed", PersistenceOutput::Failed),
        ("stray ack", PersistenceOutput::Ack),
    ] {
        let mut model = model_with_summary();
        update(&mut model, Event::StartApp);
        update(
            &mut model,
            Event::Session(SessionEvent::SaveSession { now: Utc::now() }),
        );
        update(&mut model, Event::SessionsStoreLoaded(no_list));

        let mut acked = Intrada.update(
            Event::SessionStoreWritten(PersistenceOutput::Ack),
            &mut model,
        );
        assert!(
            acked.effects().any(|e| matches!(e, Effect::Persistence(req)
                if req.operation == PersistenceOperation::LoadSessions)),
            "{arm}"
        );
    }
}

// ── The sheet's draft in the recovery copy (#2137) ─────────────────

fn draft(model: &Model) -> Option<&ReflectionDraft> {
    let SessionStatus::Active(ref active) = model.session_status else {
        panic!("Expected Active state");
    };
    active.reflection.as_ref()
}

fn prepare(model: &mut Model, now: DateTime<Utc>) {
    update(
        model,
        Event::Session(SessionEvent::PrepareReflection {
            now,
            reading: TempoReading::silent(),
        }),
    );
}

fn answers_for(play_id: &str) -> ReflectionAnswers {
    ReflectionAnswers {
        marks: vec![DraftMark {
            play_id: play_id.to_string(),
            score: 7,
        }],
        note: "left hand late in bar 12".to_string(),
        tempos: vec![DraftTempo {
            play_id: play_id.to_string(),
            tempo: 96,
            click: Some(seven_eight_on_group_starts()),
        }],
        ways: Vec::new(),
        notes: vec![DraftNote {
            play_id: play_id.to_string(),
            note: "thumb under".to_string(),
        }],
    }
}

fn write_draft(model: &mut Model, answers: ReflectionAnswers) -> Vec<ActiveSession> {
    run(
        model,
        Event::Session(SessionEvent::UpdateReflectionDraft { answers }),
    )
}

#[test]
fn prepare_reflection_opens_an_empty_draft_and_saves_it() {
    let (mut model, start) = model_with_active_session(2);
    assert!(draft(&model).is_none());
    let at = start + chrono::Duration::seconds(30);
    let reading = TempoReading {
        bpm: 96,
        click_sounding: true,
        click: None,
    };

    let saves = run(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: at,
            reading: reading.clone(),
        }),
    );

    assert_eq!(
        draft(&model),
        Some(&ReflectionDraft {
            now: at,
            reading,
            answers: ReflectionAnswers::default(),
        })
    );
    assert_saved_what_is_active(&saves, &model);
}

#[test]
fn a_second_prepare_reflection_keeps_the_draft_and_the_stamp() {
    let (mut model, start) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    prepare(&mut model, start + chrono::Duration::seconds(30));
    write_draft(&mut model, answers_for(&play_id));

    prepare(&mut model, start + chrono::Duration::seconds(90));

    let kept = draft(&model).expect("the sheet is still open");
    assert_eq!(kept.now, start + chrono::Duration::seconds(30));
    assert_eq!(kept.answers, answers_for(&play_id));
    assert_eq!(
        session_entries(&model)[0].plays[0].seconds,
        30,
        "the sheet's dwell is not practice"
    );
}

fn item_seconds_at_stop(model: &Model) -> i64 {
    let view = Intrada.view(model).active_session.expect("in Active");
    let parse = |s: &str| DateTime::parse_from_rfc3339(s).expect("RFC 3339");
    let stopped = parse(&view.reflection.expect("the sheet is open").stopped_at);
    (stopped - parse(&view.current_item_started_at)).num_seconds()
}

#[test]
fn the_sheet_stops_the_item_clock_at_the_stamp() {
    let (mut model, start) = model_with_active_session(2);

    prepare(&mut model, start + chrono::Duration::seconds(30));

    assert_eq!(item_seconds_at_stop(&model), 30);
}

#[test]
fn a_resumed_sheet_still_stops_the_item_clock_at_the_stamp() {
    let (mut model, start) = model_with_active_session(2);
    prepare(&mut model, start + chrono::Duration::seconds(30));
    let SessionStatus::Active(saved) = model.session_status.clone() else {
        panic!("Expected Active state");
    };
    let mut model = model_with_library();

    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: *saved,
            now: start + chrono::Duration::hours(3),
        }),
    );

    assert_eq!(item_seconds_at_stop(&model), 30);
}

fn elapsed_at_stop(model: &Model) -> u64 {
    let view = Intrada.view(model).active_session.expect("in Active");
    view.reflection.expect("the sheet is open").elapsed_secs
}

#[test]
fn the_sheet_counts_every_play_of_the_item() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(40),
            reading: TempoReading::silent(),
        }),
    );

    prepare(&mut model, start + chrono::Duration::seconds(100));

    assert_eq!(elapsed_at_stop(&model), 100);
}

#[test]
fn a_resumed_sheet_keeps_the_item_time() {
    let (mut model, start) = model_with_active_session(2);
    prepare(&mut model, start + chrono::Duration::seconds(30));
    let SessionStatus::Active(saved) = model.session_status.clone() else {
        panic!("Expected Active state");
    };
    let mut model = model_with_library();

    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: *saved,
            now: start + chrono::Duration::hours(3),
        }),
    );

    assert_eq!(elapsed_at_stop(&model), 30);
}

#[test]
fn update_reflection_draft_replaces_the_answers_and_saves() {
    let (mut model, start) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    prepare(&mut model, start + chrono::Duration::seconds(30));
    write_draft(&mut model, answers_for(&play_id));

    let cleared = ReflectionAnswers {
        note: "better".to_string(),
        ..ReflectionAnswers::default()
    };
    let saves = write_draft(&mut model, cleared.clone());

    assert_eq!(draft(&model).map(|d| &d.answers), Some(&cleared));
    assert_saved_what_is_active(&saves, &model);
    let entry = &session_entries(&model)[0];
    assert!(
        entry.notes.is_none() && entry.plays[0].score.is_none(),
        "a draft writes nothing to the entry; the shell sends it on Next"
    );
}

#[test]
fn a_draft_mark_of_zero_is_kept_as_unmarked() {
    let (mut model, start) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    prepare(&mut model, start + chrono::Duration::seconds(30));

    write_draft(
        &mut model,
        ReflectionAnswers {
            marks: vec![DraftMark { play_id, score: 0 }],
            note: "kept".to_string(),
            ..ReflectionAnswers::default()
        },
    );

    let saved = &draft(&model).expect("the sheet is open").answers;
    assert_eq!((saved.marks.len(), saved.note.as_str()), (0, "kept"));
}

#[test]
fn update_reflection_draft_without_an_open_sheet_is_refused() {
    let (mut model, _) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());

    let saves = write_draft(&mut model, answers_for(&play_id));

    assert!(draft(&model).is_none());
    assert!(saves.is_empty());
}

#[test]
fn update_reflection_draft_is_refused_whole_on_any_bad_answer() {
    let (mut model, start) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    prepare(&mut model, start + chrono::Duration::seconds(30));
    let good = answers_for(&play_id);
    write_draft(&mut model, good.clone());

    let mark = |play_id: &str, score: u8| DraftMark {
        play_id: play_id.to_string(),
        score,
    };
    let tempo = |tempo: u16| DraftTempo {
        play_id: play_id.clone(),
        tempo,
        click: None,
    };
    let cases: Vec<(&str, ReflectionAnswers)> = vec![
        (
            "a mark on an unknown play",
            ReflectionAnswers {
                marks: vec![mark("not-on-this-entry", 5)],
                ..good.clone()
            },
        ),
        (
            "two marks on one play",
            ReflectionAnswers {
                marks: vec![mark(&play_id, 5), mark(&play_id, 6)],
                ..good.clone()
            },
        ),
        (
            "a click that sounds on no beat",
            ReflectionAnswers {
                tempos: vec![DraftTempo {
                    play_id: play_id.clone(),
                    tempo: 96,
                    click: Some(ClickState {
                        sounding: 0,
                        ..seven_eight_on_group_starts()
                    }),
                }],
                ..good.clone()
            },
        ),
        (
            "a mark above the scale",
            ReflectionAnswers {
                marks: vec![mark(&play_id, validation::MAX_SCORE + 1)],
                ..good.clone()
            },
        ),
        (
            "a note past the limit",
            ReflectionAnswers {
                note: "a".repeat(validation::MAX_NOTES + 1),
                ..good.clone()
            },
        ),
        (
            "a tempo past the limit",
            ReflectionAnswers {
                tempos: vec![tempo(validation::MAX_ACHIEVED_TEMPO + 1)],
                ..good.clone()
            },
        ),
        (
            "a tempo on an unknown play",
            ReflectionAnswers {
                tempos: vec![DraftTempo {
                    play_id: "nope".to_string(),
                    tempo: 96,
                    click: None,
                }],
                ..good.clone()
            },
        ),
    ];

    for (case, answers) in cases {
        model.last_error = None;
        let saves = write_draft(&mut model, answers);
        assert_eq!(
            draft(&model).map(|d| &d.answers),
            Some(&good),
            "{case}: the last good draft stands"
        );
        assert!(saves.is_empty(), "{case}: nothing saved");
        assert_eq!(
            model.last_error.as_deref(),
            Some("Couldn't save the reflection."),
            "{case}: refused aloud, so the key sheet stays open (#3004)"
        );
    }
}

#[test]
fn next_item_closes_with_the_drafts_instant_and_drops_it() {
    let (mut model, start) = model_with_active_session(2);
    prepare(&mut model, start + chrono::Duration::seconds(30));

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: start + chrono::Duration::seconds(500),
            next_item_started_at: start + chrono::Duration::seconds(500),
            reading: TempoReading::silent(),
        }),
    );

    assert!(draft(&model).is_none(), "the next item has no sheet open");
    let finished = &session_entries(&model)[0];
    assert_eq!(finished.duration_secs, 30);
    assert_eq!(finished.plays[0].seconds, 30);
}

#[test]
fn a_resumed_sheet_keeps_its_answers_and_records_only_the_stamped_time() {
    let (mut model, start) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    prepare(&mut model, start + chrono::Duration::seconds(30));
    let saved = write_draft(&mut model, answers_for(&play_id))
        .pop()
        .expect("the draft was saved");

    let resumed_at = start + chrono::Duration::hours(3);
    let mut model = model_with_library();
    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: saved,
            now: resumed_at,
        }),
    );

    let reopened = draft(&model).expect("the sheet reopens");
    assert_eq!(reopened.answers, answers_for(&play_id));
    assert_eq!(reopened.now, resumed_at);

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: resumed_at + chrono::Duration::seconds(100),
            next_item_started_at: resumed_at + chrono::Duration::seconds(100),
            reading: TempoReading::silent(),
        }),
    );
    let finished = &session_entries(&model)[0];
    assert_eq!(
        (finished.duration_secs, finished.plays[0].seconds),
        (30, 30),
        "neither the downtime nor the resumed dwell reads as practice"
    );
}

#[test]
fn update_reflection_draft_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::UpdateReflectionDraft {
        answers: answers_for("e1-play"),
    }));
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::UpdateReflectionDraft {
        answers: ReflectionAnswers::default(),
    }));
}

#[test]
fn next_item_with_a_draft_still_takes_the_events_reading() {
    let (mut model, start) = model_with_active_session(2);
    let ended = start + chrono::Duration::seconds(30);
    update(
        &mut model,
        Event::Session(SessionEvent::PrepareReflection {
            now: ended,
            reading: sounding(96, None),
        }),
    );

    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: ended,
            next_item_started_at: ended,
            reading: sounding(120, None),
        }),
    );

    assert_eq!(
        session_entries(&model)[0].plays[0].achieved_tempo,
        Some(120)
    );
}

// ── The sheet's one submit (#2230) ─────────────────────────────────

fn submit(model: &mut Model, at: DateTime<Utc>, answers: ReflectionAnswers) {
    update(
        model,
        Event::Session(SessionEvent::SubmitReflection {
            next_item_started_at: at,
            answers,
        }),
    );
}

fn current_index(model: &Model) -> usize {
    let SessionStatus::Active(ref active) = model.session_status else {
        panic!("Expected Active state");
    };
    active.current_index
}

#[test]
fn submit_reflection_closes_the_item_with_every_answer() {
    let (mut model, start) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    prepare(&mut model, start + chrono::Duration::seconds(30));

    submit(
        &mut model,
        start + chrono::Duration::seconds(500),
        answers_for(&play_id),
    );

    assert_eq!(current_index(&model), 1);
    assert!(draft(&model).is_none());
    assert!(model.last_error.is_none());
    let finished = &session_entries(&model)[0];
    assert_eq!(finished.status, EntryStatus::Completed);
    assert_eq!(finished.duration_secs, 30, "closed at the draft's instant");
    assert_eq!(finished.notes.as_deref(), Some("left hand late in bar 12"));
    assert_eq!(finished.plays[0].score, Some(7));
    assert_eq!(finished.plays[0].note.as_deref(), Some("thumb under"));
    assert_eq!(
        finished.plays[0].achieved_tempo,
        Some(seven_eight_on_group_starts().metre.crotchet_bpm(96))
    );
}

#[test]
fn a_score_carries_between_item_complete_and_session_complete_both_ways() {
    let (mut model, start) = model_with_active_session(1);
    let entry_id = session_entries(&model)[0].id.clone();
    let play_id = first_play_id(&model, &entry_id);
    prepare(&mut model, start + chrono::Duration::seconds(30));

    submit(
        &mut model,
        start + chrono::Duration::seconds(40),
        answers_for(&play_id),
    );

    assert_eq!(
        play_of(&summary_of(&model).entries[0]).score,
        Some(7),
        "the score from item complete is on the summary play"
    );

    update(
        &mut model,
        Event::Session(SessionEvent::UpdateEntryScore {
            entry_id,
            play_id,
            score: Some(4),
        }),
    );

    assert!(model.last_error.is_none());
    assert_eq!(
        play_of(&summary_of(&model).entries[0]).score,
        Some(4),
        "a change on session complete lands on the item's play"
    );
}

#[test]
fn a_refused_note_leaves_the_entry_current() {
    let (mut model, start) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    prepare(&mut model, start + chrono::Duration::seconds(30));
    let errors_before = model.error_seq;

    submit(
        &mut model,
        start + chrono::Duration::seconds(500),
        ReflectionAnswers {
            note: "x".repeat(crate::validation::MAX_NOTES + 1),
            ..answers_for(&play_id)
        },
    );

    assert_eq!(current_index(&model), 0);
    assert!(draft(&model).is_some(), "the sheet stays open");
    assert_eq!(model.error_seq, errors_before + 1);
    assert!(
        model
            .last_error
            .as_deref()
            .is_some_and(|e| e.contains("Notes must not exceed")),
        "the note's own refusal, not a generic one"
    );
    let entry = &session_entries(&model)[0];
    assert_ne!(entry.status, EntryStatus::Completed);
    assert!(entry.notes.is_none() && entry.plays[0].score.is_none());
}

#[test]
fn a_bad_answer_is_refused_before_the_item_closes() {
    let (mut model, start) = model_with_active_session(2);
    prepare(&mut model, start + chrono::Duration::seconds(30));
    let errors_before = model.error_seq;

    submit(
        &mut model,
        start + chrono::Duration::seconds(500),
        answers_for("not-a-play"),
    );

    assert_eq!(current_index(&model), 0);
    assert_eq!(model.error_seq, errors_before + 1);
    assert!(session_entries(&model)[0].notes.is_none());
}

#[test]
fn submit_reflection_without_an_open_sheet_is_refused() {
    let (mut model, start) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    let errors_before = model.error_seq;

    submit(&mut model, start, answers_for(&play_id));

    assert_eq!(current_index(&model), 0);
    assert_eq!(model.error_seq, errors_before + 1);
}

#[test]
fn a_mark_of_zero_reads_as_untouched_and_saves_the_starting_score() {
    let (mut model, start) = model_with_active_session(2);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    prepare(&mut model, start + chrono::Duration::seconds(30));
    let errors_before = model.error_seq;

    submit(
        &mut model,
        start + chrono::Duration::seconds(500),
        ReflectionAnswers {
            marks: vec![DraftMark {
                play_id: play_id.clone(),
                score: 0,
            }],
            ..ReflectionAnswers::default()
        },
    );

    assert_eq!(model.error_seq, errors_before);
    assert_eq!(current_index(&model), 1);
    assert_eq!(
        session_entries(&model)[0].plays[0].score,
        Some(DEFAULT_START_SCORE)
    );
}

#[test]
fn submit_reflection_on_the_last_item_still_writes_the_answers() {
    let (mut model, start) = model_with_active_session(1);
    let play_id = first_play_id(&model, &session_entries(&model)[0].id.clone());
    prepare(&mut model, start + chrono::Duration::seconds(30));

    submit(
        &mut model,
        start + chrono::Duration::seconds(500),
        answers_for(&play_id),
    );

    let finished = &summary_of(&model).entries[0];
    assert_eq!(finished.plays[0].score, Some(7));
    assert_eq!(finished.notes.as_deref(), Some("left hand late in bar 12"));
    assert!(model.last_error.is_none());
}

#[test]
fn a_mark_on_a_play_about_to_be_dropped_is_refused() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(2),
            reading: TempoReading::silent(),
        }),
    );
    let stray = only_entry(&model).plays[1].id.clone();
    prepare(&mut model, start + chrono::Duration::seconds(3));
    let errors_before = model.error_seq;

    submit(
        &mut model,
        start + chrono::Duration::seconds(3),
        ReflectionAnswers {
            marks: vec![DraftMark {
                play_id: stray,
                score: 6,
            }],
            ..ReflectionAnswers::default()
        },
    );

    assert_eq!(model.error_seq, errors_before + 1);
    assert!(draft(&model).is_some(), "the entry is still current");
}

#[test]
fn a_way_changed_on_a_play_about_to_be_dropped_is_let_go() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    let stray = only_entry(&model).plays[0].id.clone();
    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(2),
            reading: TempoReading::silent(),
        }),
    );
    prepare(&mut model, start + chrono::Duration::seconds(300));
    let errors_before = model.error_seq;

    submit(
        &mut model,
        start + chrono::Duration::seconds(300),
        ReflectionAnswers {
            ways: vec![DraftWay {
                play_id: stray,
                key: None,
                variation_ids: vec!["v-c".to_string()],
            }],
            ..ReflectionAnswers::default()
        },
    );

    assert_eq!(
        model.error_seq, errors_before,
        "a closed entry raises nothing"
    );
    assert_eq!(only_entry(&model).plays.len(), 1);
}

#[test]
fn submit_reflection_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::SubmitReflection {
        next_item_started_at: Utc::now(),
        answers: answers_for("e1-play"),
    }));
}

fn summary_of(model: &Model) -> &SummarySession {
    let SessionStatus::Summary(ref summary) = model.session_status else {
        panic!("Expected Summary state");
    };
    summary
}

#[test]
fn a_resumed_sheet_on_the_last_item_ends_the_practice_at_the_resume() {
    let (mut model, start) = model_with_active_session(1);
    prepare(&mut model, start + chrono::Duration::seconds(30));
    let saved = write_draft(&mut model, ReflectionAnswers::default())
        .pop()
        .expect("the draft was saved");

    let resumed_at = start + chrono::Duration::hours(3);
    let mut model = model_with_library();
    update(
        &mut model,
        Event::Session(SessionEvent::RecoverSession {
            session: saved,
            now: resumed_at,
        }),
    );
    update(
        &mut model,
        Event::Session(SessionEvent::NextItem {
            now: resumed_at + chrono::Duration::seconds(100),
            next_item_started_at: resumed_at + chrono::Duration::seconds(100),
            reading: TempoReading::silent(),
        }),
    );

    let summary = summary_of(&model);
    assert_eq!(summary.entries[0].duration_secs, 30);
    assert_eq!(summary.session_ended_at, resumed_at);
}

#[test]
fn ending_early_from_the_sheet_keeps_the_stamped_time() {
    let (mut model, start) = model_with_active_session(2);
    prepare(&mut model, start + chrono::Duration::seconds(30));

    update(
        &mut model,
        Event::Session(SessionEvent::EndSessionEarly {
            now: start + chrono::Duration::seconds(500),
            reading: TempoReading::silent(),
        }),
    );

    let summary = summary_of(&model);
    assert_eq!(summary.entries[0].duration_secs, 30);
    assert_eq!(
        summary.session_ended_at,
        start + chrono::Duration::seconds(30)
    );
}

#[test]
fn switching_variation_with_the_sheet_open_changes_nothing() {
    let (mut model, start) = model_with_variations();
    let entry_id = only_entry(&model).id.clone();
    prepare(&mut model, start + chrono::Duration::seconds(30));
    let before = only_entry(&model).plays.clone();

    update(
        &mut model,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: None,
            variation_ids: vec!["v-d".to_string()],
            now: start + chrono::Duration::seconds(90),
            reading: TempoReading::silent(),
        }),
    );

    assert_eq!(only_entry(&model).plays, before);
}

// ── Session length (#1736) ───────────────────────────────────────

fn prefer_length(model: &mut Model, length_mins: Option<u16>) {
    model.practice_defaults = PracticeDefaults {
        session_length_mins: length_mins,
        ..PracticeDefaults::default()
    };
}

fn today_length(model: &Model) -> Option<u16> {
    match &model.session_status {
        SessionStatus::Building(b) => Some(b.length_mins),
        _ => panic!("expected Building state"),
    }
}

type StartBuild = fn(&mut Model);

fn set_today(model: &mut Model, length_mins: u16) {
    update(
        model,
        Event::Session(SessionEvent::SetSessionLength { length_mins }),
    );
}

#[test]
fn every_way_into_the_builder_starts_at_the_preferred_length() {
    let starts: [(&str, StartBuild); 2] = [
        ("start building", |m| {
            update(m, Event::Session(SessionEvent::StartBuilding))
        }),
        ("practise this", |m| {
            update(
                m,
                Event::Session(SessionEvent::StartBuildingWith {
                    item_id: "piece-P".to_string(),
                }),
            )
        }),
    ];
    for (name, start) in starts {
        for (preferred, expected) in [
            (Some(25), 25),
            (None, crate::validation::DEFAULT_SESSION_LENGTH_MINS),
        ] {
            let mut m = linked_model();
            prefer_length(&mut m, preferred);
            start(&mut m);
            assert_eq!(
                today_length(&m),
                Some(expected),
                "{name} with {preferred:?}"
            );
        }
    }
}

#[test]
fn todays_length_changes_the_build_and_leaves_the_preference_alone() {
    let mut m = model_with_library();
    prefer_length(&mut m, Some(40));
    update(&mut m, Event::Session(SessionEvent::StartBuilding));

    set_today(&mut m, 10);
    assert_eq!(today_length(&m), Some(10));
    assert_eq!(m.practice_defaults.session_length_mins, Some(40));
    assert_eq!(m.last_error, None);
}

#[test]
fn todays_length_out_of_range_is_refused_and_keeps_the_last() {
    for length in [0, 5, 9, 121, 125] {
        let mut m = model_with_library();
        prefer_length(&mut m, Some(30));
        update(&mut m, Event::Session(SessionEvent::StartBuilding));
        set_today(&mut m, length);
        assert_eq!(today_length(&m), Some(30), "length {length}");
        assert!(m.last_error.is_some(), "length {length}");
    }
}

#[test]
fn todays_length_is_refused_outside_building() {
    let mut m = model_with_library();
    set_today(&mut m, 30);
    assert!(matches!(m.session_status, SessionStatus::Idle));
    assert!(m.last_error.is_some());
}

#[test]
fn a_new_preference_leaves_a_build_in_progress_alone() {
    let mut m = model_with_library();
    prefer_length(&mut m, Some(30));
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    update(
        &mut m,
        Event::PracticeDefaults(PracticeDefaultsEvent::Save(PracticeDefaults {
            session_length_mins: Some(60),
            ..PracticeDefaults::default()
        })),
    );
    assert_eq!(today_length(&m), Some(30));
}

#[test]
fn the_builder_view_carries_todays_length() {
    let mut m = model_with_library();
    prefer_length(&mut m, Some(30));
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    let view = |m: &Model| Intrada.view(m).building_setlist.expect("building");

    assert_eq!(view(&m).length_mins, Some(30));

    set_today(&mut m, 45);
    assert_eq!(view(&m).length_mins, Some(45));
}

#[test]
fn set_session_length_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::SetSessionLength {
        length_mins: 45,
    }));
}

// ── Tempo changes, the piece's own score, a retired practice (#2246, #2107) ──

fn tempo_to(model: &mut Model, at: DateTime<Utc>, bpm: u16) {
    update(
        model,
        Event::Session(SessionEvent::TempoChanged {
            now: at,
            reading: sounding(bpm, None),
        }),
    );
}

fn kept_tempos(model: &Model) -> Vec<u16> {
    play_of(active_entry(model, 0))
        .tempo_changes
        .iter()
        .map(|c| c.tempo)
        .collect()
}

/// A stepper climb from 60 to 84 keeps where it rested, not every step.
#[test]
fn a_climb_inside_two_seconds_keeps_one_change() {
    let (mut model, start) = model_with_active_session(1);
    for (i, bpm) in (60..=84).step_by(4).enumerate() {
        tempo_to(
            &mut model,
            start + chrono::Duration::milliseconds(300 * i as i64),
            bpm,
        );
    }

    assert_eq!(kept_tempos(&model), vec![84]);
}

#[test]
fn a_full_list_of_tempo_changes_keeps_no_more() {
    let (mut model, start) = model_with_active_session(1);
    tempo_to(&mut model, start, 40);
    let SessionStatus::Active(ref mut active) = model.session_status else {
        panic!("the practice is active");
    };
    let play = active.entries[0]
        .open_play_mut()
        .expect("a tempo change opens a play");
    play.tempo_changes = (0..crate::validation::MAX_TEMPO_CHANGES)
        .map(|i| TempoChange {
            at: start + chrono::Duration::seconds(i as i64),
            tempo: 40 + (i % 2) as u16,
            click_sounding: true,
        })
        .collect();
    let late = start + chrono::Duration::seconds(10_000);

    tempo_to(&mut model, late, 90);
    assert_eq!(
        kept_tempos(&model).len(),
        crate::validation::MAX_TEMPO_CHANGES
    );
    assert_ne!(kept_tempos(&model).last(), Some(&90));
}

#[test]
fn a_change_two_seconds_on_is_kept_beside_the_last() {
    let (mut model, start) = model_with_active_session(1);
    tempo_to(&mut model, start, 60);
    tempo_to(&mut model, start + chrono::Duration::seconds(2), 72);

    assert_eq!(kept_tempos(&model), vec![60, 72]);
}

#[test]
fn an_unchanged_or_unusable_tempo_keeps_nothing() {
    let (mut model, start) = model_with_active_session(1);
    tempo_to(&mut model, start, 60);
    tempo_to(&mut model, start + chrono::Duration::seconds(5), 60);
    tempo_to(&mut model, start + chrono::Duration::seconds(9), 0);

    assert_eq!(kept_tempos(&model), vec![60]);
    assert!(
        model.last_error.is_none(),
        "an unusable setting says nothing"
    );
}

/// A section or a variation is not the piece (#50 decision 6); a key is.
#[test]
fn the_pieces_own_score_reads_plain_run_throughs_only() {
    let scored = |score: u8, way: PlayWay| Play {
        score: Some(score),
        ..Play::opened(way, tap_at())
    };
    let entry = SetlistEntry {
        plays: vec![
            scored(9, PlayWay::default()),
            scored(
                5,
                PlayWay {
                    key: crate::domain::key::Key::parse("Eb major"),
                    ..PlayWay::default()
                },
            ),
            scored(
                2,
                PlayWay {
                    variation_ids: vec!["v-1".to_string()],
                    ..PlayWay::default()
                },
            ),
        ],
        ..SetlistEntry::fixture()
    };

    assert_eq!(entry.score_summary(), Some(7), "the mean of 9 and 5 only");

    let only_variations = SetlistEntry {
        plays: entry.plays[2..].to_vec(),
        ..SetlistEntry::fixture()
    };
    assert_eq!(only_variations.score_summary(), None);
}

#[test]
fn a_retired_practice_is_named_as_a_notice_not_an_error() {
    let mut model = model_with_library();

    update(
        &mut model,
        Event::Session(SessionEvent::RetiredSessionFound),
    );

    assert_eq!(
        model.last_notice.as_deref(),
        Some("A practice left open before the update couldn't be picked up again.")
    );
    assert!(model.last_error.is_none());
    assert!(matches!(model.session_status, SessionStatus::Idle));
}

/// Loading a routine or the week into a session is a copy (#2582): the plan
/// comes across whole and nothing about how it went does.
#[test]
fn an_entry_from_a_plan_carries_the_plan_and_nothing_played() {
    let plan = pinned_active_session().entries[0].plan.clone();
    let entry = SetlistEntry::from_plan("e9".to_string(), 3, "Clair de Lune", plan.clone());
    assert_eq!(
        entry,
        SetlistEntry {
            id: "e9".to_string(),
            plan,
            item_title: "Clair de Lune".to_string(),
            position: 3,
            duration_secs: 0,
            status: EntryStatus::NotAttempted,
            notes: None,
            plays: Vec::new(),
        }
    );
}
// ── The plan from time on Practice (#3007) ────────────────────────

/// Three starred items at the starting 10 usual minutes each, so 20
/// minutes fits two and 30 fits all three.
fn planned_model() -> Model {
    let mut m = model_with_library();
    for item in m.items.iter_mut() {
        item.priority = true;
    }
    m
}

fn set_plan_length(model: &mut Model, length_mins: u16) {
    update(
        model,
        Event::Session(SessionEvent::SetPlanLength { length_mins }),
    );
}

fn plan_of(model: &Model) -> crate::plan::PlanView {
    Intrada.view(model).suggested_plan.expect("a plan")
}

fn plan_ids(model: &Model) -> Vec<String> {
    plan_of(model)
        .played_rows()
        .map(|r| r.item_id.clone())
        .collect()
}

#[test]
fn the_sample_library_fills_most_of_a_thirty_minute_plan() {
    let mut m = Model::default();
    update(&mut m, Event::LoadSampleData);
    set_plan_length(&mut m, 30);

    let plan = plan_of(&m);
    assert!(plan.total_mins >= 20, "{plan:?}");
    assert!(plan.total_mins <= 30, "{plan:?}");
}

#[test]
fn the_plan_starts_at_the_preferred_length() {
    let mut m = planned_model();
    m.practice_defaults.session_length_mins = Some(20);

    let plan = plan_of(&m);
    assert_eq!(plan.length_mins, 20);
    assert_eq!(plan.rows.len(), 2);
    assert!(plan.total_mins <= 20);
}

#[test]
fn with_no_preference_the_plan_takes_the_default_length() {
    let m = planned_model();
    assert_eq!(
        plan_of(&m).length_mins,
        crate::validation::DEFAULT_SESSION_LENGTH_MINS
    );
}

#[test]
fn a_new_length_rebuilds_the_plan() {
    let mut m = planned_model();
    set_plan_length(&mut m, 20);
    assert_eq!(plan_ids(&m).len(), 2);

    set_plan_length(&mut m, 30);
    assert_eq!(plan_of(&m).length_mins, 30);
    assert_eq!(plan_ids(&m).len(), 3);
}

#[test]
fn a_typed_length_keeps_its_minutes() {
    let mut m = planned_model();
    set_plan_length(&mut m, 23);
    assert_eq!(plan_of(&m).length_mins, 23);
    assert_eq!(m.plan_length_mins, Some(23));
}

#[test]
fn a_typed_length_outside_the_range_meets_it() {
    let mut m = planned_model();
    set_plan_length(&mut m, 500);
    assert_eq!(
        plan_of(&m).length_mins,
        crate::validation::MAX_SESSION_LENGTH_MINS
    );
}

#[test]
fn the_plan_length_is_never_saved() {
    let mut m = planned_model();
    let _ = Intrada.update(
        Event::Session(SessionEvent::SetPlanLength { length_mins: 20 }),
        &mut m,
    );
    let mut cmd = Intrada.update(
        Event::Session(SessionEvent::SetPlanLength { length_mins: 25 }),
        &mut m,
    );
    assert!(cmd.effects().all(|e| matches!(e, Effect::Render(_))));
    assert_eq!(m.practice_defaults.session_length_mins, None);
}

#[test]
fn the_plan_shows_only_while_idle() {
    let mut m = planned_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    assert_eq!(Intrada.view(&m).suggested_plan, None);
}

#[test]
fn an_empty_library_has_no_plan() {
    let m = Model::default();
    assert_eq!(Intrada.view(&m).suggested_plan, None);
}

#[test]
fn start_plays_the_plan_at_each_row_s_minutes() {
    let mut m = planned_model();
    set_plan_length(&mut m, 20);
    let plan = plan_of(&m);

    let saves = run(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now: Utc::now() }),
    );

    let played: Vec<(String, Option<u32>)> = session_entries(&m)
        .iter()
        .map(|e| (e.plan.item_id.clone(), e.plan.duration_secs))
        .collect();
    let expected: Vec<(String, Option<u32>)> = plan
        .played_rows()
        .map(|r| (r.item_id.clone(), Some(r.minutes * 60)))
        .collect();
    assert_eq!(played, expected);
    let SessionStatus::Active(ref active) = m.session_status else {
        panic!("expected Active");
    };
    assert_eq!(active.length_mins, Some(20));
    assert_saved_what_is_active(&saves, &m);
    assert_eq!(m.last_error, None);
}

#[test]
fn a_planned_start_fits_the_rows_to_the_length_the_clock_counts() {
    let mut m = planned_model();
    set_plan_length(&mut m, 25);
    assert_ne!(plan_of(&m).total_mins, 25);

    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now: Utc::now() }),
    );

    let SessionStatus::Active(ref active) = m.session_status else {
        panic!("expected Active");
    };
    let played: u32 = active
        .entries
        .iter()
        .filter_map(|e| e.plan.duration_secs)
        .sum();
    assert_eq!(played, 25 * 60);
    assert_eq!(active.length_mins, Some(25));
}

#[test]
fn a_planned_start_leaves_todays_minutes_set_by_hand() {
    let mut m = planned_model();
    let now = Utc::now();
    set_plan_length(&mut m, 40);
    let first = plan_ids(&m)[0].clone();
    update(
        &mut m,
        Event::Session(SessionEvent::SetTodaysMinutes {
            item_id: first.clone(),
            minutes: 5,
            now,
        }),
    );
    assert!(plan_of(&m).total_mins < 40);

    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now }),
    );
    assert_eq!(active_secs(&m, &first), Some(300));
    let played: u32 = session_entries(&m)
        .iter()
        .filter_map(|e| e.plan.duration_secs)
        .sum();
    assert_eq!(played, 40 * 60, "the other rows take up the rest");
}

#[test]
fn edit_seeds_the_builder_with_the_plan() {
    let mut m = planned_model();
    set_plan_length(&mut m, 20);
    let planned = plan_ids(&m);

    update(
        &mut m,
        Event::Session(SessionEvent::EditPlannedSession { now: Utc::now() }),
    );

    assert_eq!(ids(&m), planned);
    assert!(building_entries(&m)
        .iter()
        .all(|e| e.plan.duration_secs == Some(600) && e.plan.group_id.is_none()));
    let SessionStatus::Building(ref building) = m.session_status else {
        panic!("expected Building");
    };
    assert_eq!(building.length_mins, 20);
}

#[test]
fn a_length_change_in_the_builder_keeps_the_planned_entries() {
    let mut m = planned_model();
    set_plan_length(&mut m, 20);
    update(
        &mut m,
        Event::Session(SessionEvent::EditPlannedSession { now: Utc::now() }),
    );
    let seeded = ids(&m);

    update(
        &mut m,
        Event::Session(SessionEvent::SetSessionLength { length_mins: 30 }),
    );

    assert_eq!(ids(&m), seeded);
    assert_eq!(m.last_error, None);
}

#[test]
fn a_typed_length_steps_on_by_whole_minutes_in_the_builder() {
    let mut m = planned_model();
    set_plan_length(&mut m, 23);
    update(
        &mut m,
        Event::Session(SessionEvent::EditPlannedSession { now: Utc::now() }),
    );

    for length in [28, 18] {
        set_today(&mut m, length);
        assert_eq!(m.last_error, None, "{length} minutes");
        assert_eq!(today_length(&m), Some(length));
    }
    set_today(&mut m, 121);
    assert!(m.last_error.is_some());
    assert_eq!(today_length(&m), Some(18));
}

#[test]
fn a_planned_start_is_refused_while_a_practice_is_in_progress() {
    let mut m = planned_model();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    add(&mut m, "exercise-1");

    for event in [
        SessionEvent::StartPlannedSession { now: Utc::now() },
        SessionEvent::EditPlannedSession { now: Utc::now() },
    ] {
        update(&mut m, Event::Session(event));
        assert_eq!(
            m.last_error.as_deref(),
            Some("A practice is already in progress")
        );
        assert_eq!(ids(&m), ["exercise-1"]);
    }
}

#[test]
fn a_planned_start_with_an_empty_library_stays_idle() {
    let mut m = Model::default();
    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now: Utc::now() }),
    );
    assert!(matches!(m.session_status, SessionStatus::Idle));
    assert_eq!(m.last_error, None);
}

/// The caller has already sent one event, so the first update's library and weeks sections are not counted.
fn effect_kinds(model: &mut Model, event: SessionEvent) -> Vec<&'static str> {
    set_plan_length(model, 30);
    let mut cmd = Intrada.update(Event::Session(event), model);
    let mut kinds: Vec<&'static str> = cmd
        .effects()
        .map(|e| match e {
            Effect::Render(_) => "render",
            Effect::App(req) if matches!(req.operation, AppEffect::SaveSessionInProgress(_)) => {
                "save in progress"
            }
            _ => "other",
        })
        .collect();
    kinds.sort_unstable();
    kinds
}

#[test]
fn editing_the_plan_only_renders() {
    let mut m = planned_model();
    let kinds = effect_kinds(&mut m, SessionEvent::EditPlannedSession { now: Utc::now() });
    assert_eq!(kinds, ["render"]);
}

#[test]
fn starting_the_plan_renders_and_saves_the_recovery_copy_only() {
    let mut m = planned_model();
    let kinds = effect_kinds(
        &mut m,
        SessionEvent::StartPlannedSession { now: Utc::now() },
    );
    assert_eq!(kinds, ["render", "save in progress"]);
}

#[test]
fn starting_the_plan_of_an_empty_library_only_renders() {
    let mut m = Model::default();
    let kinds = effect_kinds(
        &mut m,
        SessionEvent::StartPlannedSession { now: Utc::now() },
    );
    assert_eq!(kinds, ["render"]);
}

#[test]
fn the_plan_events_round_trip_on_ffi_bincode_wire() {
    for event in [
        SessionEvent::SetPlanLength { length_mins: 23 },
        SessionEvent::StartPlannedSession { now: Utc::now() },
        SessionEvent::EditPlannedSession { now: Utc::now() },
    ] {
        crate::domain::types::assert_round_trips(Event::Session(event));
    }
}

#[test]
fn the_view_with_a_plan_round_trips_on_ffi_bincode_wire() {
    let view = Intrada.view(&planned_model());
    assert!(view.suggested_plan.is_some());
    crate::domain::types::assert_round_trips(view);
}

// --- Today's keys (#3008) ---

fn key(name: &str) -> crate::domain::key::Key {
    crate::domain::key::Key::parse(name).expect("a key")
}

/// Only scales, keeping C, G and D major, none played, so the suggestion
/// is the item's own order.
fn scales_model() -> Model {
    let mut m = model_with_library();
    let mut scales = m.items[0].clone();
    scales.id = "scales".to_string();
    scales.title = "Scales".to_string();
    scales.kind = ItemKind::Exercise;
    scales.keys = vec![key("C major"), key("G major"), key("D major")];
    m.items = vec![scales].into();
    m
}

fn tick(model: &mut Model, item_id: &str, names: &[&str], now: DateTime<Utc>) {
    update(
        model,
        Event::Session(SessionEvent::SetTodaysKeys {
            item_id: item_id.to_string(),
            keys: names.iter().map(|n| key(n)).collect(),
            now,
        }),
    );
}

fn todays_labels(model: &Model, now: DateTime<Utc>) -> Vec<String> {
    crate::view::build_view_at(model, now)
        .suggested_plan
        .expect("a plan")
        .played_rows()
        .flat_map(|r| r.keys.iter().filter(|k| k.ticked))
        .map(|k| k.label.clone())
        .collect()
}

#[test]
fn a_tick_changes_today_s_labels() {
    let mut m = scales_model();
    let now = Utc::now();
    let before = todays_labels(&m, now);

    tick(&mut m, "scales", &["D major"], now);

    assert_ne!(before, ["D major"]);
    assert_eq!(todays_labels(&m, now), ["D major"]);
    assert_eq!(m.last_error, None);
}

#[test]
fn start_opens_on_the_first_ticked_key() {
    let mut m = scales_model();
    let now = Utc::now();
    tick(&mut m, "scales", &["D major", "G major"], now);

    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now }),
    );

    assert_eq!(session_entries(&m)[0].plan.key, Some(key("G major")));
    assert_eq!(m.todays_keys, crate::plan::TodaysKeys::default());
}

fn scales_needing_g_major(now: DateTime<Utc>) -> Model {
    let mut m = scales_model();
    let play = |name: &str, score: u8, days: i64| {
        let at = now - chrono::Duration::days(days);
        let mut entry = SetlistEntry::fixture();
        entry.plan.item_id = "scales".to_string();
        entry.status = EntryStatus::Completed;
        entry.plays = vec![Play {
            key: Some(key(name)),
            score: Some(score),
            started_at: at,
            seconds: 300,
            ..Play::fixture()
        }];
        PracticeSession {
            entries: vec![entry],
            started_at: at,
            completed_at: at,
            ..PracticeSession::fixture(&format!("played-{name}"))
        }
    };
    m.sessions = vec![
        play("C major", 9, 1),
        play("G major", 3, 14),
        play("D major", 9, 1),
    ]
    .into();
    m.practice_summaries = crate::view::library::build_practice_summaries(&m.sessions).into();
    m
}

#[test]
fn start_with_no_ticks_opens_on_the_first_suggested_key() {
    let now = Utc::now();
    let mut m = scales_needing_g_major(now);
    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now }),
    );

    assert_eq!(session_entries(&m)[0].plan.key, Some(key("G major")));
}

#[test]
fn an_item_with_history_offers_no_last_time_and_still_orders_weakest_first() {
    let now = Utc::now();
    let mut m = scales_needing_g_major(now);
    for session in m.sessions.iter_mut() {
        for entry in session.entries.iter_mut() {
            for play in entry.plays.iter_mut() {
                play.variation_ids = vec!["remembered-variation".to_string()];
            }
        }
    }
    assert_eq!(todays_labels(&m, now)[0], "G major");

    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now }),
    );

    let plan = &session_entries(&m)[0].plan;
    assert_eq!(plan.key, Some(key("G major")));
    assert!(plan.variation_ids.is_empty());
}

#[test]
fn today_s_ticks_clear_on_a_new_day() {
    let now = Utc::now();
    let mut m = scales_needing_g_major(now);
    let tomorrow = now + chrono::Duration::days(1);
    let suggestion = todays_labels(&m, tomorrow);
    tick(&mut m, "scales", &["D major"], now);

    assert_eq!(todays_labels(&m, tomorrow), suggestion);
    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now: tomorrow }),
    );
    assert_eq!(session_entries(&m)[0].plan.key, Some(key("G major")));
}

#[test]
fn today_s_ticks_follow_the_local_day_not_the_utc_one() {
    let mut m = scales_model();
    m.utc_offset_minutes = 600;
    let evening_utc = "2026-11-26T15:00:00Z"
        .parse::<DateTime<Utc>>()
        .expect("a time");
    let same_local_day = "2026-11-27T13:00:00Z"
        .parse::<DateTime<Utc>>()
        .expect("a time");
    let next_local_day = "2026-11-27T14:30:00Z"
        .parse::<DateTime<Utc>>()
        .expect("a time");
    let suggestion = todays_labels(&m, next_local_day);
    assert_ne!(suggestion, ["D major"]);
    tick(&mut m, "scales", &["D major"], evening_utc);

    assert_eq!(todays_labels(&m, same_local_day), ["D major"]);
    assert_eq!(todays_labels(&m, next_local_day), suggestion);
}

#[test]
fn a_start_from_the_changed_plan_clears_today_s_ticks() {
    let mut m = scales_model();
    let now = Utc::now();
    tick(&mut m, "scales", &["D major"], now);

    update(
        &mut m,
        Event::Session(SessionEvent::EditPlannedSession { now }),
    );
    update(&mut m, Event::Session(SessionEvent::StartSession { now }));

    assert!(matches!(m.session_status, SessionStatus::Active(_)));
    assert_eq!(m.todays_keys, crate::plan::TodaysKeys::default());
}

#[test]
fn cancelling_the_changed_plan_keeps_today_s_ticks() {
    let mut m = scales_model();
    let now = Utc::now();
    tick(&mut m, "scales", &["D major"], now);

    update(
        &mut m,
        Event::Session(SessionEvent::EditPlannedSession { now }),
    );
    update(&mut m, Event::Session(SessionEvent::CancelBuilding));

    assert_eq!(todays_labels(&m, now), ["D major"]);
}

#[test]
fn ticking_only_keys_the_item_does_not_keep_brings_back_the_suggestion() {
    let mut m = scales_model();
    let now = Utc::now();
    let suggestion = todays_labels(&m, now);
    tick(&mut m, "scales", &["D major"], now);

    tick(&mut m, "scales", &["B major"], now);

    assert_eq!(todays_labels(&m, now), suggestion);
}

#[test]
fn ticking_an_item_not_in_the_library_is_refused() {
    let mut m = scales_model();
    tick(&mut m, "gone", &["C major"], Utc::now());

    assert!(m.last_error.is_some());
    assert_eq!(m.todays_keys, crate::plan::TodaysKeys::default());
}

#[test]
fn set_todays_keys_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::SetTodaysKeys {
        item_id: "scales".to_string(),
        keys: vec![key("F# minor"), key("Bb major")],
        now: Utc::now(),
    }));
}

// --- Today's minutes (#3089) ---

fn set_minutes(model: &mut Model, item_id: &str, minutes: u32, now: DateTime<Utc>) {
    update(
        model,
        Event::Session(SessionEvent::SetTodaysMinutes {
            item_id: item_id.to_string(),
            minutes,
            now,
        }),
    );
}

fn plan_minutes(model: &Model, now: DateTime<Utc>) -> (Vec<u32>, u32) {
    let plan = crate::view::build_view_at(model, now)
        .suggested_plan
        .expect("a plan");
    (
        plan.played_rows().map(|r| r.minutes).collect(),
        plan.total_mins,
    )
}

#[test]
fn set_minutes_changes_the_row_and_leaves_the_usual_time() {
    let mut m = scales_model();
    let now = Utc::now();
    let usual = m.items[0].clone();
    let (before, _) = plan_minutes(&m, now);

    set_minutes(&mut m, "scales", before[0] + 3, now);

    assert_eq!(plan_minutes(&m, now).0, [before[0] + 3]);
    assert_eq!(m.items[0], usual);
    assert_eq!(m.last_error, None);
}

#[test]
fn set_minutes_clamps_to_one_and_to_the_planned_maximum() {
    let mut m = scales_model();
    let now = Utc::now();

    set_minutes(&mut m, "scales", 0, now);
    assert_eq!(plan_minutes(&m, now).0, [1]);

    set_minutes(&mut m, "scales", 10_000, now);
    assert_eq!(plan_minutes(&m, now).0, [60]);
}

#[test]
fn a_planned_start_uses_the_set_minutes_then_clears_them() {
    let mut m = scales_model();
    let now = Utc::now();
    set_plan_length(&mut m, 17);
    set_minutes(&mut m, "scales", 17, now);

    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now }),
    );

    assert_eq!(session_entries(&m)[0].plan.duration_secs, Some(17 * 60));
    assert_eq!(m.todays_minutes, crate::plan::TodaysMinutes::default());
}

#[test]
fn ticked_keys_and_changed_minutes_both_reach_the_started_session() {
    let mut m = scales_model();
    let now = Utc::now();
    set_plan_length(&mut m, 17);
    tick(&mut m, "scales", &["D major", "G major"], now);
    set_minutes(&mut m, "scales", 17, now);

    assert_eq!(todays_labels(&m, now), ["G major", "D major"]);
    assert_eq!(plan_minutes(&m, now).0, [17]);

    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now }),
    );

    let first = &session_entries(&m)[0];
    assert_eq!(first.plan.key, Some(key("G major")));
    assert_eq!(first.plan.duration_secs, Some(17 * 60));
    assert_eq!(m.todays_keys, crate::plan::TodaysKeys::default());
    assert_eq!(m.todays_minutes, crate::plan::TodaysMinutes::default());
}

#[test]
fn set_minutes_do_not_carry_to_the_next_day() {
    let mut m = scales_model();
    let now = Utc::now();
    let (usual, _) = plan_minutes(&m, now);
    set_minutes(&mut m, "scales", 17, now);

    let tomorrow = now + chrono::Duration::days(1);

    assert_eq!(plan_minutes(&m, tomorrow).0, usual);
}

#[test]
fn setting_minutes_for_an_item_not_in_the_library_is_refused() {
    let mut m = scales_model();
    set_minutes(&mut m, "gone", 5, Utc::now());

    assert!(m.last_error.is_some());
    assert_eq!(m.todays_minutes, crate::plan::TodaysMinutes::default());
}

#[test]
fn set_todays_minutes_round_trips_on_ffi_bincode_wire() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::SetTodaysMinutes {
        item_id: "scales".to_string(),
        minutes: 12,
        now: Utc::now(),
    }));
}

// --- Even key shares (#3010) ---

fn scales_started(names: &[&str], now: DateTime<Utc>) -> Model {
    let mut m = scales_model();
    tick(&mut m, "scales", names, now);
    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now }),
    );
    if let SessionStatus::Active(active) = &mut m.session_status {
        active.entries[0].plan.duration_secs = Some(540);
    }
    m
}

fn switch_key(m: &mut Model, name: &str, now: DateTime<Utc>) {
    let entry_id = session_entries(m)[0].id.clone();
    update(
        m,
        Event::Session(SessionEvent::SwitchPlay {
            entry_id,
            key: Some(key(name)),
            variation_ids: Vec::new(),
            now,
            reading: TempoReading::silent(),
        }),
    );
}

#[test]
fn start_carries_every_ticked_key_in_order() {
    let now = Utc::now();
    let m = scales_started(&["D major", "C major", "G major"], now);
    assert_eq!(
        session_entries(&m)[0].plan.keys,
        vec![key("C major"), key("G major"), key("D major")]
    );
}

#[test]
fn an_item_with_no_keys_carries_none() {
    let mut m = model_with_library();
    let now = Utc::now();
    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now }),
    );
    assert!(!session_entries(&m).is_empty());
    assert!(session_entries(&m).iter().all(|e| e.plan.keys.is_empty()));
}

#[test]
fn the_player_splits_the_item_between_today_s_keys() {
    let now = Utc::now();
    let m = scales_started(&["C major", "G major", "D major"], now);
    let view = Intrada.view(&m).active_session.expect("active view");

    assert_eq!(
        view.key_shares
            .iter()
            .map(|s| (s.label.as_str(), s.share_secs))
            .collect::<Vec<_>>(),
        vec![("C major", 180), ("G major", 180), ("D major", 180)]
    );
    assert_eq!(view.key_count_label.as_deref(), Some("Key 1 of 3"));
    assert_eq!(view.key_started_at, Some(now.to_rfc3339()));
    assert_eq!(view.next_key_share, Some(1));
}

#[test]
fn moving_to_the_next_key_records_the_time_on_the_one_before() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    let later = now + chrono::Duration::seconds(200);
    switch_key(&mut m, "G major", later);
    let view = Intrada.view(&m).active_session.expect("active view");

    assert_eq!(view.key_shares[0].played_secs, 200);
    assert!(view.key_shares[1].current);
    assert_eq!(view.key_count_label.as_deref(), Some("Key 2 of 3"));
    assert_eq!(view.key_started_at, Some(later.to_rfc3339()));
    assert_eq!(view.next_key_share, Some(2));
}

#[test]
fn a_finished_session_records_the_overrun_against_the_key_that_ran_over() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    switch_key(&mut m, "G major", now + chrono::Duration::seconds(250));
    update(
        &mut m,
        Event::Session(SessionEvent::SkipItem {
            now: now + chrono::Duration::seconds(300),
        }),
    );

    let plays = &session_entries(&m)[0].plays;
    assert_eq!(
        plays.iter().map(|p| (p.key, p.seconds)).collect::<Vec<_>>(),
        vec![(Some(key("C major")), 250), (Some(key("G major")), 50)],
        "C ran 70 seconds past its 180 second share and G is not charged for it"
    );
}

#[test]
fn going_back_to_a_key_starts_its_clock_from_its_earlier_time() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    switch_key(&mut m, "G major", now + chrono::Duration::seconds(100));
    let back = now + chrono::Duration::seconds(150);
    switch_key(&mut m, "C major", back);
    let view = Intrada.view(&m).active_session.expect("active view");

    assert_eq!(key_ring_secs(&view, back), 100);
    assert_eq!(view.next_key_share, Some(1));
}

#[test]
fn go_back_after_next_key_returns_to_the_key_before() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    switch_key(&mut m, "G major", now + chrono::Duration::seconds(100));
    let back = now + chrono::Duration::seconds(104);
    assert!(
        Intrada
            .view(&m)
            .active_session
            .expect("active view")
            .can_go_back
    );

    go_back(&mut m, back);

    let view = Intrada.view(&m).active_session.expect("active view");
    assert!(view.key_shares[0].current);
    assert_eq!(
        key_ring_secs(&view, back),
        100,
        "the key's timer carries on from where it stopped"
    );
    assert_eq!(
        session_entries(&m)[0]
            .plays
            .iter()
            .map(|p| (p.key, p.seconds))
            .collect::<Vec<_>>(),
        vec![
            (Some(key("C major")), 100),
            (Some(key("G major")), 4),
            (Some(key("C major")), 0)
        ],
        "the few seconds in G stay on G"
    );
    assert!(
        !view.can_go_back,
        "the first key of the only item has nothing before it"
    );
}

// Summed as the shell's key ring sums it, KeyShareClock.currentSecs.
fn key_ring_secs(view: &crate::ActiveSessionView, at: DateTime<Utc>) -> i64 {
    let played = view
        .key_shares
        .iter()
        .find(|s| s.current)
        .map_or(0, |s| i64::try_from(s.played_secs).unwrap_or(i64::MAX));
    let anchor = view
        .key_started_at
        .as_deref()
        .and_then(|s| DateTime::parse_from_rfc3339(s).ok())
        .expect("a key anchor");
    played
        + at.signed_duration_since(anchor.with_timezone(&Utc))
            .num_seconds()
}

#[test]
fn the_key_ring_carries_on_from_its_earlier_time_after_go_back() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    switch_key(&mut m, "G major", now + chrono::Duration::seconds(21));
    let back = now + chrono::Duration::seconds(30);
    go_back(&mut m, back);
    let view = Intrada.view(&m).active_session.expect("active view");

    assert_eq!(key_ring_secs(&view, back), 21);
    assert_eq!(
        key_ring_secs(&view, back + chrono::Duration::seconds(6)),
        27
    );
}

fn g_then_back_to_c(now: DateTime<Utc>) -> Model {
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    switch_key(&mut m, "G major", now + chrono::Duration::seconds(100));
    go_back(&mut m, now + chrono::Duration::seconds(104));
    m
}

fn kept_record(entry: &SetlistEntry) -> Vec<(Option<crate::domain::key::Key>, u64)> {
    entry.plays.iter().map(|p| (p.key, p.seconds)).collect()
}

#[test]
fn a_key_gone_back_from_keeps_its_few_seconds_when_ending_early() {
    let now = Utc::now();
    let mut m = g_then_back_to_c(now);

    update(
        &mut m,
        Event::Session(SessionEvent::EndSessionEarly {
            now: now + chrono::Duration::seconds(160),
            reading: TempoReading::silent(),
        }),
    );

    let entry = &session_entries(&m)[0];
    assert_eq!(
        kept_record(entry),
        vec![
            (Some(key("C major")), 100),
            (Some(key("G major")), 4),
            (Some(key("C major")), 56)
        ]
    );
    assert_eq!(entry.duration_secs, 160, "the total and the plays agree");
}

#[test]
fn a_key_gone_back_from_gets_a_row_on_the_sheet_and_is_kept() {
    let now = Utc::now();
    let mut m = g_then_back_to_c(now);
    let done = now + chrono::Duration::seconds(160);
    update(
        &mut m,
        Event::Session(SessionEvent::PrepareReflection {
            now: done,
            reading: TempoReading::silent(),
        }),
    );
    let rows = Intrada
        .view(&m)
        .active_session
        .and_then(|v| v.reflection)
        .expect("the sheet")
        .tempos
        .len();
    assert_eq!(rows, 3);

    update(
        &mut m,
        Event::Session(SessionEvent::SubmitReflection {
            next_item_started_at: done,
            answers: ReflectionAnswers::default(),
        }),
    );

    let entry = &session_entries(&m)[0];
    assert_eq!(kept_record(entry)[1], (Some(key("G major")), 4));
    assert_eq!(entry.duration_secs, 160);
}

#[test]
fn a_stray_tap_on_the_picker_is_still_dropped() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    switch_key(&mut m, "G major", now + chrono::Duration::seconds(100));
    switch_key(&mut m, "C major", now + chrono::Duration::seconds(104));

    update(
        &mut m,
        Event::Session(SessionEvent::EndSessionEarly {
            now: now + chrono::Duration::seconds(160),
            reading: TempoReading::silent(),
        }),
    );

    assert_eq!(
        kept_record(&session_entries(&m)[0]),
        vec![(Some(key("C major")), 100), (Some(key("C major")), 56)]
    );
}

#[test]
fn going_back_a_key_on_a_full_item_is_refused_and_not_offered() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    for i in 1..crate::validation::MAX_PLAYS_PER_ENTRY {
        let name = if i % 2 == 1 { "G major" } else { "C major" };
        switch_key(&mut m, name, now + chrono::Duration::seconds(10 * i as i64));
    }
    assert_eq!(
        session_entries(&m)[0].plays.len(),
        crate::validation::MAX_PLAYS_PER_ENTRY
    );
    assert!(!model_can_go_back(&m));
    let before = session_entries(&m).to_vec();

    go_back(&mut m, now + chrono::Duration::seconds(1000));

    assert!(m
        .last_error
        .as_deref()
        .is_some_and(|e| e.contains("at most")));
    assert_eq!(session_entries(&m), before.as_slice());
}

fn model_can_go_back(m: &Model) -> bool {
    Intrada
        .view(m)
        .active_session
        .expect("active view")
        .can_go_back
}

#[test]
fn one_key_shows_the_player_as_before() {
    let now = Utc::now();
    let m = scales_started(&["G major"], now);
    let view = Intrada.view(&m).active_session.expect("active view");
    assert!(view.key_shares.is_empty());
    assert_eq!(view.key_count_label, None);
    assert_eq!(view.key_started_at, None);
    assert_eq!(view.next_key_share, None);
}

#[test]
fn today_s_keys_stay_out_of_a_synced_session_but_ride_the_wire() {
    let mut plan = PlannedItem::new("scales", ItemKind::Exercise);
    plan.keys = vec![key("C major"), key("G major")];

    let json = serde_json::to_value(&plan).expect("encodes");
    assert!(json.get("keys").is_none(), "{json}");
    let back: PlannedItem = serde_json::from_value(json).expect("decodes");
    assert!(back.keys.is_empty());

    crate::domain::types::assert_round_trips(plan);
}

fn active_now(m: &Model) -> &ActiveSession {
    let SessionStatus::Active(active) = &m.session_status else {
        panic!("expected Active");
    };
    active
}

#[test]
fn the_finish_sheet_counts_the_last_key_s_play() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    switch_key(&mut m, "G major", now + chrono::Duration::seconds(200));
    update(
        &mut m,
        Event::Session(SessionEvent::PrepareReflection {
            now: now + chrono::Duration::seconds(260),
            reading: TempoReading::silent(),
        }),
    );
    let view = Intrada.view(&m).active_session.expect("active view");

    assert!(view.key_shares[1].current);
    assert_eq!(view.key_shares[1].played_secs, 60);
    assert_eq!(view.key_shares[0].played_secs, 200);
}

#[test]
fn skip_is_refused_while_the_finish_sheet_is_open() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major"], now);
    update(
        &mut m,
        Event::Session(SessionEvent::PrepareReflection {
            now: now + chrono::Duration::seconds(100),
            reading: TempoReading::silent(),
        }),
    );
    update(
        &mut m,
        Event::Session(SessionEvent::SkipItem {
            now: now + chrono::Duration::seconds(400),
        }),
    );

    let active = active_now(&m);
    assert!(active.reflection.is_some());
    assert_eq!(active.entries[0].plays[0].seconds, 100);
    assert!(m.last_error.is_some());
}

#[test]
fn a_single_key_item_skipped_after_thirty_seconds_keeps_them() {
    let now = Utc::now();
    let mut m = scales_started(&["G major"], now);
    update(
        &mut m,
        Event::Session(SessionEvent::SkipItem {
            now: now + chrono::Duration::seconds(30),
        }),
    );

    let entry = &session_entries(&m)[0];
    assert_eq!(entry.status, EntryStatus::Completed);
    assert_eq!(entry.duration_secs, 30);
    assert_eq!(entry.plays.len(), 1);
    assert_eq!(entry.plays[0].seconds, 30);
}

#[test]
fn a_pause_left_out_on_the_second_key_moves_its_clock_on() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    let second = now + chrono::Duration::seconds(100);
    switch_key(&mut m, "G major", second);
    update(
        &mut m,
        Event::Session(SessionEvent::Pause {
            at: second + chrono::Duration::seconds(50),
        }),
    );
    update(
        &mut m,
        Event::Session(SessionEvent::Resume {
            at: second + chrono::Duration::seconds(350),
        }),
    );
    update(&mut m, Event::Session(SessionEvent::LeaveAwayOut));
    let view = Intrada.view(&m).active_session.expect("active view");

    assert_eq!(
        view.key_started_at,
        Some((second + chrono::Duration::seconds(300)).to_rfc3339())
    );
}

fn written_in_c_started(now: DateTime<Utc>) -> Model {
    let mut m = scales_model();
    if let Some(item) = m.items.iter_mut().next() {
        item.key = Some(key("C major"));
    }
    tick(&mut m, "scales", &["C major", "G major", "D major"], now);
    update(
        &mut m,
        Event::Session(SessionEvent::StartPlannedSession { now }),
    );
    if let SessionStatus::Active(active) = &mut m.session_status {
        active.entries[0].plan.duration_secs = Some(540);
    }
    m
}

#[test]
fn the_written_key_among_today_s_keys_is_the_current_share() {
    let now = Utc::now();
    let m = written_in_c_started(now);
    assert_eq!(session_entries(&m)[0].plays[0].key, None);
    let view = Intrada.view(&m).active_session.expect("active view");

    assert_eq!(
        view.key_shares
            .iter()
            .map(|s| (s.key, s.label.as_str()))
            .collect::<Vec<_>>(),
        vec![
            (None, "C major"),
            (Some(key("G major")), "G major"),
            (Some(key("D major")), "D major")
        ]
    );
    assert!(view.key_shares[0].current);
    assert_eq!(view.key_count_label.as_deref(), Some("Key 1 of 3"));
    assert_eq!(view.key_started_at, Some(now.to_rfc3339()));
    assert_eq!(view.next_key_share, Some(1));
}

#[test]
fn going_back_to_the_written_key_counts_its_earlier_time() {
    let now = Utc::now();
    let mut m = written_in_c_started(now);
    switch_key(&mut m, "G major", now + chrono::Duration::seconds(200));
    let back = now + chrono::Duration::seconds(260);
    switch_key(&mut m, "C major", back);
    let view = Intrada.view(&m).active_session.expect("active view");

    assert_eq!(view.key_shares[0].played_secs, 200);
    assert_eq!(view.key_shares[1].played_secs, 60);
    assert!(view.key_shares[0].current);
    assert_eq!(view.key_count_label.as_deref(), Some("Key 1 of 3"));
    assert_eq!(key_ring_secs(&view, back), 200);
    assert_eq!(view.next_key_share, Some(1));
}

// ── Finish on time (#3011) ─────────────────────────────────────────

fn three_timed_items_sheet_open() -> (Model, DateTime<Utc>) {
    let mut m = model_with_library();
    let now = Utc::now();
    update(&mut m, Event::Session(SessionEvent::StartBuilding));
    for item_id in ["piece-1", "piece-2", "exercise-1"] {
        update(
            &mut m,
            Event::Session(SessionEvent::AddToSetlist {
                item_id: item_id.to_string(),
            }),
        );
    }
    let entry_ids: Vec<String> = session_entries(&m).iter().map(|e| e.id.clone()).collect();
    for entry_id in entry_ids {
        update(
            &mut m,
            Event::Session(SessionEvent::SetEntryDuration {
                entry_id,
                duration_secs: Some(300),
            }),
        );
    }
    update(
        &mut m,
        Event::Session(SessionEvent::SetSessionLength { length_mins: 15 }),
    );
    update(&mut m, Event::Session(SessionEvent::StartSession { now }));
    let stopped = now + chrono::Duration::seconds(540);
    update(
        &mut m,
        Event::Session(SessionEvent::PrepareReflection {
            now: stopped,
            reading: TempoReading::silent(),
        }),
    );
    (m, stopped)
}

fn next_item(m: &mut Model, at: DateTime<Utc>) {
    update(
        m,
        Event::Session(SessionEvent::NextItem {
            now: at,
            next_item_started_at: at,
            reading: TempoReading::silent(),
        }),
    );
}

fn finish_on_time_row(m: &Model) -> Option<crate::model::FinishOnTimeView> {
    Intrada
        .view(m)
        .active_session
        .and_then(|v| v.reflection)
        .and_then(|r| r.finish_on_time)
}

#[test]
fn an_item_four_minutes_over_offers_to_finish_on_time_and_shortens_the_next() {
    let (mut m, stopped) = three_timed_items_sheet_open();
    let row = finish_on_time_row(&m).expect("the row");
    assert!(row.on);
    assert!(
        row.detail.starts_with("4\u{a0}minutes over"),
        "{}",
        row.detail
    );

    next_item(&mut m, stopped);
    let view = Intrada.view(&m).active_session.expect("active view");
    assert_eq!(view.current_planned_duration_secs, Some(180));
}

#[test]
fn switching_finish_on_time_off_is_saved_and_keeps_the_full_times() {
    let (mut m, stopped) = three_timed_items_sheet_open();
    let saves = run(
        &mut m,
        Event::Session(SessionEvent::SetFinishOnTime { on: false }),
    );
    assert_eq!(saves.len(), 1);
    assert!(!saves[0].finish_on_time);
    let row = finish_on_time_row(&m).expect("the row stays to switch back");
    assert!(!row.on);

    next_item(&mut m, stopped);
    let view = Intrada.view(&m).active_session.expect("active view");
    assert_eq!(view.current_planned_duration_secs, Some(300));
}

#[test]
fn finish_on_time_crosses_the_bridge() {
    crate::domain::types::assert_round_trips(Event::Session(SessionEvent::SetFinishOnTime {
        on: false,
    }));
    crate::domain::types::assert_round_trips(crate::model::FinishOnTimeView {
        on: true,
        detail: "4\u{a0}minutes over, so Bach drops to 1\u{a0}minute.".to_string(),
    });
}

#[test]
fn key_shares_split_the_shortened_time() {
    let now = Utc::now();
    let mut m = scales_started(&["C major", "G major", "D major"], now);
    if let SessionStatus::Active(active) = &mut m.session_status {
        let mut over = SetlistEntry::fixture();
        over.id = "done-1".to_string();
        over.status = EntryStatus::Completed;
        over.plan.duration_secs = Some(300);
        over.plays = vec![Play {
            seconds: 540,
            ..Play::fixture()
        }];
        active.entries.insert(0, over);
        active.current_index = 1;
        active.length_mins = Some(20);
    }
    let view = Intrada.view(&m).active_session.expect("active view");
    assert_eq!(view.current_planned_duration_secs, Some(300));
    assert_eq!(
        view.key_shares
            .iter()
            .map(|s| s.share_secs)
            .collect::<Vec<_>>(),
        vec![100, 100, 100]
    );
}

#[test]
fn skipping_an_item_gives_its_time_back() {
    let (mut m, stopped) = three_timed_items_sheet_open();
    next_item(&mut m, stopped);
    update(
        &mut m,
        Event::Session(SessionEvent::SkipItem { now: stopped }),
    );
    let view = Intrada.view(&m).active_session.expect("active view");
    assert_eq!(view.current_position, 2);
    assert_eq!(view.current_planned_duration_secs, Some(300));
}
