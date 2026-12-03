use super::plays::persist_active;
use super::*;
use crate::fit::{row_minutes, scale_to};
use crate::model::FinishOnTimeView;

/// Planned seconds per entry once the time the first `done` entries ran over
/// comes off the rest, never below a minute each (#3011). Planned minutes on
/// the entries are never rewritten, so switching it off restores them.
pub(crate) fn planned_secs(active: &ActiveSession, done: usize) -> Vec<Option<u32>> {
    planned_with(active, done, active.finish_on_time)
}

fn planned_with(active: &ActiveSession, done: usize, on: bool) -> Vec<Option<u32>> {
    let planned: Vec<Option<u32>> = active
        .entries
        .iter()
        .map(|e| e.plan.duration_secs)
        .collect();
    let Some(cut) = cut(active, done, on) else {
        return planned;
    };
    let mut shorter = planned;
    for (secs, mins) in shorter.iter_mut().skip(done).zip(cut.minutes) {
        if let Some(mins) = mins {
            *secs = Some(mins * 60);
        }
    }
    shorter
}

struct Cut {
    minutes: Vec<Option<u32>>,
    late_mins: u32,
}

fn rest(active: &ActiveSession, done: usize) -> &[SetlistEntry] {
    active.entries.get(done..).unwrap_or_default()
}

fn over_mins(active: &ActiveSession, done: usize) -> u32 {
    let over: i64 = active.entries[..done.min(active.entries.len())]
        .iter()
        .filter_map(|e| {
            let planned = i64::from(e.plan.duration_secs?);
            Some(
                i64::try_from(item_seconds(e))
                    .unwrap_or(i64::MAX)
                    .saturating_sub(planned),
            )
        })
        .fold(0i64, i64::saturating_add);
    u32::try_from(over.max(0) / 60).unwrap_or(u32::MAX)
}

fn cut(active: &ActiveSession, done: usize, on: bool) -> Option<Cut> {
    if active.length_mins.is_none() || !on {
        return None;
    }
    let over = over_mins(active, done);
    let minutes = row_minutes(rest(active, done));
    let total: u32 = minutes.iter().flatten().sum();
    if over == 0 || total == 0 {
        return None;
    }
    let shorter = scale_to(&minutes, total.saturating_sub(over));
    let taken = total.saturating_sub(shorter.iter().flatten().sum::<u32>());
    Some(Cut {
        minutes: shorter,
        late_mins: over.saturating_sub(taken),
    })
}

/// The item is measured against its shortened time whichever way the switch
/// is, so switching it off never takes the row away.
pub(crate) fn finish_on_time(active: &ActiveSession) -> Option<FinishOnTimeView> {
    active.reflection.as_ref()?;
    active.length_mins?;
    let index = active.current_index;
    let entry = active.entries.get(index)?;
    let shown = planned_with(active, index, true)
        .get(index)
        .copied()
        .flatten()?;
    let item_over = (i64::try_from(item_seconds(entry)).ok()? - i64::from(shown)).div_euclid(60);
    if item_over < 1 {
        return None;
    }
    let done = index + 1;
    let timed: Vec<&SetlistEntry> = rest(active, done)
        .iter()
        .filter(|e| e.plan.duration_secs.is_some())
        .collect();
    if timed.is_empty() {
        return None;
    }
    let names = named(&timed);
    let one = timed.len() == 1;
    let detail = match cut(active, done, active.finish_on_time) {
        Some(cut) => {
            let mins: Vec<u32> = cut.minutes.iter().flatten().copied().collect();
            let drop = if one { "drops" } else { "drop" };
            let to = match mins.as_slice() {
                [m] => format!("{drop} to {}", minutes(*m)),
                [m, rest @ ..] if rest.iter().all(|r| r == m) => {
                    format!("{drop} to {} each", minutes(*m))
                }
                _ => format!(
                    "lose {} between them",
                    minutes(over_mins(active, done) - cut.late_mins)
                ),
            };
            let late = if cut.late_mins > 0 {
                format!(" You'll still finish {} late.", minutes(cut.late_mins))
            } else {
                String::new()
            };
            format!(
                "{} over, so {names} {to}.{late}",
                minutes(item_over_u32(item_over))
            )
        }
        None => {
            let late = over_mins(active, done);
            if late == 0 {
                return None;
            }
            let planned: Vec<u32> = timed.iter().filter_map(|e| e.plan.duration_secs).collect();
            let keep = if one { "keeps" } else { "keep" };
            let kept = match planned.as_slice() {
                [s, rest @ ..] if rest.iter().all(|r| r == s) && s % 60 == 0 => minutes(s / 60),
                _ if one => "its full time".to_string(),
                _ => "their full times".to_string(),
            };
            format!(
                "{names} {keep} {kept}. You'll finish {} late.",
                minutes(late)
            )
        }
    };
    Some(FinishOnTimeView {
        on: active.finish_on_time,
        detail,
    })
}

fn item_over_u32(mins: i64) -> u32 {
    u32::try_from(mins).unwrap_or(u32::MAX)
}

fn named(timed: &[&SetlistEntry]) -> String {
    match timed {
        [one] => one.item_title.clone(),
        [a, b] => format!("{} and {}", a.item_title, b.item_title),
        _ => format!("the next {} items", timed.len()),
    }
}

fn minutes(n: u32) -> String {
    if n == 1 {
        "1\u{a0}minute".to_string()
    } else {
        format!("{n}\u{a0}minutes")
    }
}

pub(super) fn set_finish_on_time(model: &mut Model, on: bool) -> Command<Effect, Event> {
    let SessionStatus::Active(ref mut active) = model.session_status else {
        return crux_core::render::render();
    };
    if active.finish_on_time == on {
        return crux_core::render::render();
    }
    active.finish_on_time = on;
    persist_active(active)
}

#[cfg(test)]
mod tests {
    use super::*;
    use chrono::TimeZone;

    fn at() -> DateTime<Utc> {
        Utc.with_ymd_and_hms(2026, 12, 3, 9, 0, 0)
            .single()
            .expect("a valid instant")
    }

    fn entry(title: &str, planned_mins: Option<u32>, played_secs: u64) -> SetlistEntry {
        let mut e = SetlistEntry::fixture();
        e.item_title = title.to_string();
        e.plan.duration_secs = planned_mins.map(|m| m * 60);
        if played_secs > 0 {
            e.plays = vec![Play {
                seconds: played_secs,
                ..Play::fixture()
            }];
        }
        e
    }

    fn sheet_open(entries: Vec<SetlistEntry>, index: usize) -> ActiveSession {
        ActiveSession {
            id: "s".to_string(),
            entries,
            current_index: index,
            current_item_started_at: at(),
            session_started_at: at(),
            reflection: Some(ReflectionDraft {
                now: at(),
                reading: TempoReading::silent(),
                answers: ReflectionAnswers::default(),
            }),
            length_mins: Some(20),
            finish_on_time: true,
        }
    }

    fn scales_over() -> ActiveSession {
        sheet_open(
            vec![
                entry("Scales", Some(5), 9 * 60),
                entry("Bach", Some(5), 0),
                entry("Clair de lune", Some(5), 0),
            ],
            0,
        )
    }

    fn detail(active: &ActiveSession) -> Option<String> {
        finish_on_time(active).map(|v| v.detail.replace('\u{a0}', " "))
    }

    #[test]
    fn four_minutes_over_takes_two_off_each_of_the_next_two() {
        let active = scales_over();
        assert_eq!(
            planned_secs(&active, 1),
            vec![Some(300), Some(180), Some(180)]
        );
        assert_eq!(
            detail(&active).as_deref(),
            Some("4 minutes over, so Bach and Clair de lune drop to 3 minutes each.")
        );
    }

    #[test]
    fn switched_off_keeps_the_planned_times_and_says_how_late() {
        let mut active = scales_over();
        active.finish_on_time = false;
        assert_eq!(
            planned_secs(&active, 1),
            vec![Some(300), Some(300), Some(300)]
        );
        let row = finish_on_time(&active).expect("a row");
        assert!(!row.on);
        assert_eq!(
            detail(&active).as_deref(),
            Some("Bach and Clair de lune keep 5 minutes. You'll finish 4 minutes late.")
        );
    }

    #[test]
    fn the_current_item_keeps_the_time_it_started_with_while_its_sheet_is_up() {
        let active = scales_over();
        assert_eq!(
            planned_secs(&active, 0),
            vec![Some(300), Some(300), Some(300)]
        );
    }

    #[test]
    fn never_below_a_minute_and_says_it_still_runs_late() {
        let active = sheet_open(
            vec![
                entry("Scales", Some(2), 8 * 60),
                entry("Bach", Some(2), 0),
                entry("Clair de lune", Some(2), 0),
            ],
            0,
        );
        assert_eq!(
            planned_secs(&active, 1),
            vec![Some(120), Some(60), Some(60)]
        );
        assert_eq!(
            detail(&active).as_deref(),
            Some(
                "6 minutes over, so Bach and Clair de lune drop to 1 minute each. You'll still finish 4 minutes late."
            )
        );
    }

    #[test]
    fn three_or_more_are_counted_not_named() {
        let active = sheet_open(
            vec![
                entry("Scales", Some(5), 8 * 60),
                entry("Bach", Some(3), 0),
                entry("Chopin", Some(3), 0),
                entry("Clair de lune", Some(3), 0),
            ],
            0,
        );
        assert_eq!(
            detail(&active).as_deref(),
            Some("3 minutes over, so the next 3 items drop to 2 minutes each.")
        );
    }

    #[test]
    fn one_item_left_is_named_alone() {
        let active = sheet_open(
            vec![entry("Scales", Some(5), 7 * 60), entry("Bach", Some(5), 0)],
            0,
        );
        assert_eq!(
            detail(&active).as_deref(),
            Some("2 minutes over, so Bach drops to 3 minutes.")
        );
    }

    #[test]
    fn different_times_say_what_they_lose_between_them() {
        let active = sheet_open(
            vec![
                entry("Scales", Some(5), 9 * 60),
                entry("Bach", Some(10), 0),
                entry("Clair de lune", Some(5), 0),
            ],
            0,
        );
        assert_eq!(
            planned_secs(&active, 1),
            vec![Some(300), Some(480), Some(180)]
        );
        assert_eq!(
            detail(&active).as_deref(),
            Some("4 minutes over, so Bach and Clair de lune lose 4 minutes between them.")
        );
    }

    #[test]
    fn an_item_finished_early_gives_time_back() {
        let active = sheet_open(
            vec![
                entry("Scales", Some(5), 9 * 60),
                entry("Bach", Some(3), 1 + 60),
                entry("Clair de lune", Some(5), 0),
                entry("Chopin", Some(5), 0),
            ],
            1,
        );
        assert_eq!(planned_secs(&active, 2)[2..], [Some(240), Some(240)]);
    }

    #[test]
    fn a_shortened_item_run_over_counts_against_its_shorter_time() {
        let mut active = sheet_open(
            vec![
                entry("Scales", Some(5), 9 * 60),
                entry("Bach", Some(5), 4 * 60),
                entry("Clair de lune", Some(5), 0),
            ],
            1,
        );
        assert_eq!(
            detail(&active).as_deref(),
            Some("1 minute over, so Clair de lune drops to 2 minutes.")
        );
        active.finish_on_time = false;
        assert_eq!(
            detail(&active).as_deref(),
            Some("Clair de lune keeps 5 minutes. You'll finish 3 minutes late.")
        );
    }

    #[test]
    fn no_row_without_a_length_on_time_or_nothing_left() {
        let mut no_length = scales_over();
        no_length.length_mins = None;
        assert_eq!(finish_on_time(&no_length), None);
        assert_eq!(
            planned_secs(&no_length, 1),
            vec![Some(300), Some(300), Some(300)]
        );

        let on_time = sheet_open(
            vec![
                entry("Scales", Some(5), 5 * 60 + 20),
                entry("Bach", Some(5), 0),
            ],
            0,
        );
        assert_eq!(finish_on_time(&on_time), None);

        let last = sheet_open(
            vec![entry("Bach", Some(5), 0), entry("Scales", Some(5), 9 * 60)],
            1,
        );
        assert_eq!(finish_on_time(&last), None);

        let untimed_rest = sheet_open(
            vec![entry("Scales", Some(5), 9 * 60), entry("Bach", None, 0)],
            0,
        );
        assert_eq!(finish_on_time(&untimed_rest), None);

        let mut playing = scales_over();
        playing.reflection = None;
        assert_eq!(finish_on_time(&playing), None);
    }

    #[test]
    fn the_row_starts_at_a_whole_minute_over() {
        let at = |played| {
            sheet_open(
                vec![entry("Scales", Some(5), played), entry("Bach", Some(5), 0)],
                0,
            )
        };
        assert_eq!(finish_on_time(&at(5 * 60 + 59)), None);
        assert_eq!(
            planned_secs(&at(5 * 60 + 59), 1),
            vec![Some(300), Some(300)]
        );
        assert_eq!(
            detail(&at(6 * 60)).as_deref(),
            Some("1 minute over, so Bach drops to 4 minutes.")
        );
        assert_eq!(
            detail(&at(7 * 60 + 59)).as_deref(),
            Some("2 minutes over, so Bach drops to 3 minutes.")
        );
    }

    #[test]
    fn untimed_items_keep_no_time() {
        let active = sheet_open(
            vec![
                entry("Scales", Some(5), 9 * 60),
                entry("Bach", None, 0),
                entry("Clair de lune", Some(5), 0),
            ],
            0,
        );
        assert_eq!(planned_secs(&active, 1), vec![Some(300), None, Some(60)]);
    }
}
