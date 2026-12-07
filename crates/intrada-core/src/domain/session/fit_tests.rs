use super::*;
use crate::app::{Event, Intrada};
use crate::domain::item::Item;
use crate::domain::types::assert_round_trips;
use crate::model::{FitOffer, FitState, FitView};
use crux_core::App;

fn now() -> DateTime<Utc> {
    DateTime::<Utc>::from_timestamp(1_790_000_000, 0).expect("in range")
}

fn send(m: &mut Model, event: SessionEvent) {
    let _ = Intrada.update(Event::Session(event), m);
}

fn exercise(id: &str, title: &str) -> Item {
    let mut item = Item::fixture(id);
    item.title = title.to_string();
    item.kind = ItemKind::Exercise;
    item
}

/// Four items never played, so each is 10 usual minutes and ranks by title.
fn building(length_mins: u16) -> Model {
    let mut m = Model {
        items: vec![
            exercise("a", "Arpeggios"),
            exercise("b", "Broken chords"),
            exercise("c", "Chromatic scale"),
            exercise("d", "Dominant sevenths"),
        ]
        .into(),
        ..Default::default()
    };
    send(&mut m, SessionEvent::StartBuilding);
    send(&mut m, SessionEvent::SetSessionLength { length_mins });
    m
}

fn add_timed(m: &mut Model, item_id: &str, minutes: Option<u32>) {
    send(
        m,
        SessionEvent::AddToSetlist {
            item_id: item_id.to_string(),
        },
    );
    let entry_id = entries(m).last().expect("added").id.clone();
    send(
        m,
        SessionEvent::SetEntryDuration {
            entry_id,
            duration_secs: minutes.map(|mins| mins * 60),
        },
    );
}

fn entries(m: &Model) -> Vec<SetlistEntry> {
    match &m.session_status {
        SessionStatus::Building(b) => b.entries.clone(),
        other => panic!("not building: {other:?}"),
    }
}

fn planned(m: &Model) -> Vec<(String, Option<u32>)> {
    entries(m)
        .into_iter()
        .map(|e| (e.plan.item_id, e.plan.duration_secs.map(|s| s / 60)))
        .collect()
}

fn fit(m: &Model) -> Option<FitView> {
    Intrada.view(m).building_setlist.expect("building view").fit
}

fn row(id: &str, minutes: Option<u32>) -> (String, Option<u32>) {
    (id.to_string(), minutes)
}

#[test]
fn a_full_plan_with_one_more_item_reads_over_and_trims_back_to_the_length() {
    let mut m = building(60);
    add_timed(&mut m, "a", Some(60));
    add_timed(&mut m, "b", Some(12));

    let over = fit(&m).expect("fit");
    assert_eq!(over.summary, "72 of 60 min");
    assert_eq!(over.state, FitState::Over);
    assert_eq!(
        over.offers,
        [FitOffer::SetLengthToPlan, FitOffer::TrimToFit]
    );

    send(&mut m, SessionEvent::TrimToFit);

    assert_eq!(m.last_error, None);
    assert_eq!(planned(&m), [row("a", Some(50)), row("b", Some(10))]);
    let fitted = fit(&m).expect("fit");
    assert_eq!(fitted.used_mins, 60);
    assert_eq!(fitted.state, FitState::Exact);
    assert!(fitted.offers.is_empty());
}

#[test]
fn trim_leaves_a_plan_that_is_not_over_alone() {
    let mut m = building(60);
    add_timed(&mut m, "a", Some(15));

    send(&mut m, SessionEvent::TrimToFit);

    assert_eq!(m.last_error, None);
    assert_eq!(planned(&m), [row("a", Some(15))]);
}

#[test]
fn a_short_plan_offers_fill_and_stretch_and_stretch_fills_the_length() {
    let mut m = building(60);
    add_timed(&mut m, "a", Some(10));
    add_timed(&mut m, "b", Some(5));
    add_timed(&mut m, "c", None);

    let under = fit(&m).expect("fit");
    assert_eq!(under.summary, "15 of 60 min, plus 1 untimed");
    assert_eq!(under.state, FitState::Under);
    assert_eq!(
        under.offers,
        [FitOffer::FillWithSuggestions, FitOffer::StretchToFit]
    );

    send(&mut m, SessionEvent::StretchToFit);

    assert_eq!(
        planned(&m),
        [row("a", Some(40)), row("b", Some(20)), row("c", None)]
    );
}

#[test]
fn stretch_stops_at_sixty_minutes_a_row() {
    let mut m = building(120);
    add_timed(&mut m, "a", Some(45));

    send(&mut m, SessionEvent::StretchToFit);

    assert_eq!(planned(&m), [row("a", Some(60))]);
    assert_eq!(
        fit(&m).expect("fit").offers,
        [FitOffer::FillWithSuggestions]
    );
}

#[test]
fn fill_adds_ranked_items_not_yet_planned_while_they_fit() {
    let mut m = building(25);
    add_timed(&mut m, "a", Some(10));

    send(&mut m, SessionEvent::FillWithSuggestions { now: now() });

    assert_eq!(m.last_error, None);
    assert_eq!(planned(&m), [row("a", Some(10)), row("b", Some(10))]);
}

#[test]
fn fill_adds_nothing_when_nothing_fits_and_is_then_not_offered() {
    let mut m = building(15);
    add_timed(&mut m, "a", Some(10));

    assert_eq!(fit(&m).expect("fit").offers, [FitOffer::StretchToFit]);

    send(&mut m, SessionEvent::FillWithSuggestions { now: now() });

    assert_eq!(planned(&m), [row("a", Some(10))]);
}

#[test]
fn the_fit_events_are_refused_outside_the_builder() {
    let mut m = Model::default();
    for event in [
        SessionEvent::TrimToFit,
        SessionEvent::StretchToFit,
        SessionEvent::FillWithSuggestions { now: now() },
        SessionEvent::SetLengthToPlan,
    ] {
        m.last_error = None;
        send(&mut m, event);
        assert_eq!(
            m.last_error.as_deref(),
            Some("A plan can only be fitted while building")
        );
        assert!(matches!(m.session_status, SessionStatus::Idle));
    }
}

#[test]
fn the_fit_events_and_view_round_trip_on_ffi_bincode_wire() {
    assert_round_trips(Event::Session(SessionEvent::TrimToFit));
    assert_round_trips(Event::Session(SessionEvent::StretchToFit));
    assert_round_trips(Event::Session(SessionEvent::DropLastItem));
    assert_round_trips(Event::Session(SessionEvent::SetLengthToPlan));
    assert_round_trips(Event::Session(SessionEvent::FillWithSuggestions {
        now: now(),
    }));
    for state in [FitState::Under, FitState::Exact, FitState::Over] {
        assert_round_trips(state);
    }
    for offer in [
        FitOffer::FillWithSuggestions,
        FitOffer::StretchToFit,
        FitOffer::TrimToFit,
        FitOffer::DropLastItem,
        FitOffer::SetLengthToPlan,
    ] {
        assert_round_trips(offer);
    }
    assert_round_trips(FitView {
        used_mins: 72,
        length_mins: 60,
        state: FitState::Over,
        summary: "72 of 60 min, plus 2 untimed".to_string(),
        offers: vec![FitOffer::SetLengthToPlan, FitOffer::TrimToFit],
        state_line: "12 min over".to_string(),
    });
}

#[test]
fn set_length_to_plan_makes_the_session_as_long_as_the_plan_and_keeps_the_rows() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(15));
    add_timed(&mut m, "b", Some(6));
    add_timed(&mut m, "c", None);

    send(&mut m, SessionEvent::SetLengthToPlan);

    assert_eq!(m.last_error, None);
    assert_eq!(
        planned(&m),
        [row("a", Some(15)), row("b", Some(6)), row("c", None)]
    );
    let fitted = fit(&m).expect("fit");
    assert_eq!(fitted.length_mins, 21);
    assert_eq!(fitted.state, FitState::Exact);
    assert_eq!(
        Intrada
            .view(&m)
            .building_setlist
            .expect("building")
            .start_title,
        "Start session \u{b7} 21 min"
    );
}

#[test]
fn set_length_to_plan_leaves_a_plan_that_is_not_over_alone() {
    let mut m = building(30);
    add_timed(&mut m, "a", Some(15));

    send(&mut m, SessionEvent::SetLengthToPlan);

    assert_eq!(m.last_error, None);
    assert_eq!(fit(&m).expect("fit").length_mins, 30);
}

#[test]
fn a_plan_longer_than_the_longest_session_is_not_offered_its_own_length() {
    let mut m = building(120);
    add_timed(&mut m, "a", Some(60));
    add_timed(&mut m, "b", Some(60));
    add_timed(&mut m, "c", Some(1));

    assert_eq!(fit(&m).expect("fit").offers, [FitOffer::TrimToFit]);

    send(&mut m, SessionEvent::SetLengthToPlan);

    assert_eq!(fit(&m).expect("fit").length_mins, 120);
}

#[test]
fn a_plan_at_the_longest_session_is_offered_its_own_length() {
    let mut m = building(119);
    add_timed(&mut m, "a", Some(60));
    add_timed(&mut m, "b", Some(60));

    assert_eq!(
        fit(&m).expect("fit").offers,
        [FitOffer::SetLengthToPlan, FitOffer::TrimToFit]
    );
}

#[test]
fn an_over_plan_of_one_minute_rows_offers_only_its_own_length() {
    let mut m = building(10);
    for id in ["a", "b", "c", "d"] {
        add_timed(&mut m, id, Some(1));
    }
    let SessionStatus::Building(b) = &mut m.session_status else {
        panic!("not building");
    };
    let one = b.entries[0].clone();
    for i in 0..7 {
        let mut extra = one.clone();
        extra.id = format!("extra-{i}");
        b.entries.push(extra);
    }

    assert_eq!(fit(&m).expect("fit").offers, [FitOffer::SetLengthToPlan]);
}

fn start(m: &mut Model) -> ActiveSession {
    send(m, SessionEvent::StartSession { now: now() });
    match &m.session_status {
        SessionStatus::Active(a) => (**a).clone(),
        other => panic!("not active: {other:?}"),
    }
}

fn played(active: &ActiveSession) -> Vec<(String, Option<u32>)> {
    active
        .entries
        .iter()
        .map(|e| (e.plan.item_id.clone(), e.plan.duration_secs.map(|s| s / 60)))
        .collect()
}

#[test]
fn start_trims_an_over_plan_to_the_session_length_and_leaves_untimed_rows_alone() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(15));
    add_timed(&mut m, "b", None);
    add_timed(&mut m, "c", Some(6));

    let active = start(&mut m);

    assert_eq!(
        played(&active),
        [row("a", Some(8)), row("b", None), row("c", Some(2))]
    );
    assert_eq!(active.length_mins, Some(10));
}

/// Times as an add fills them in: nobody set them by hand (#3111).
fn untouched(m: &mut Model) {
    let SessionStatus::Building(b) = &mut m.session_status else {
        panic!("not building");
    };
    b.hand_timed.clear();
}

#[test]
fn start_stretches_an_untouched_under_plan_to_the_session_length() {
    let mut m = building(30);
    add_timed(&mut m, "a", Some(10));
    add_timed(&mut m, "b", Some(5));
    untouched(&mut m);

    let active = start(&mut m);

    assert_eq!(played(&active), [row("a", Some(20)), row("b", Some(10))]);
}

fn set_secs(m: &mut Model, secs: &[u32]) {
    let SessionStatus::Building(b) = &mut m.session_status else {
        panic!("not building");
    };
    for (entry, &secs) in b.entries.iter_mut().zip(secs) {
        entry.plan.duration_secs = Some(secs);
    }
}

fn played_secs(active: &ActiveSession) -> Vec<Option<u32>> {
    active
        .entries
        .iter()
        .map(|e| e.plan.duration_secs)
        .collect()
}

#[test]
fn start_leaves_an_under_plan_alone_when_a_row_is_untimed() {
    let mut m = building(30);
    add_timed(&mut m, "a", Some(10));
    add_timed(&mut m, "b", None);
    add_timed(&mut m, "c", Some(5));

    let active = start(&mut m);

    assert_eq!(
        played(&active),
        [row("a", Some(10)), row("b", None), row("c", Some(5))]
    );
    assert_eq!(active.length_mins, Some(30));
}

#[test]
fn start_keeps_a_plan_exact_to_the_second_even_when_its_minutes_round_over() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(6));
    add_timed(&mut m, "b", Some(5));
    set_secs(&mut m, &[330, 270]);

    let active = start(&mut m);

    assert_eq!(played_secs(&active), [Some(330), Some(270)]);
    assert_eq!(active.length_mins, Some(10));
}

#[test]
fn start_stretches_a_plan_whose_minutes_round_to_the_length_but_fall_short() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(5));
    add_timed(&mut m, "b", Some(5));
    set_secs(&mut m, &[270, 270]);
    untouched(&mut m);

    let active = start(&mut m);

    assert_eq!(played_secs(&active), [Some(300), Some(300)]);
}

#[test]
fn start_trims_a_row_a_few_seconds_over_to_the_length() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(10));
    set_secs(&mut m, &[610]);

    let active = start(&mut m);

    assert_eq!(played_secs(&active), [Some(600)]);
}

#[test]
fn start_raises_the_length_when_rows_at_one_minute_still_run_over() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(1));
    let SessionStatus::Building(b) = &mut m.session_status else {
        panic!("not building");
    };
    let one = b.entries[0].clone();
    for i in 0..10 {
        let mut extra = one.clone();
        extra.id = format!("extra-{i}");
        b.entries.push(extra);
    }

    let active = start(&mut m);

    assert!(played_secs(&active).iter().all(|&s| s == Some(60)));
    assert_eq!(active.length_mins, Some(11));
}

#[test]
fn start_keeps_the_length_when_the_one_minute_rows_pass_the_longest_session() {
    let mut m = building(120);
    add_timed(&mut m, "a", Some(1));
    let SessionStatus::Building(b) = &mut m.session_status else {
        panic!("not building");
    };
    let one = b.entries[0].clone();
    for i in 0..120 {
        let mut extra = one.clone();
        extra.id = format!("extra-{i}");
        b.entries.push(extra);
    }

    let active = start(&mut m);

    assert_eq!(active.entries.len(), 121);
    assert_eq!(active.length_mins, Some(120));
}

#[test]
fn start_with_only_untimed_rows_keeps_them_untimed() {
    let mut m = building(10);
    add_timed(&mut m, "a", None);

    let active = start(&mut m);

    assert_eq!(played(&active), [row("a", None)]);
}

#[test]
fn with_a_length_start_names_the_length_the_clock_counts() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(15));
    add_timed(&mut m, "b", Some(6));

    assert_eq!(
        Intrada
            .view(&m)
            .building_setlist
            .expect("building")
            .start_title,
        "Start session \u{b7} 10 min"
    );
}

fn hand_timed(m: &Model) -> Vec<String> {
    match &m.session_status {
        SessionStatus::Building(b) => b.hand_timed.iter().cloned().collect(),
        other => panic!("not building: {other:?}"),
    }
}

fn hand_set(m: &mut Model, index: usize, minutes: u32) {
    let entry_id = entries(m)[index].id.clone();
    send(
        m,
        SessionEvent::SetEntryDuration {
            entry_id,
            duration_secs: Some(minutes * 60),
        },
    );
}

#[test]
fn start_trims_only_the_untouched_rows_and_keeps_a_hand_set_one() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(15));
    add_timed(&mut m, "b", Some(15));
    add_timed(&mut m, "c", Some(15));
    untouched(&mut m);
    hand_set(&mut m, 1, 4);

    let active = start(&mut m);

    assert_eq!(
        played(&active),
        [row("a", Some(3)), row("b", Some(4)), row("c", Some(3))]
    );
    assert_eq!(active.length_mins, Some(10));
}

#[test]
fn start_trims_every_row_when_the_untouched_ones_cannot_reach_the_length_alone() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(15));
    add_timed(&mut m, "b", Some(15));
    add_timed(&mut m, "c", Some(15));
    untouched(&mut m);
    hand_set(&mut m, 1, 9);

    let active = start(&mut m);

    let secs = played_secs(&active);
    assert_eq!(secs.iter().flatten().sum::<u32>(), 600);
    assert_ne!(secs[1], Some(540));
}

#[test]
fn start_counts_a_hand_set_row_to_the_second_when_stretching_the_rest() {
    let mut m = building(10);
    add_timed(&mut m, "a", Some(5));
    add_timed(&mut m, "b", Some(5));
    untouched(&mut m);
    hand_set(&mut m, 1, 1);
    set_secs(&mut m, &[300, 200]);

    let active = start(&mut m);

    assert_eq!(played_secs(&active), [Some(360), Some(200)]);
    assert_eq!(active.length_mins, Some(10));
}

#[test]
fn clearing_a_time_does_not_mark_the_row_as_hand_timed() {
    let mut m = building(30);
    add_timed(&mut m, "a", Some(10));
    untouched(&mut m);

    add_timed_clear(&mut m);

    assert!(hand_timed(&m).is_empty());
}

fn add_timed_clear(m: &mut Model) {
    let entry_id = entries(m)[0].id.clone();
    send(
        m,
        SessionEvent::SetEntryDuration {
            entry_id,
            duration_secs: None,
        },
    );
}

#[test]
fn removing_a_row_drops_its_hand_timed_mark() {
    let mut m = building(30);
    add_timed(&mut m, "a", Some(10));
    add_timed(&mut m, "b", Some(10));
    let gone = entries(&m)[0].id.clone();

    send(&mut m, SessionEvent::RemoveFromSetlist { entry_id: gone });

    assert_eq!(hand_timed(&m), [entries(&m)[0].id.clone()]);
}

#[test]
fn removing_a_block_drops_its_hand_timed_marks() {
    let mut m = building(30);
    add_timed(&mut m, "a", Some(10));
    add_timed(&mut m, "b", Some(10));
    let SessionStatus::Building(b) = &mut m.session_status else {
        panic!("not building");
    };
    b.entries[0].plan.group_id = Some("g".to_string());

    send(
        &mut m,
        SessionEvent::RemoveBlock {
            group_id: "g".to_string(),
        },
    );

    assert_eq!(hand_timed(&m), [entries(&m)[0].id.clone()]);
}
