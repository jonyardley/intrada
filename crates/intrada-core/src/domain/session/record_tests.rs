use super::*;
use crate::app::{Event, Intrada};
use crate::domain::item::Item;
use crate::domain::variation::Variation;
use crate::model::{ActiveSessionView, BuildingSetlistView};
use crux_core::App;

fn t(secs: i64) -> DateTime<Utc> {
    DateTime::<Utc>::from_timestamp(1_790_000_000 + secs, 0).expect("in range")
}

fn piece(id: &str) -> Item {
    Item {
        id: id.to_string(),
        title: "Nocturne".to_string(),
        kind: ItemKind::Piece,
        composer: None,
        key: None,
        tempo: None,
        notes: None,
        tags: vec![],
        created_at: t(0),
        updated_at: t(0),
        exercise_links: vec![],
        priority: false,
        chord_chart: None,
        variation_ids: vec![],
        keys: vec![],
        photo_id: None,
        metre: None,
        include_in_warm_up: false,
    }
}

fn model() -> Model {
    Model {
        items: vec![piece("p"), piece("q"), piece("clair")].into(),
        variations: vec![Variation {
            id: "v-dot".to_string(),
            label: "Dotted".to_string(),
            updated_at: t(0),
            deleted_at: None,
        }]
        .into(),
        ..Default::default()
    }
}

fn send(model: &mut Model, event: SessionEvent) {
    let _ = Intrada.update(Event::Session(event), model);
}

fn building(item_ids: &[&str]) -> Model {
    let mut m = model();
    send(&mut m, SessionEvent::StartBuilding);
    for id in item_ids {
        send(
            &mut m,
            SessionEvent::AddToSetlist {
                item_id: id.to_string(),
            },
        );
    }
    m
}

fn entry_id(m: &Model, index: usize) -> String {
    entries(m)[index].id.clone()
}

fn entries(m: &Model) -> &[SetlistEntry] {
    match &m.session_status {
        SessionStatus::Building(b) => &b.entries,
        SessionStatus::Active(a) => &a.entries,
        SessionStatus::Summary(s) => &s.entries,
        SessionStatus::Idle => panic!("no session"),
    }
}

fn active(m: &Model) -> &ActiveSession {
    let SessionStatus::Active(a) = &m.session_status else {
        panic!("expected Active");
    };
    a
}

fn active_view(m: &Model) -> ActiveSessionView {
    Intrada.view(m).active_session.expect("active view")
}

fn building_view(m: &Model) -> BuildingSetlistView {
    Intrada.view(m).building_setlist.expect("building view")
}

/// As iOS sends it: the click's own state rides every reading.
fn sounding(bpm: u16) -> TempoReading {
    TempoReading {
        bpm,
        click_sounding: true,
        click: Some(ClickState {
            metre: crate::domain::metre::Metre::default(),
            sounding: 0b1111,
        }),
    }
}

// ── Time away (#2306) ──

fn away(m: &mut Model, left: i64, back: i64) {
    send(m, SessionEvent::WentAway { at: t(left) });
    send(m, SessionEvent::CameBack { at: t(back) });
}

fn practising_q() -> Model {
    let mut m = building(&["q"]);
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    m
}

#[test]
fn away_under_a_minute_offers_nothing() {
    let mut m = practising_q();
    away(&mut m, 100, 159);

    assert_eq!(active_view(&m).record.away_offer, None);
    send(&mut m, SessionEvent::LeaveAwayOut);
    assert!(entries(&m)[0].plays[0].away.iter().all(|a| !a.left_out));
}

#[test]
fn a_real_gap_is_offered_in_minutes() {
    let mut m = practising_q();
    away(&mut m, 60, 420);

    let offer = active_view(&m).record.away_offer.expect("an offer");
    assert_eq!(offer.minutes, 6);
    assert_eq!(offer.label, "Away 6 minutes. Leave it out?");
}

#[test]
fn leaving_six_minutes_out_saves_the_play_six_minutes_shorter() {
    let mut m = practising_q();
    away(&mut m, 60, 420);
    send(&mut m, SessionEvent::LeaveAwayOut);

    assert_eq!(active_view(&m).record.away_offer, None);
    assert_eq!(
        active_view(&m).current_item_started_at,
        t(360).to_rfc3339(),
        "the item's clock drops the gap too"
    );
    send(
        &mut m,
        SessionEvent::NextItem {
            now: t(600),
            next_item_started_at: t(600),
            reading: TempoReading::silent(),
        },
    );
    let entry = &entries(&m)[0];
    assert_eq!(entry.plays[0].seconds, 240);
    assert_eq!(entry.duration_secs, 240);
    let raw = &entry.plays[0].away[0];
    assert_eq!((raw.left_at, raw.back_at), (t(60), Some(t(420))));
}

#[test]
fn a_gap_kept_in_counts_as_practice() {
    let mut m = practising_q();
    away(&mut m, 60, 420);
    send(
        &mut m,
        SessionEvent::NextItem {
            now: t(600),
            next_item_started_at: t(600),
            reading: TempoReading::silent(),
        },
    );

    assert_eq!(entries(&m)[0].plays[0].seconds, 600);
}

#[test]
fn an_away_open_across_a_crash_closes_at_the_last_saved_time() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::WentAway { at: t(60) });
    let saved = active(&m).clone();

    let mut fresh = model();
    send(
        &mut fresh,
        SessionEvent::RecoverSession {
            session: saved,
            now: t(5000),
        },
    );

    let away = &entries(&fresh)[0].plays[0].away[0];
    assert_eq!(away.back_at, Some(t(60)));
}

// ── Builder rules the core owns (#2393) ──

#[test]
fn an_unknown_variation_is_refused_and_plans_nothing() {
    let mut m = building(&["p"]);
    let id = entry_id(&m, 0);
    send(
        &mut m,
        SessionEvent::SetEntryVariations {
            entry_id: id,
            variation_ids: vec!["v-gone".to_string()],
        },
    );

    assert!(m.last_error.is_some());
    assert!(entries(&m)[0].plan.variation_ids.is_empty());
}

// ── Last time ──

fn saved_session_playing(item_id: &str, way: PlayWay, started: DateTime<Utc>) -> PracticeSession {
    let mut entry = SetlistEntry::fixture();
    entry.plan.item_id = item_id.to_string();
    entry.status = EntryStatus::Completed;
    entry.plays = vec![Play {
        variation_ids: way.variation_ids,
        seconds: 300,
        ..Play::fixture()
    }];
    PracticeSession {
        id: format!("saved-{}", started.timestamp()),
        entries: vec![entry],
        session_notes: None,
        started_at: started,
        completed_at: started,
        total_duration_secs: 300,
        completion_status: CompletionStatus::Completed,
        session_score: None,
        capture_version: Some(CAPTURE_VERSION),
    }
}

#[test]
fn last_time_is_offered_and_one_tap_plans_it() {
    let mut m = model();
    m.sessions = vec![
        saved_session_playing(
            "p",
            PlayWay {
                ..PlayWay::default()
            },
            t(-200_000),
        ),
        saved_session_playing(
            "p",
            PlayWay {
                key: None,
                variation_ids: vec!["v-dot".to_string()],
            },
            t(-100_000),
        ),
    ]
    .into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    let id = entry_id(&m, 0);

    let offers = building_view(&m).last_times;
    assert_eq!(offers.len(), 1);
    assert_eq!(offers[0].label, "Last time: Dotted");

    send(&mut m, SessionEvent::ApplyLastTime { entry_id: id });
    let entry = &entries(&m)[0];
    assert_eq!(entry.plan.variation_ids, ["v-dot"]);
}

#[test]
fn last_time_is_offered_only_while_nothing_is_planned() {
    let mut m = model();
    m.sessions = vec![saved_session_playing(
        "p",
        PlayWay {
            variation_ids: vec!["v-dot".to_string()],
            ..PlayWay::default()
        },
        t(-100_000),
    )]
    .into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    let id = entry_id(&m, 0);
    assert_eq!(building_view(&m).last_times.len(), 1);

    send(
        &mut m,
        SessionEvent::SetEntryVariations {
            entry_id: id.clone(),
            variation_ids: vec!["v-dot".to_string()],
        },
    );
    assert!(
        building_view(&m).last_times.is_empty(),
        "a variation is a plan"
    );

    send(
        &mut m,
        SessionEvent::SetEntryVariations {
            entry_id: id,
            variation_ids: vec![],
        },
    );
    assert_eq!(
        building_view(&m).last_times.len(),
        1,
        "cleared, it offers again"
    );
}

// ── The wire (#846) ──

fn every_field_set() -> ActiveSession {
    let mut entry = SetlistEntry::fixture();
    entry.status = EntryStatus::Completed;
    entry.plays = vec![Play {
        away: vec![
            Away {
                left_at: t(60),
                back_at: Some(t(420)),
                left_out: true,
            },
            Away {
                left_at: t(500),
                back_at: None,
                left_out: false,
            },
        ],
        note: Some("thumb under".to_string()),
        ..Play::fixture()
    }];
    ActiveSession {
        id: "s1".to_string(),
        entries: vec![entry],
        current_index: 0,
        current_item_started_at: t(0),
        session_started_at: t(0),
        reflection: Some(ReflectionDraft {
            now: t(600),
            reading: sounding(84),
            answers: ReflectionAnswers {
                note: "steady".to_string(),
                notes: vec![DraftNote {
                    play_id: "play-1".to_string(),
                    note: "lighter".to_string(),
                }],
                ..ReflectionAnswers::default()
            },
        }),
        length_mins: Some(30),
        finish_on_time: true,
    }
}

#[test]
fn the_v017_record_and_its_events_round_trip_on_the_ffi_bincode_wire() {
    use crate::domain::types::assert_round_trips;
    assert_round_trips(every_field_set());
    for event in [
        SessionEvent::ApplyLastTime {
            entry_id: "e1".to_string(),
        },
        SessionEvent::SetEntryVariations {
            entry_id: "e1".to_string(),
            variation_ids: vec!["v-dot".to_string()],
        },
        SessionEvent::WentAway { at: t(2) },
        SessionEvent::CameBack { at: t(3) },
        SessionEvent::LeaveAwayOut,
    ] {
        assert_round_trips(Event::Session(event));
    }
}

#[test]
fn the_v017_record_round_trips_through_storage() {
    let mut session = saved_session_playing("p", PlayWay::default(), t(0));
    let recorded = every_field_set();
    session.entries = recorded.entries;

    let row = crate::stored_session::session_to_stored(&session).expect("writes");
    let read = crate::stored_session::session_from_stored(&row).expect("reads");

    assert_eq!(read.unreadable, Vec::<String>::new());
    assert_eq!(read.session, session);
}

fn sheet_open_on(note: &str, answers: ReflectionAnswers) -> Model {
    let mut m = building(&["p"]);
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(300),
            reading: TempoReading::silent(),
        },
    );
    send(
        &mut m,
        SessionEvent::UpdateReflectionDraft {
            answers: ReflectionAnswers {
                note: note.to_string(),
                ..answers
            },
        },
    );
    m
}

#[test]
fn a_padded_draft_note_is_kept_trimmed() {
    let m = sheet_open_on("  rushed in bar 12\n", ReflectionAnswers::default());

    let draft = &active(&m).reflection.as_ref().expect("draft").answers;
    assert_eq!(draft.note, "rushed in bar 12");
}

#[test]
fn a_left_out_gap_is_not_taken_twice_after_a_resume_at_the_sheet() {
    let mut m = practising_q();
    away(&mut m, 300, 900);
    send(&mut m, SessionEvent::LeaveAwayOut);
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(1200),
            reading: TempoReading::silent(),
        },
    );
    assert_eq!(entries(&m)[0].plays[0].seconds, 600);
    let saved = active(&m).clone();
    let mut fresh = model();
    send(
        &mut fresh,
        SessionEvent::RecoverSession {
            session: saved,
            now: t(1260),
        },
    );
    let shown_start = active_view(&fresh).current_item_started_at;
    send(
        &mut fresh,
        SessionEvent::NextItem {
            now: t(1300),
            next_item_started_at: t(1300),
            reading: TempoReading::silent(),
        },
    );

    let entry = &entries(&fresh)[0];
    assert_eq!(
        (entry.plays[0].seconds, entry.duration_secs, shown_start),
        (600, 600, t(660).to_rfc3339())
    );
}

#[test]
fn a_gap_on_a_closed_play_is_not_taken_twice_after_a_resume() {
    let mut m = building(&["p"]);
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    away(&mut m, 300, 900);
    send(&mut m, SessionEvent::LeaveAwayOut);
    let id = entry_id(&m, 0);
    send(
        &mut m,
        SessionEvent::SwitchPlay {
            entry_id: id,
            key: None,
            variation_ids: vec!["v-dot".to_string()],
            now: t(1200),
            reading: TempoReading::silent(),
        },
    );
    assert_eq!(entries(&m)[0].plays[0].seconds, 600);
    let saved = active(&m).clone();
    let mut fresh = model();
    send(
        &mut fresh,
        SessionEvent::RecoverSession {
            session: saved,
            now: t(1260),
        },
    );
    send(
        &mut fresh,
        SessionEvent::NextItem {
            now: t(1360),
            next_item_started_at: t(1360),
            reading: TempoReading::silent(),
        },
    );

    let entry = &entries(&fresh)[0];
    let plays: u64 = entry.plays.iter().map(|p| p.seconds).sum();
    assert_eq!((entry.duration_secs, plays), (700, 700));
}

#[test]
fn a_gap_inside_the_stamped_time_is_not_taken_twice_after_a_resume() {
    let mut m = practising_q();
    away(&mut m, 700, 900);
    send(&mut m, SessionEvent::LeaveAwayOut);
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(1200),
            reading: TempoReading::silent(),
        },
    );
    assert_eq!(entries(&m)[0].plays[0].seconds, 1000);
    let saved = active(&m).clone();
    let mut fresh = model();
    send(
        &mut fresh,
        SessionEvent::RecoverSession {
            session: saved,
            now: t(1260),
        },
    );
    let view = active_view(&fresh);
    send(
        &mut fresh,
        SessionEvent::NextItem {
            now: t(1300),
            next_item_started_at: t(1300),
            reading: TempoReading::silent(),
        },
    );

    assert_eq!(view.current_item_started_at, t(260).to_rfc3339());
    assert_eq!(entries(&fresh)[0].plays[0].seconds, 1000);
}

#[test]
fn the_sheet_holds_the_item_at_its_time_less_what_was_left_out() {
    let mut m = practising_q();
    away(&mut m, 300, 900);
    send(&mut m, SessionEvent::LeaveAwayOut);
    let before = active_view(&m).current_item_started_at;
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(1200),
            reading: TempoReading::silent(),
        },
    );

    assert_eq!(
        (before, active_view(&m).current_item_started_at),
        (t(600).to_rfc3339(), t(600).to_rfc3339())
    );
}

#[test]
fn a_gap_from_before_a_resume_mid_play_is_not_taken_off() {
    let mut m = practising_q();
    away(&mut m, 300, 900);
    send(&mut m, SessionEvent::LeaveAwayOut);
    let saved = active(&m).clone();
    let mut fresh = model();
    send(
        &mut fresh,
        SessionEvent::RecoverSession {
            session: saved,
            now: t(2000),
        },
    );
    send(
        &mut fresh,
        SessionEvent::NextItem {
            now: t(2100),
            next_item_started_at: t(2100),
            reading: TempoReading::silent(),
        },
    );

    assert_eq!(entries(&fresh)[0].plays[0].seconds, 100);
}

// ── Linked exercises, keys and the scoring confirm (the rest of #2249) ──

fn exercise(id: &str, title: &str) -> Item {
    Item {
        title: title.to_string(),
        kind: ItemKind::Exercise,
        ..piece(id)
    }
}

/// Clair de Lune, with a linked warm-up when asked; written in D flat, kept
/// in D and C.
fn clair_with_links(linked: bool) -> Model {
    let mut m = model();
    let mut items: Vec<Item> = m.items.iter().cloned().collect();
    let clair = items.iter_mut().find(|i| i.id == "clair").expect("clair");
    clair.key = crate::domain::key::Key::parse("D flat major");
    clair.keys = vec![
        crate::domain::key::Key::parse("D major").expect("key"),
        crate::domain::key::Key::parse("C major").expect("key"),
    ];
    if linked {
        clair.exercise_links = crate::domain::link::links_to(&["ex-warm"], t(0));
    }
    items.extend([
        exercise("ex-other", "Left hand arpeggios"),
        exercise("ex-warm", "Five finger warm-up"),
    ]);
    m.items = items.into();
    m
}

fn building_clair(linked: bool) -> (Model, String) {
    let mut m = clair_with_links(linked);
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "clair".to_string(),
        },
    );
    let id = entries(&m)
        .iter()
        .find(|e| e.plan.item_id == "clair")
        .expect("clair entry")
        .id
        .clone();
    (m, id)
}

#[test]
fn adding_a_piece_brings_its_linked_exercises() {
    let (m, _) = building_clair(true);

    let items: Vec<&str> = entries(&m)
        .iter()
        .map(|e| e.plan.item_id.as_str())
        .collect();
    assert_eq!(items, ["ex-warm", "clair"]);
}

#[test]
fn the_key_picker_names_the_written_key_then_the_pieces_own() {
    let (m, id) = building_clair(false);

    let view = building_view(&m);
    let keys = &view
        .entry_keys
        .iter()
        .find(|k| k.entry_id == id)
        .expect("clair keeps keys")
        .keys;
    let labels: Vec<(&str, Option<&str>)> = keys
        .iter()
        .map(|k| (k.label.as_str(), k.caption.as_deref()))
        .collect();
    assert_eq!(
        labels,
        [
            ("D♭ major", Some("Written key")),
            ("D major", None),
            ("C major", None)
        ]
    );
    assert_eq!(keys[0].key, None);
}

#[test]
fn a_planned_key_opens_the_first_play_and_variations_stay_a_plan() {
    let (mut m, id) = building_clair(false);
    let d = crate::domain::key::Key::parse("D major");
    send(
        &mut m,
        SessionEvent::SetEntryKeys {
            entry_id: id.clone(),
            keys: vec![d],
        },
    );
    send(
        &mut m,
        SessionEvent::SetEntryVariations {
            entry_id: id,
            variation_ids: vec!["v-dot".to_string()],
        },
    );
    assert_eq!(
        building_view(&m).entries[0].planned_label.as_deref(),
        Some("D major · Dotted")
    );
    assert_eq!(building_view(&m).entries[0].plan_tags, ["D major"]);

    send(&mut m, SessionEvent::StartSession { now: t(0) });

    let play = entries(&m)[0].open_play().expect("open play").clone();
    assert_eq!(play.key, d);
    assert!(play.variation_ids.is_empty());
}

fn finishing_clair_in_d() -> (Model, String, String) {
    let (mut m, id) = building_clair(false);
    send(
        &mut m,
        SessionEvent::SetEntryKeys {
            entry_id: id.clone(),
            keys: vec![crate::domain::key::Key::parse("D major")],
        },
    );
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(300),
            reading: TempoReading::silent(),
        },
    );
    let play_id = entries(&m)[0].plays[0].id.clone();
    (m, id, play_id)
}

fn in_g(play_id: &str) -> DraftWay {
    DraftWay {
        play_id: play_id.to_string(),
        key: crate::domain::key::Key::parse("G major"),
        variation_ids: vec![],
    }
}

fn next(m: &mut Model) {
    send(
        m,
        SessionEvent::NextItem {
            now: t(300),
            next_item_started_at: t(300),
            reading: TempoReading::silent(),
        },
    );
}

#[test]
fn the_finish_sheet_offers_the_keys_to_confirm() {
    let (m, _, _) = finishing_clair_in_d();

    let finish = active_view(&m).record.finish.expect("the sheet");
    let keys: Vec<&str> = finish.keys.iter().map(|k| k.label.as_str()).collect();
    assert_eq!(keys, ["D♭ major", "D major", "C major"]);
}

#[test]
fn planned_in_d_scored_as_g_records_g() {
    let (mut m, id, play_id) = finishing_clair_in_d();
    let answers = ReflectionAnswers {
        ways: vec![in_g(&play_id)],
        ..ReflectionAnswers::default()
    };
    send(&mut m, SessionEvent::UpdateReflectionDraft { answers });
    assert_eq!(
        active(&m).reflection.as_ref().expect("draft").answers.ways,
        [in_g(&play_id)],
        "the change survives a crash before Next"
    );

    next(&mut m);
    let way = in_g(&play_id);
    send(
        &mut m,
        SessionEvent::UpdatePlayWay {
            entry_id: id,
            play_id: way.play_id,
            key: way.key,
            variation_ids: way.variation_ids,
        },
    );

    assert_eq!(entries(&m)[0].plays[0].key, way.key);
}

#[test]
fn a_draft_way_alone_changes_no_play() {
    let (mut m, _, play_id) = finishing_clair_in_d();
    let answers = ReflectionAnswers {
        ways: vec![in_g(&play_id)],
        ..ReflectionAnswers::default()
    };
    send(&mut m, SessionEvent::UpdateReflectionDraft { answers });

    next(&mut m);

    assert_eq!(
        entries(&m)[0].plays[0].key,
        crate::domain::key::Key::parse("D major")
    );
}

#[test]
fn last_time_carries_its_key_into_the_plan() {
    let mut m = model();
    let mut saved = saved_session_playing(
        "p",
        PlayWay {
            ..PlayWay::default()
        },
        t(-100_000),
    );
    saved.entries[0].plays[0].key = crate::domain::key::Key::parse("G major");
    m.sessions = vec![saved].into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    let id = entry_id(&m, 0);
    assert_eq!(building_view(&m).last_times[0].label, "Last time: G major");

    send(&mut m, SessionEvent::ApplyLastTime { entry_id: id });

    assert_eq!(
        entries(&m)[0].plan.key,
        crate::domain::key::Key::parse("G major")
    );
    assert!(
        building_view(&m).last_times.is_empty(),
        "a planned key is a plan"
    );
}

#[test]
fn the_practice_screen_offers_last_time_only_while_played_plain() {
    let mut m = model();
    m.sessions = vec![saved_session_playing(
        "p",
        PlayWay {
            variation_ids: vec!["v-dot".to_string()],
            ..PlayWay::default()
        },
        t(-100_000),
    )]
    .into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    let offer = active_view(&m)
        .record
        .last_time
        .expect("offered while plain");
    assert_eq!(offer.variation_ids, ["v-dot"]);

    let id = entry_id(&m, 0);
    send(
        &mut m,
        SessionEvent::SwitchPlay {
            entry_id: id,
            key: offer.key,
            variation_ids: offer.variation_ids,
            now: t(60),
            reading: TempoReading::silent(),
        },
    );

    assert!(active_view(&m).record.last_time.is_none());
}

fn d_flat_major() -> Option<crate::domain::key::Key> {
    crate::domain::key::Key::parse("D flat major")
}

#[test]
fn a_way_sent_before_next_changes_no_play() {
    let (mut m, id, play_id) = finishing_clair_in_d();

    send(
        &mut m,
        SessionEvent::UpdatePlayWay {
            entry_id: id,
            play_id,
            key: None,
            variation_ids: vec![],
        },
    );

    let play = &entries(&m)[0].plays[0];
    assert_eq!(play.key, crate::domain::key::Key::parse("D major"));
}

#[test]
fn a_way_naming_a_play_from_elsewhere_is_refused() {
    let (mut m, id, _) = finishing_clair_in_d();
    next(&mut m);

    send(
        &mut m,
        SessionEvent::UpdatePlayWay {
            entry_id: id,
            play_id: "someone-elses-play".to_string(),
            key: None,
            variation_ids: vec![],
        },
    );

    assert!(m.last_error.is_some());
}

#[test]
fn the_written_key_is_stored_as_no_key_wherever_it_is_named() {
    let (mut m, id) = building_clair(false);
    send(
        &mut m,
        SessionEvent::SetEntryKeys {
            entry_id: id,
            keys: vec![d_flat_major()],
        },
    );
    assert_eq!(entries(&m)[0].plan.key, None, "planning");

    let (mut m, id, play_id) = finishing_clair_in_d();
    let answers = ReflectionAnswers {
        ways: vec![DraftWay {
            key: d_flat_major(),
            ..in_g(&play_id)
        }],
        ..ReflectionAnswers::default()
    };
    send(&mut m, SessionEvent::UpdateReflectionDraft { answers });
    let drafted = &active(&m).reflection.as_ref().expect("draft").answers.ways;
    assert_eq!(drafted[0].key, None, "the draft");

    next(&mut m);
    send(
        &mut m,
        SessionEvent::UpdatePlayWay {
            entry_id: id,
            play_id,
            key: d_flat_major(),
            variation_ids: vec![],
        },
    );
    assert_eq!(entries(&m)[0].plays[0].key, None, "the confirm");
}

#[test]
fn a_planned_key_alone_hides_last_time_in_the_builder() {
    let mut m = model();
    m.sessions = vec![saved_session_playing(
        "p",
        PlayWay {
            variation_ids: vec!["v-dot".to_string()],
            ..PlayWay::default()
        },
        t(-100_000),
    )]
    .into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    let id = entry_id(&m, 0);
    assert_eq!(building_view(&m).last_times.len(), 1);

    send(
        &mut m,
        SessionEvent::SetEntryKeys {
            entry_id: id,
            keys: vec![crate::domain::key::Key::parse("G major")],
        },
    );

    assert!(building_view(&m).last_times.is_empty());
}

#[test]
fn the_finish_sheet_hides_last_time() {
    let mut m = model();
    let mut saved = saved_session_playing("q", PlayWay::default(), t(-100_000));
    saved.entries[0].plays[0].key = crate::domain::key::Key::parse("G major");
    m.sessions = vec![saved].into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "q".to_string(),
        },
    );
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    assert!(active_view(&m).record.last_time.is_some());

    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(300),
            reading: TempoReading::silent(),
        },
    );

    assert!(active_view(&m).record.last_time.is_none());
}

fn key(name: &str) -> Option<crate::domain::key::Key> {
    crate::domain::key::Key::parse(name)
}

fn finish_row(m: &Model) -> crate::model::FinishRowView {
    active_view(m)
        .record
        .finish
        .expect("the sheet")
        .rows
        .into_iter()
        .next()
        .expect("one row")
}

fn draft(m: &mut Model, ways: Vec<DraftWay>) {
    let answers = ReflectionAnswers {
        ways,
        ..ReflectionAnswers::default()
    };
    send(m, SessionEvent::UpdateReflectionDraft { answers });
}

fn drafted(m: &Model) -> &[DraftWay] {
    &active(m).reflection.as_ref().expect("draft").answers.ways
}

fn active_play_mut(m: &mut Model) -> &mut Play {
    let SessionStatus::Active(a) = &mut m.session_status else {
        panic!("expected Active");
    };
    &mut a.entries[0].plays[0]
}

#[test]
fn a_finish_row_names_the_way_recorded_until_one_is_drafted() {
    let (mut m, _, play_id) = finishing_clair_in_d();
    let row = finish_row(&m);
    assert_eq!(row.play_id, play_id);
    assert_eq!(row.label, "D major");
    assert_eq!(row.key, key("D major"));
    assert!(row.can_change);

    draft(&mut m, vec![in_g(&play_id)]);

    let row = finish_row(&m);
    assert_eq!(row.label, "G major");
    assert_eq!(row.key, key("G major"));
}

#[test]
fn a_finish_row_keeps_a_key_the_piece_no_longer_keeps() {
    let (mut m, _, _) = finishing_clair_in_d();
    active_play_mut(&mut m).key = key("G major");

    let row = finish_row(&m);
    assert_eq!(row.label, "G major");
    let finish = active_view(&m).record.finish.expect("the sheet");
    let keys: Vec<&str> = finish.keys.iter().map(|k| k.label.as_str()).collect();
    assert_eq!(keys, ["D♭ major", "D major", "C major", "G major"]);
}

#[test]
fn a_finish_row_reads_the_written_key_in_either_spelling_as_written() {
    let (mut m, _, _) = finishing_clair_in_d();
    active_play_mut(&mut m).key = key("C sharp major");

    let row = finish_row(&m);
    assert_eq!(row.key, None);
    assert_eq!(row.label, "No variation");
}

#[test]
fn nothing_to_change_on_a_plain_item_offers_no_change() {
    let mut m = building(&["q"]);
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(300),
            reading: TempoReading::silent(),
        },
    );

    let finish = active_view(&m).record.finish.expect("the sheet");
    assert!(finish.keys.is_empty(), "the written key alone is no choice");
    assert!(!finish.rows[0].can_change);
}

#[test]
fn a_drafted_way_back_to_the_recorded_one_leaves_the_draft() {
    let (mut m, _, play_id) = finishing_clair_in_d();
    draft(&mut m, vec![in_g(&play_id)]);

    draft(
        &mut m,
        vec![DraftWay {
            key: key("D major"),
            ..in_g(&play_id)
        }],
    );

    assert!(drafted(&m).is_empty());
}

#[test]
fn a_play_keeps_a_variation_deleted_since_when_its_key_changes() {
    let (mut m, id, play_id) = finishing_clair_in_d();
    active_play_mut(&mut m).variation_ids = vec!["v-dot".to_string()];
    m.variations[0].deleted_at = Some(t(1));
    let way = DraftWay {
        variation_ids: vec!["v-dot".to_string()],
        ..in_g(&play_id)
    };

    draft(&mut m, vec![way.clone()]);
    assert_eq!(drafted(&m), std::slice::from_ref(&way));

    next(&mut m);
    send(
        &mut m,
        SessionEvent::UpdatePlayWay {
            entry_id: id,
            play_id: way.play_id,
            key: way.key,
            variation_ids: way.variation_ids,
        },
    );
    assert_eq!(entries(&m)[0].plays[0].key, key("G major"));
    assert!(m.last_error.is_none());
}

#[test]
fn a_deleted_variation_the_play_never_recorded_is_still_refused() {
    let (mut m, _, play_id) = finishing_clair_in_d();
    draft(&mut m, vec![in_g(&play_id)]);
    m.variations[0].deleted_at = Some(t(1));

    draft(
        &mut m,
        vec![DraftWay {
            variation_ids: vec!["v-dot".to_string()],
            ..in_g(&play_id)
        }],
    );

    assert_eq!(drafted(&m), [in_g(&play_id)], "the earlier draft stands");
}

#[test]
fn an_unkeyed_plan_on_a_piece_with_no_written_key_ticks_nothing() {
    let mut m = model();
    keeping_g_and_a(&mut m);
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    let id = entry_id(&m, 0);
    if let SessionStatus::Building(b) = &mut m.session_status {
        b.entries
            .iter_mut()
            .find(|e| e.id == id)
            .expect("p")
            .plan
            .key = None;
    }

    let view = building_view(&m);
    let keys = view
        .entry_keys
        .iter()
        .find(|k| k.entry_id == id)
        .expect("p keeps keys");
    assert!(keys.chosen.is_empty());
}

#[test]
fn the_key_row_names_a_planned_key_outside_the_pieces_own() {
    let (mut m, id) = building_clair(false);
    if let SessionStatus::Building(b) = &mut m.session_status {
        b.entries
            .iter_mut()
            .find(|e| e.id == id)
            .expect("clair")
            .plan
            .key = key("G major");
    }

    let view = building_view(&m);
    let keys = view
        .entry_keys
        .iter()
        .find(|k| k.entry_id == id)
        .expect("clair keeps keys");
    assert!(keys.chosen.is_empty());
    assert_eq!(keys.keys[3].key, key("G major"));
    let labels: Vec<&str> = keys.keys.iter().map(|k| k.label.as_str()).collect();
    assert_eq!(labels, ["D♭ major", "D major", "C major", "G major"]);
}

#[test]
fn a_planned_key_alone_on_a_piece_that_keeps_none_is_no_choice() {
    let mut m = building(&["p"]);
    if let SessionStatus::Building(b) = &mut m.session_status {
        b.entries[0].plan.key = key("G major");
    }

    assert!(
        building_view(&m).entry_keys.is_empty(),
        "no written key to go back to (#2788)"
    );
}

#[test]
fn the_key_row_leads_with_the_written_key_and_ticks_nothing_when_nothing_is_planned() {
    let (m, id) = building_clair(false);
    let view = building_view(&m);
    let keys = view
        .entry_keys
        .iter()
        .find(|k| k.entry_id == id)
        .expect("clair keeps keys");
    assert_eq!(
        labels_of(&keys.keys[..1]),
        [("D♭ major", Some("Written key"))]
    );
    assert_eq!(keys.keys[0].key, None);
    assert!(keys.chosen.is_empty());
}

fn clair_mut(m: &mut Model) -> &mut Item {
    m.items.iter_mut().find(|i| i.id == "clair").expect("clair")
}

#[test]
fn a_recorded_variation_named_twice_is_refused() {
    let (mut m, _, play_id) = finishing_clair_in_d();
    active_play_mut(&mut m).variation_ids = vec!["v-dot".to_string()];

    draft(
        &mut m,
        vec![DraftWay {
            variation_ids: vec!["v-dot".to_string(), "v-dot".to_string()],
            ..in_g(&play_id)
        }],
    );

    assert!(drafted(&m).is_empty());
}

#[test]
fn a_finish_row_spells_its_key_as_the_piece_keeps_it() {
    let (mut m, _, _) = finishing_clair_in_d();
    clair_mut(&mut m)
        .keys
        .push(key("G flat major").expect("key"));
    active_play_mut(&mut m).key = key("F sharp major");

    let row = finish_row(&m);
    assert_eq!(row.key, key("G flat major"));
    assert_eq!(row.label, "G\u{266d} major");
}

#[test]
fn enharmonic_keys_are_listed_once() {
    let item = piece("q");
    let (f_sharp, g_flat) = (
        key("F sharp major").expect("key"),
        key("G flat major").expect("key"),
    );

    let labels: Vec<String> = crate::view::session::key_choices(&item, &[f_sharp, g_flat])
        .into_iter()
        .map(|k| k.label)
        .collect();

    assert_eq!(labels, ["F\u{266f} major"]);
}

#[test]
fn the_key_row_spells_a_planned_key_as_the_piece_keeps_it() {
    let (mut m, id) = building_clair(false);
    clair_mut(&mut m)
        .keys
        .push(key("G flat major").expect("key"));
    if let SessionStatus::Building(b) = &mut m.session_status {
        b.entries
            .iter_mut()
            .find(|e| e.id == id)
            .expect("clair")
            .plan
            .key = key("F sharp major");
    }

    let view = building_view(&m);
    let keys = view
        .entry_keys
        .iter()
        .find(|k| k.entry_id == id)
        .expect("clair keeps keys");
    assert_eq!(keys.keys[3].key, key("G flat major"));
    assert_eq!(labels_of(&keys.keys[3..]), [("G\u{266d} major", None)]);
    assert_eq!(keys.keys.len(), 4, "listed once");
}

#[test]
fn a_plain_item_with_keys_of_its_own_can_change_its_rows() {
    let mut m = model();
    m.items.iter_mut().find(|i| i.id == "q").expect("q").keys =
        vec![key("D major").expect("key"), key("E major").expect("key")];
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "q".to_string(),
        },
    );
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(300),
            reading: TempoReading::silent(),
        },
    );

    let row = finish_row(&m);
    assert!(row.can_change);
    assert_eq!(row.label, "D major", "a new plan starts on the first key");
}

#[test]
fn no_key_row_when_the_only_key_kept_is_the_written_one() {
    let (mut m, id) = building_clair(false);
    let clair = clair_mut(&mut m);
    clair.key = key("D flat major");
    clair.keys = vec![key("C sharp major").expect("key")];

    let view = building_view(&m);
    assert!(view.entry_keys.iter().all(|k| k.entry_id != id));
}

// ── The sheet's one submit carries every answer (#2230) ──

#[test]
fn a_blank_submitted_note_leaves_the_note_already_there() {
    let mut m = sheet_open_on("", ReflectionAnswers::default());
    let entry_id = entry_id(&m, 0);
    send(
        &mut m,
        SessionEvent::UpdateEntryNotes {
            entry_id,
            notes: Some("left hand first".to_string()),
        },
    );

    send(
        &mut m,
        SessionEvent::SubmitReflection {
            next_item_started_at: t(300),
            answers: ReflectionAnswers {
                note: "  \n".to_string(),
                ..ReflectionAnswers::default()
            },
        },
    );

    assert_eq!(entries(&m)[0].notes.as_deref(), Some("left hand first"));
}

#[test]
fn a_submitted_note_is_stored_trimmed_and_blank_is_no_note() {
    for (typed, stored) in [
        ("  rushed in bar 12\n", Some("rushed in bar 12")),
        (" \n ", None),
    ] {
        let mut m = sheet_open_on("", ReflectionAnswers::default());

        send(
            &mut m,
            SessionEvent::SubmitReflection {
                next_item_started_at: t(300),
                answers: ReflectionAnswers {
                    note: typed.to_string(),
                    ..ReflectionAnswers::default()
                },
            },
        );

        assert_eq!(m.last_error, None);
        assert_eq!(entries(&m)[0].notes.as_deref(), stored, "typed {typed:?}");
    }
}

#[test]
fn one_submit_writes_the_note_and_the_way() {
    let mut m = sheet_open_on("", ReflectionAnswers::default());
    let play_id = entries(&m)[0].plays[0].id.clone();

    send(
        &mut m,
        SessionEvent::SubmitReflection {
            next_item_started_at: t(300),
            answers: ReflectionAnswers {
                note: "rushed in bar 12".to_string(),
                ways: vec![DraftWay {
                    play_id,
                    key: None,
                    variation_ids: vec!["v-dot".to_string()],
                }],
                ..ReflectionAnswers::default()
            },
        },
    );

    let entry = &entries(&m)[0];
    assert_eq!(m.last_error, None);
    assert_eq!(
        entry.plays[0].variation_ids,
        ["v-dot"],
        "the way changed by hand"
    );
    assert_eq!(entry.notes.as_deref(), Some("rushed in bar 12"));
}

/// Kept in G and A, with no written key.
fn keeping_g_and_a(m: &mut Model) {
    let mut items: Vec<Item> = m.items.iter().cloned().collect();
    let p = items.iter_mut().find(|i| i.id == "p").expect("p");
    p.keys = vec![key("G major").expect("key"), key("A major").expect("key")];
    m.items = items.into();
}

fn labels_of(keys: &[crate::model::KeyChoiceView]) -> Vec<(&str, Option<&str>)> {
    keys.iter()
        .map(|k| (k.label.as_str(), k.caption.as_deref()))
        .collect()
}

#[test]
fn a_piece_with_no_written_key_lists_only_its_keys() {
    let mut m = model();
    keeping_g_and_a(&mut m);
    let p = m.items.iter().find(|i| i.id == "p").expect("p");

    let keys = crate::view::session::key_choices(p, &[]);

    assert_eq!(labels_of(&keys), [("G major", None), ("A major", None)]);
    assert!(keys.iter().all(|k| k.key.is_some()));
}

#[test]
fn the_written_key_is_listed_once_when_the_pieces_keys_hold_it() {
    let (mut m, _) = building_clair(false);
    clair_mut(&mut m)
        .keys
        .push(key("C sharp major").expect("key"));
    let clair = m.items.iter().find(|i| i.id == "clair").expect("clair");

    let keys = crate::view::session::key_choices(clair, &[]);

    assert_eq!(
        labels_of(&keys),
        [
            ("D♭ major", Some("Written key")),
            ("D major", None),
            ("C major", None)
        ]
    );
}

#[test]
fn a_new_plan_starts_on_the_written_key() {
    let (m, _) = building_clair(false);

    assert_eq!(entries(&m)[0].plan.key, None);
}

#[test]
fn a_new_plan_with_no_written_key_starts_on_the_first_key() {
    let mut m = model();
    keeping_g_and_a(&mut m);
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    assert_eq!(entries(&m)[0].plan.key, key("G major"));
    let id = entry_id(&m, 0);
    assert!(chosen_labels(&m, &id).is_empty());

    send(&mut m, SessionEvent::StartSession { now: t(0) });

    assert_eq!(active_view(&m).current_key, key("G major"));
}

#[test]
fn last_time_is_still_offered_over_the_first_key() {
    let mut m = model();
    keeping_g_and_a(&mut m);
    let mut saved = saved_session_playing("p", PlayWay::default(), t(-100_000));
    saved.entries[0].plays[0].key = key("A major");
    m.sessions = vec![saved].into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    assert_eq!(building_view(&m).last_times[0].label, "Last time: A major");

    send(&mut m, SessionEvent::StartSession { now: t(0) });

    let offer = active_view(&m).record.last_time.expect("offered in G");
    assert_eq!(offer.key, key("A major"));
}

#[test]
fn last_time_in_the_first_key_plainly_offers_nothing() {
    let mut m = model();
    keeping_g_and_a(&mut m);
    let mut saved = saved_session_playing("p", PlayWay::default(), t(-100_000));
    saved.entries[0].plays[0].key = key("G major");
    m.sessions = vec![saved].into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );

    assert!(building_view(&m).last_times.is_empty());
}

#[test]
fn the_practice_screen_offers_the_pieces_keys() {
    let (mut m, _) = building_clair(false);
    send(&mut m, SessionEvent::StartSession { now: t(0) });

    assert_eq!(
        labels_of(&active_view(&m).current_key_choices),
        [
            ("D♭ major", Some("Written key")),
            ("D major", None),
            ("C major", None)
        ]
    );
}

fn switch(
    m: &mut Model,
    entry_id: &str,
    key: Option<crate::domain::key::Key>,
    variation_ids: Vec<String>,
    at: i64,
) {
    send(
        m,
        SessionEvent::SwitchPlay {
            entry_id: entry_id.to_string(),
            key,
            variation_ids,
            now: t(at),
            reading: TempoReading::silent(),
        },
    );
}

#[test]
fn a_key_picked_while_practising_keeps_the_current_variations() {
    let (mut m, id) = building_clair(false);
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    switch(&mut m, &id, None, vec!["v-dot".to_string()], 30);
    let view = active_view(&m);
    let d = view.current_key_choices[1].key;

    switch(&mut m, &id, d, view.current_variation_ids, 60);

    let view = active_view(&m);
    assert_eq!(view.current_key, key("D major"));
    assert_eq!(view.current_variation_ids, ["v-dot"]);
    assert_eq!(entries(&m)[0].plays.len(), 3);
}

#[test]
fn a_piece_with_one_key_offers_one_row() {
    let mut m = model();
    let mut items: Vec<Item> = m.items.iter().cloned().collect();
    items.iter_mut().find(|i| i.id == "p").expect("p").key = key("E minor");
    m.items = items.into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    send(&mut m, SessionEvent::StartSession { now: t(0) });

    assert_eq!(
        labels_of(&active_view(&m).current_key_choices),
        [("E minor", Some("Written key"))]
    );
}

#[test]
fn a_piece_that_keeps_no_key_offers_none() {
    let mut m = building(&["q"]);
    send(&mut m, SessionEvent::StartSession { now: t(0) });

    assert!(active_view(&m).current_key_choices.is_empty());
}

#[test]
fn the_key_chip_names_the_open_key_as_the_piece_spells_it() {
    let (mut m, id) = building_clair(false);
    clair_mut(&mut m)
        .keys
        .push(key("G flat major").expect("key"));
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    assert_eq!(
        active_view(&m).current_key_label.as_deref(),
        Some("D♭ major")
    );

    switch(&mut m, &id, key("F sharp major"), vec![], 60);

    let view = active_view(&m);
    assert_eq!(view.current_key, key("G flat major"));
    assert_eq!(view.current_key_label.as_deref(), Some("G\u{266d} major"));
}

#[test]
fn an_unkeyed_play_on_a_piece_with_no_written_key_reads_as_its_first_key() {
    let mut m = model();
    keeping_g_and_a(&mut m);
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    let id = entry_id(&m, 0);
    send(&mut m, SessionEvent::StartSession { now: t(0) });

    switch(&mut m, &id, None, vec!["v-dot".to_string()], 60);

    let view = active_view(&m);
    assert_eq!(view.current_key, key("G major"));
    assert_eq!(view.current_key_label.as_deref(), Some("G major"));
}

fn practising_p_in_g_and_a() -> (Model, String) {
    let mut m = model();
    keeping_g_and_a(&mut m);
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    let id = entry_id(&m, 0);
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    (m, id)
}

#[test]
fn the_variation_chip_leaves_the_key_to_its_own_chip() {
    let (mut m, id) = practising_p_in_g_and_a();
    m.items
        .iter_mut()
        .find(|i| i.id == "p")
        .expect("p")
        .variation_ids = vec!["v-dot".to_string()];
    assert_eq!(active_view(&m).current_key, key("G major"));
    assert_eq!(active_view(&m).current_play_label, None, "a fresh play");

    switch(&mut m, &id, key("A major"), vec!["v-dot".to_string()], 60);

    let view = active_view(&m);
    assert_eq!(view.current_key_label.as_deref(), Some("A major"));
    assert_eq!(view.current_play_label.as_deref(), Some("Dotted"));
}

#[test]
fn naming_the_first_key_over_an_unkeyed_play_does_not_split_it() {
    let (mut m, id) = practising_p_in_g_and_a();
    switch(&mut m, &id, None, vec!["v-dot".to_string()], 60);
    assert_eq!(entries(&m)[0].plays.len(), 2);

    switch(&mut m, &id, key("G major"), vec!["v-dot".to_string()], 90);

    assert_eq!(entries(&m)[0].plays.len(), 2);
}

#[test]
fn an_unkeyed_finish_row_on_a_piece_with_no_written_key_reads_as_its_first_key() {
    let mut m = model();
    keeping_g_and_a(&mut m);
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    let entry_id = entry_id(&m, 0);
    send(
        &mut m,
        SessionEvent::SetEntryKeys {
            entry_id,
            keys: vec![None],
        },
    );
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    assert_eq!(active(&m).current_entry().plays[0].key, None);
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(300),
            reading: TempoReading::silent(),
        },
    );

    let row = finish_row(&m);
    assert_eq!(row.key, key("G major"));
    assert_eq!(row.label, "G major");
}

#[test]
fn the_practice_view_with_its_key_choices_round_trips() {
    let (mut m, _) = building_clair(false);
    send(&mut m, SessionEvent::StartSession { now: t(0) });

    crate::domain::types::assert_round_trips(active_view(&m));
}

// ── Pause (#1000) ──

fn paused_at(m: &Model) -> Option<String> {
    active_view(m).paused_at
}

fn next_item(m: &mut Model, at: i64) {
    send(
        m,
        SessionEvent::NextItem {
            now: t(at),
            next_item_started_at: t(at),
            reading: TempoReading::silent(),
        },
    );
}

#[test]
fn a_pause_leaves_its_time_out_with_nothing_to_offer() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::Pause { at: t(60) });
    assert_eq!(paused_at(&m), Some(t(60).to_rfc3339()));

    send(&mut m, SessionEvent::Resume { at: t(420) });
    assert_eq!(paused_at(&m), None);
    assert_eq!(active_view(&m).record.away_offer, None);
    assert_eq!(active_view(&m).current_item_started_at, t(360).to_rfc3339());

    next_item(&mut m, 600);
    assert_eq!(entries(&m)[0].plays[0].seconds, 240);
}

#[test]
fn coming_back_from_the_background_keeps_the_pause() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::Pause { at: t(60) });
    away(&mut m, 100, 200);

    assert_eq!(paused_at(&m), Some(t(60).to_rfc3339()));
    assert_eq!(entries(&m)[0].plays[0].away.len(), 1);
}

#[test]
fn a_pause_on_top_of_time_away_does_nothing() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::WentAway { at: t(60) });
    send(&mut m, SessionEvent::Pause { at: t(70) });

    assert_eq!(paused_at(&m), None);
    assert_eq!(entries(&m)[0].plays[0].away.len(), 1);
}

#[test]
fn moving_on_while_paused_ends_the_pause_and_leaves_it_out() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::Pause { at: t(60) });
    next_item(&mut m, 300);

    let play = &entries(&m)[0].plays[0];
    assert_eq!(play.seconds, 60);
    assert_eq!(play.away[0].back_at, Some(t(300)));
}

#[test]
fn a_paused_session_reopens_paused_with_its_time_after_a_crash() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::Pause { at: t(120) });
    let saved = active(&m).clone();

    let mut fresh = model();
    send(
        &mut fresh,
        SessionEvent::RecoverSession {
            session: saved,
            now: t(5000),
        },
    );
    assert_eq!(paused_at(&fresh), Some(t(120).to_rfc3339()));
    assert_eq!(
        active_view(&fresh).current_item_started_at,
        t(0).to_rfc3339()
    );

    send(&mut fresh, SessionEvent::Resume { at: t(5060) });
    assert_eq!(
        active_view(&fresh).current_item_started_at,
        t(4940).to_rfc3339()
    );
    next_item(&mut fresh, 5100);
    assert_eq!(entries(&fresh)[0].plays[0].seconds, 160);
}

fn recover(m: &Model, now: i64) -> Model {
    let saved = active(m).clone();
    let mut fresh = model();
    send(
        &mut fresh,
        SessionEvent::RecoverSession {
            session: saved,
            now: t(now),
        },
    );
    fresh
}

fn with_length(m: &mut Model, mins: u16) {
    if let SessionStatus::Active(active) = &mut m.session_status {
        active.length_mins = Some(mins);
    }
}

#[test]
fn the_session_end_keeps_the_crash_as_paused_time() {
    let mut m = practising_q();
    with_length(&mut m, 30);
    send(&mut m, SessionEvent::Pause { at: t(60) });
    let mut fresh = recover(&m, 1000);
    send(&mut fresh, SessionEvent::Resume { at: t(1060) });

    assert_eq!(
        active_view(&fresh).ends_at,
        Some((t(1800) + chrono::Duration::seconds(1000)).to_rfc3339())
    );
}

#[test]
fn an_earlier_pause_is_not_taken_twice_after_a_crash() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::Pause { at: t(50) });
    send(&mut m, SessionEvent::Resume { at: t(60) });
    send(&mut m, SessionEvent::Pause { at: t(100) });
    let mut fresh = recover(&m, 100);
    send(&mut fresh, SessionEvent::Resume { at: t(110) });
    next_item(&mut fresh, 140);

    assert_eq!(entries(&fresh)[0].plays[0].seconds, 120);
}

#[test]
fn time_away_left_out_is_not_taken_twice_after_a_paused_crash() {
    let mut m = practising_q();
    away(&mut m, 500, 600);
    send(&mut m, SessionEvent::LeaveAwayOut);
    send(&mut m, SessionEvent::Pause { at: t(700) });
    let mut fresh = recover(&m, 720);
    send(&mut fresh, SessionEvent::Resume { at: t(780) });
    next_item(&mut fresh, 900);

    assert_eq!(entries(&fresh)[0].plays[0].seconds, 720);
}

fn switch_to_dotted(m: &mut Model, at: i64) {
    let id = entry_id(m, 0);
    send(
        m,
        SessionEvent::SwitchPlay {
            entry_id: id,
            key: None,
            variation_ids: vec!["v-dot".to_string()],
            now: t(at),
            reading: TempoReading::silent(),
        },
    );
}

#[test]
fn switching_the_way_while_paused_stays_paused() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::Pause { at: t(60) });
    switch_to_dotted(&mut m, 300);

    assert_eq!(entries(&m)[0].plays[0].seconds, 60);
    assert_eq!(paused_at(&m), Some(t(300).to_rfc3339()));
    send(&mut m, SessionEvent::Resume { at: t(400) });
    next_item(&mut m, 500);
    assert_eq!(entries(&m)[0].plays[1].seconds, 100);
}

#[test]
fn switching_the_way_while_playing_opens_no_pause() {
    let mut m = practising_q();
    switch_to_dotted(&mut m, 300);

    assert_eq!(paused_at(&m), None);
    assert!(entries(&m)[0].plays[1].away.is_empty());
}

#[test]
fn a_pause_after_keeping_time_away_counts_that_time_as_practice() {
    let mut m = practising_q();
    away(&mut m, 100, 400);
    assert!(active_view(&m).can_pause);

    send(&mut m, SessionEvent::Pause { at: t(410) });
    send(&mut m, SessionEvent::Resume { at: t(470) });
    next_item(&mut m, 600);
    assert_eq!(entries(&m)[0].plays[0].seconds, 540);
}

#[test]
fn resume_stays_available_at_the_time_away_cap() {
    let mut m = practising_q();
    for i in 0..validation::MAX_TIMES_AWAY as i64 - 1 {
        send(&mut m, SessionEvent::Pause { at: t(i * 10) });
        send(&mut m, SessionEvent::Resume { at: t(i * 10 + 5) });
    }
    send(&mut m, SessionEvent::Pause { at: t(1000) });

    assert!(active_view(&m).can_pause);
    send(&mut m, SessionEvent::Resume { at: t(1010) });
    assert_eq!(paused_at(&m), None);
}

#[test]
fn a_corrupt_left_out_gap_keeps_the_planned_end() {
    let mut m = practising_q();
    with_length(&mut m, 30);
    if let SessionStatus::Active(active) = &mut m.session_status {
        active.entries[0].plays[0].away.push(Away {
            left_at: DateTime::<Utc>::MIN_UTC,
            back_at: Some(DateTime::<Utc>::MAX_UTC),
            left_out: true,
        });
    }

    assert_eq!(active_view(&m).ends_at, Some(t(1800).to_rfc3339()));
}

#[test]
fn resume_does_not_end_time_in_the_background() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::WentAway { at: t(60) });
    send(&mut m, SessionEvent::Resume { at: t(100) });

    assert_eq!(entries(&m)[0].plays[0].away[0].back_at, None);
}

#[test]
fn resume_with_no_pause_does_nothing() {
    let mut m = practising_q();
    away(&mut m, 10, 20);
    send(&mut m, SessionEvent::Resume { at: t(100) });

    assert_eq!(entries(&m)[0].plays[0].away[0].back_at, Some(t(20)));
}

#[test]
fn a_pause_cannot_begin_before_the_play() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::Pause { at: t(-30) });

    assert_eq!(paused_at(&m), Some(t(0).to_rfc3339()));
}

#[test]
fn a_resume_cannot_end_before_the_pause() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::Pause { at: t(60) });
    send(&mut m, SessionEvent::Resume { at: t(30) });

    assert_eq!(entries(&m)[0].plays[0].away[0].back_at, Some(t(60)));
}

#[test]
fn skipping_while_paused_starts_the_next_item_playing() {
    let mut m = building(&["p", "q"]);
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    send(&mut m, SessionEvent::Pause { at: t(2) });
    send(&mut m, SessionEvent::SkipItem { now: t(300) });

    assert!(entries(&m)[0].plays.is_empty());
    assert_eq!(paused_at(&m), None);
    assert!(active_view(&m).can_pause);
}

#[test]
fn skipping_while_paused_keeps_only_the_time_played() {
    let mut m = building(&["p", "q"]);
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    send(&mut m, SessionEvent::Pause { at: t(60) });
    send(&mut m, SessionEvent::SkipItem { now: t(300) });

    assert_eq!(entries(&m)[0].plays.len(), 1);
    assert_eq!(entries(&m)[0].plays[0].seconds, 60);
}

#[test]
fn the_session_end_moves_later_by_the_paused_time() {
    let mut m = practising_q();
    if let SessionStatus::Active(active) = &mut m.session_status {
        active.length_mins = Some(30);
    }
    send(&mut m, SessionEvent::Pause { at: t(60) });
    send(&mut m, SessionEvent::Resume { at: t(420) });

    assert_eq!(
        active_view(&m).ends_at,
        Some((t(1800) + chrono::Duration::seconds(360)).to_rfc3339())
    );
}

#[test]
fn pause_is_unavailable_while_the_sheet_is_up() {
    let mut m = practising_q();
    assert!(active_view(&m).can_pause);
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(300),
            reading: TempoReading::silent(),
        },
    );

    assert!(!active_view(&m).can_pause);
    send(&mut m, SessionEvent::Pause { at: t(310) });
    assert!(entries(&m)[0].plays[0].away.is_empty());
}

#[test]
fn pause_is_unavailable_at_the_time_away_cap() {
    let mut m = practising_q();
    for i in 0..validation::MAX_TIMES_AWAY as i64 {
        send(&mut m, SessionEvent::Pause { at: t(i * 10) });
        send(&mut m, SessionEvent::Resume { at: t(i * 10 + 5) });
    }

    assert!(!active_view(&m).can_pause);
    send(&mut m, SessionEvent::Pause { at: t(1000) });
    assert_eq!(paused_at(&m), None);
}

#[test]
fn a_paused_view_round_trips_on_ffi_bincode_wire() {
    let mut m = practising_q();
    send(&mut m, SessionEvent::Pause { at: t(60) });
    let view = active_view(&m);
    assert!(view.paused_at.is_some());
    crate::domain::types::assert_round_trips(view);
}

// ── Back from item complete (#3116) ──

fn sheet_up_after_dotted(m: &mut Model) {
    let id = entry_id(m, 0);
    send(
        m,
        SessionEvent::SwitchPlay {
            entry_id: id,
            key: crate::domain::key::Key::parse("D major"),
            variation_ids: vec!["v-dot".to_string()],
            now: t(100),
            reading: TempoReading::silent(),
        },
    );
    send(
        m,
        SessionEvent::PrepareReflection {
            now: t(300),
            reading: sounding(90),
        },
    );
}

fn saves(m: &mut Model, event: SessionEvent) -> usize {
    let mut cmd = Intrada.update(Event::Session(event), m);
    cmd.effects()
        .filter(|e| {
            matches!(e, crate::app::Effect::App(req)
                if matches!(req.operation, crate::app::AppEffect::SaveSessionInProgress(_)))
        })
        .count()
}

#[test]
fn going_back_drops_the_draft_and_reopens_the_same_way() {
    let mut m = practising_q();
    sheet_up_after_dotted(&mut m);
    send(
        &mut m,
        SessionEvent::UpdateReflectionDraft {
            answers: ReflectionAnswers {
                note: "rushed".to_string(),
                ..ReflectionAnswers::default()
            },
        },
    );

    let saved = saves(&mut m, SessionEvent::ResumeFromReflection { now: t(400) });

    let plays = &entries(&m)[0].plays;
    let reopened = plays.last().expect("a play");
    assert_eq!(active(&m).reflection, None);
    assert_eq!(saved, 1);
    assert_eq!(plays.len(), 3);
    assert_eq!(
        (reopened.key, reopened.variation_ids.clone()),
        (
            crate::domain::key::Key::parse("D major"),
            vec!["v-dot".to_string()]
        )
    );
    assert_eq!((reopened.started_at, reopened.seconds), (t(400), 0));
    assert_eq!((plays[1].seconds, plays[1].achieved_tempo), (200, Some(90)));
}

#[test]
fn going_back_without_a_sheet_changes_nothing() {
    let mut m = practising_q();
    let before = active(&m).clone();

    let saved = saves(&mut m, SessionEvent::ResumeFromReflection { now: t(400) });

    assert_eq!((active(&m), saved), (&before, 0));
    assert_eq!(m.last_error, None);
}

#[test]
fn going_back_outside_a_practice_changes_nothing() {
    let mut m = building(&["q"]);
    let before = building_view(&m);

    send(&mut m, SessionEvent::ResumeFromReflection { now: t(400) });

    assert_eq!(building_view(&m), before);
    assert_eq!(m.last_error, None);
}

#[test]
fn the_time_on_the_sheet_is_not_shown_as_practice() {
    let mut m = practising_q();
    sheet_up_after_dotted(&mut m);

    send(&mut m, SessionEvent::ResumeFromReflection { now: t(400) });

    assert_eq!(active_view(&m).current_item_started_at, t(100).to_rfc3339());
    assert_eq!(active(&m).current_item_started_at, t(100));
}

#[test]
fn finishing_after_going_back_counts_only_the_played_time() {
    let mut m = building(&["q", "p"]);
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    sheet_up_after_dotted(&mut m);
    send(&mut m, SessionEvent::ResumeFromReflection { now: t(400) });
    send(
        &mut m,
        SessionEvent::NextItem {
            now: t(500),
            next_item_started_at: t(500),
            reading: TempoReading::silent(),
        },
    );

    let entry = &entries(&m)[0];
    let plays: Vec<u64> = entry.plays.iter().map(|p| p.seconds).collect();
    assert_eq!((entry.duration_secs, plays), (400, vec![100, 200, 100]));
    assert_eq!(entry.status, EntryStatus::Completed);
}

#[test]
fn the_sheet_after_going_back_stamps_only_the_played_time() {
    let mut m = practising_q();
    sheet_up_after_dotted(&mut m);
    send(&mut m, SessionEvent::ResumeFromReflection { now: t(400) });
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(460),
            reading: TempoReading::silent(),
        },
    );
    send(
        &mut m,
        SessionEvent::NextItem {
            now: t(460),
            next_item_started_at: t(900),
            reading: TempoReading::silent(),
        },
    );

    let SessionStatus::Summary(summary) = &m.session_status else {
        panic!("expected Summary");
    };
    assert_eq!(summary.entries[0].duration_secs, 360);
}

#[test]
fn going_straight_back_neither_loses_nor_adds_time() {
    let mut m = practising_q();
    sheet_up_after_dotted(&mut m);
    send(&mut m, SessionEvent::ResumeFromReflection { now: t(300) });
    send(
        &mut m,
        SessionEvent::NextItem {
            now: t(302),
            next_item_started_at: t(302),
            reading: TempoReading::silent(),
        },
    );

    let SessionStatus::Summary(summary) = &m.session_status else {
        panic!("expected Summary");
    };
    let plays: Vec<u64> = summary.entries[0].plays.iter().map(|p| p.seconds).collect();
    assert_eq!(
        (summary.entries[0].duration_secs, plays),
        (302, vec![100, 200])
    );
}

#[test]
fn going_back_on_a_full_item_keeps_the_sheet() {
    let mut m = practising_q();
    let id = entry_id(&m, 0);
    for i in 1..validation::MAX_PLAYS_PER_ENTRY as i64 {
        let variation_ids = if i % 2 == 1 {
            vec!["v-dot".to_string()]
        } else {
            vec![]
        };
        send(
            &mut m,
            SessionEvent::SwitchPlay {
                entry_id: id.clone(),
                key: None,
                variation_ids,
                now: t(i * 10),
                reading: TempoReading::silent(),
            },
        );
    }
    send(
        &mut m,
        SessionEvent::PrepareReflection {
            now: t(1000),
            reading: TempoReading::silent(),
        },
    );
    assert_eq!(entries(&m)[0].plays.len(), validation::MAX_PLAYS_PER_ENTRY);

    send(&mut m, SessionEvent::ResumeFromReflection { now: t(1100) });

    assert!(active(&m).reflection.is_some());
    assert_eq!(entries(&m)[0].plays.len(), validation::MAX_PLAYS_PER_ENTRY);
    assert!(m.last_error.is_some());
}

// ── Several keys for one item (#3104) ──

fn key_of(name: &str) -> Option<crate::domain::key::Key> {
    crate::domain::key::Key::parse(name)
}

fn tick_keys(m: &mut Model, id: &str, keys: &[Option<crate::domain::key::Key>]) {
    send(
        m,
        SessionEvent::SetEntryKeys {
            entry_id: id.to_string(),
            keys: keys.to_vec(),
        },
    );
}

fn chosen_labels(m: &Model, id: &str) -> Vec<String> {
    building_view(m)
        .entry_keys
        .iter()
        .find(|k| k.entry_id == id)
        .expect("keys listed")
        .chosen
        .iter()
        .map(|k| k.label.clone())
        .collect()
}

fn tap_key(m: &mut Model, id: &str, tapped: Option<crate::domain::key::Key>) {
    let mut keys: Vec<Option<crate::domain::key::Key>> = building_view(m)
        .entry_keys
        .iter()
        .find(|k| k.entry_id == id)
        .expect("keys listed")
        .chosen
        .iter()
        .map(|k| k.key)
        .collect();
    match keys.iter().position(|k| *k == tapped) {
        Some(at) => {
            keys.remove(at);
        }
        None => keys.push(tapped),
    }
    tick_keys(m, id, &keys);
}

fn tapping_c_g_and_d_gives_three(mut m: Model, id: &str) {
    assert!(
        chosen_labels(&m, id).is_empty(),
        "a fresh item ticks nothing"
    );
    for name in ["C major", "G major", "D major"] {
        tap_key(&mut m, id, key_of(name));
    }

    let three = ["C major", "G major", "D major"];
    assert_eq!(
        entries(&m)[0].plan.keys,
        three.map(|k| key_of(k).expect("key"))
    );
    assert_eq!(chosen_labels(&m, id), three);
    assert_eq!(building_view(&m).entries[0].plan_tags, three);
}

#[test]
fn tapping_three_keys_on_a_fresh_written_key_item_plans_exactly_those_three() {
    let (mut m, id) = building_clair(false);
    clair_mut(&mut m).keys.push(key("G major").expect("key"));
    tapping_c_g_and_d_gives_three(m, &id);
}

#[test]
fn tapping_three_keys_on_a_fresh_item_with_no_written_key_plans_exactly_those_three() {
    let mut m = model();
    let mut items: Vec<Item> = m.items.iter().cloned().collect();
    items.iter_mut().find(|i| i.id == "p").expect("p").keys =
        ["A major", "C major", "G major", "D major"]
            .map(|k| key(k).expect("key"))
            .to_vec();
    m.items = items.into();
    send(&mut m, SessionEvent::StartBuilding);
    send(
        &mut m,
        SessionEvent::AddToSetlist {
            item_id: "p".to_string(),
        },
    );
    assert_eq!(entries(&m)[0].plan.key, key("A major"));
    let id = entry_id(&m, 0);
    tapping_c_g_and_d_gives_three(m, &id);
}

#[test]
fn one_tapped_key_stays_ticked_and_a_second_tap_adds_to_it() {
    let (mut m, id) = building_clair(false);
    tap_key(&mut m, &id, key_of("D major"));

    let plan = &entries(&m)[0].plan;
    assert_eq!(plan.keys, [key_of("D major").expect("key")]);
    assert_eq!(plan.key, key_of("D major"));
    assert_eq!(chosen_labels(&m, &id), ["D major"]);
    assert_eq!(building_view(&m).entries[0].plan_tags, ["D major"]);

    tap_key(&mut m, &id, key_of("C major"));
    assert_eq!(chosen_labels(&m, &id), ["D major", "C major"]);
    assert_eq!(entries(&m)[0].plan.key, key_of("D major"));

    tap_key(&mut m, &id, key_of("D major"));
    tap_key(&mut m, &id, key_of("C major"));
    let plan = &entries(&m)[0].plan;
    assert!(plan.keys.is_empty());
    assert_eq!(plan.key, None);
    assert!(chosen_labels(&m, &id).is_empty());
}

#[test]
fn several_ticked_keys_are_kept_in_order_and_the_first_opens_the_play() {
    let (mut m, id) = building_clair(false);
    tick_keys(&mut m, &id, &[key_of("C major"), key_of("D major")]);

    let plan = &entries(&m)[0].plan;
    assert_eq!(
        plan.keys,
        [key_of("C major").unwrap(), key_of("D major").unwrap()]
    );
    assert_eq!(plan.key, key_of("C major"));
    assert_eq!(chosen_labels(&m, &id), ["C major", "D major"]);
    assert_eq!(
        building_view(&m).entries[0].plan_tags,
        ["C major", "D major"]
    );
}

#[test]
fn a_key_ticked_twice_counts_once() {
    let (mut m, id) = building_clair(false);
    tick_keys(
        &mut m,
        &id,
        &[key_of("D major"), key_of("C major"), key_of("D major")],
    );

    assert_eq!(entries(&m)[0].plan.keys.len(), 2);
    assert_eq!(chosen_labels(&m, &id), ["D major", "C major"]);
}

#[test]
fn the_written_key_can_be_ticked_with_others() {
    let (mut m, id) = building_clair(false);
    tick_keys(&mut m, &id, &[None, key_of("D major")]);

    let plan = &entries(&m)[0].plan;
    assert_eq!(plan.key, None);
    assert_eq!(plan.keys.len(), 2);
    assert_eq!(chosen_labels(&m, &id), ["D♭ major", "D major"]);
    assert_eq!(
        building_view(&m).entries[0].plan_tags,
        ["D♭ major", "D major"]
    );
}

#[test]
fn unticking_every_key_falls_back_to_the_written_key_with_no_pill() {
    let (mut m, id) = building_clair(false);
    tick_keys(&mut m, &id, &[key_of("C major"), key_of("D major")]);
    tick_keys(&mut m, &id, &[]);

    let plan = &entries(&m)[0].plan;
    assert!(plan.keys.is_empty());
    assert_eq!(plan.key, None);
    assert!(chosen_labels(&m, &id).is_empty());
    assert!(building_view(&m).entries[0].plan_tags.is_empty());
}

#[test]
fn the_written_key_ticked_alone_stays_ticked_with_its_pill() {
    let (mut m, id) = building_clair(false);
    tick_keys(&mut m, &id, &[None]);

    let plan = &entries(&m)[0].plan;
    assert_eq!(plan.keys, [key_of("D flat major").expect("key")]);
    assert_eq!(plan.key, None);
    assert_eq!(chosen_labels(&m, &id), ["D♭ major"]);
    assert_eq!(building_view(&m).entries[0].plan_tags, ["D♭ major"]);

    tick_keys(&mut m, &id, &[]);
    let plan = &entries(&m)[0].plan;
    assert!(plan.keys.is_empty());
    assert_eq!(plan.key, None);
    assert!(chosen_labels(&m, &id).is_empty());
    assert!(building_view(&m).entries[0].plan_tags.is_empty());
}

#[test]
fn tapping_the_written_key_then_c_plans_both() {
    let (mut m, id) = building_clair(false);
    assert!(chosen_labels(&m, &id).is_empty());

    tap_key(&mut m, &id, None);
    tap_key(&mut m, &id, key_of("C major"));

    let plan = &entries(&m)[0].plan;
    assert_eq!(
        plan.keys,
        [
            key_of("D flat major").expect("key"),
            key_of("C major").expect("key")
        ]
    );
    assert_eq!(plan.key, None);
    assert_eq!(chosen_labels(&m, &id), ["D♭ major", "C major"]);
    assert_eq!(
        building_view(&m).entries[0].plan_tags,
        ["D♭ major", "C major"]
    );
}

#[test]
fn last_time_in_the_written_key_ticks_the_written_key() {
    let (mut m, id) = building_clair(false);
    m.sessions = vec![saved_session_playing(
        "clair",
        PlayWay {
            variation_ids: vec!["v-dot".to_string()],
            ..PlayWay::default()
        },
        t(-100_000),
    )]
    .into();
    tick_keys(&mut m, &id, &[key_of("C major"), key_of("D major")]);

    send(
        &mut m,
        SessionEvent::ApplyLastTime {
            entry_id: id.clone(),
        },
    );

    let plan = &entries(&m)[0].plan;
    assert_eq!(plan.key, None);
    assert_eq!(plan.keys, [key_of("D flat major").expect("key")]);
    assert_eq!(chosen_labels(&m, &id), ["D♭ major"]);
}

#[test]
fn last_time_replaces_the_ticked_keys_with_its_one_key() {
    let (mut m, id) = building_clair(false);
    let mut saved = saved_session_playing("clair", PlayWay::default(), t(-100_000));
    saved.entries[0].plays[0].key = key_of("D major");
    m.sessions = vec![saved].into();
    tick_keys(&mut m, &id, &[key_of("C major")]);

    send(
        &mut m,
        SessionEvent::ApplyLastTime {
            entry_id: id.clone(),
        },
    );

    let plan = &entries(&m)[0].plan;
    assert_eq!(plan.key, key_of("D major"));
    assert_eq!(plan.keys, [key_of("D major").expect("key")]);
    assert_eq!(chosen_labels(&m, &id), ["D major"]);
    assert_eq!(building_view(&m).entries[0].plan_tags, ["D major"]);

    tap_key(&mut m, &id, key_of("C major"));
    assert_eq!(chosen_labels(&m, &id), ["D major", "C major"]);
    tap_key(&mut m, &id, key_of("C major"));
    send(&mut m, SessionEvent::StartSession { now: t(0) });
    assert!(
        Intrada
            .view(&m)
            .active_session
            .expect("active view")
            .key_shares
            .len()
            <= 1
    );
}

#[test]
fn ticked_keys_all_reach_the_player() {
    let (mut m, id) = building_clair(false);
    tick_keys(
        &mut m,
        &id,
        &[key_of("C major"), key_of("G major"), key_of("D major")],
    );
    send(
        &mut m,
        SessionEvent::SetEntryDuration {
            entry_id: id,
            duration_secs: Some(540),
        },
    );
    send(&mut m, SessionEvent::StartSession { now: t(0) });

    let view = Intrada.view(&m).active_session.expect("active view");
    let labels: Vec<&str> = view.key_shares.iter().map(|s| s.label.as_str()).collect();
    assert_eq!(labels, ["C major", "G major", "D major"]);
}

#[test]
fn a_key_event_for_a_missing_entry_changes_nothing() {
    let (mut m, _) = building_clair(false);
    tick_keys(&mut m, "nope", &[key_of("C major")]);
    assert!(entries(&m)[0].plan.keys.is_empty());
}

#[test]
fn the_new_event_and_view_field_cross_the_bridge() {
    use crate::domain::types::assert_round_trips;

    assert_round_trips(Event::Session(SessionEvent::SetEntryKeys {
        entry_id: "e".to_string(),
        keys: vec![None, key_of("G major")],
    }));

    let (mut m, id) = building_clair(false);
    tick_keys(&mut m, &id, &[None, key_of("C major")]);
    let view = building_view(&m);
    assert!(!view.entry_keys[0].chosen.is_empty());
    assert_round_trips(view.entry_keys[0].clone());
    assert_round_trips(view);
}
