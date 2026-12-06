//! The metronome start a session item begins with and the length a new
//! session starts at, set once by the musician and stored on the device
//! (#1915, #1736).

use crux_core::Command;
use serde::{Deserialize, Serialize};

use crate::app::{AppEffect, Effect, Event};
use crate::domain::Metre;
use crate::model::Model;
use crate::validation;
use crux_core::bridge::{BincodeFfiFormat, FfiFormat};

#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq, Eq, Default)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
#[cfg_attr(feature = "facet_typegen", repr(C))]
pub enum ClickStart {
    #[default]
    EveryBeat,
    TwoAndFour,
}

impl ClickStart {
    /// Bitmask over `metre.beats`, LSB = beat 1. 2 and 4 only where the click
    /// sheet offers it, an ungrouped bar of four beats or more.
    pub fn sounding(self, metre: &Metre) -> u16 {
        let every_beat = (1u16 << metre.beats) - 1;
        match self {
            ClickStart::TwoAndFour if metre.groups.is_none() && metre.beats >= 4 => 0b1010,
            _ => every_beat,
        }
    }
}

#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq, Eq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
pub struct PracticeDefaults {
    pub click: ClickStart,
    pub session_length_mins: Option<u16>,
    pub start_with_warm_up: bool,
    pub item_minutes: Option<u16>,
}

impl Default for PracticeDefaults {
    fn default() -> Self {
        Self {
            click: ClickStart::default(),
            session_length_mins: None,
            start_with_warm_up: true,
            item_minutes: None,
        }
    }
}

impl PracticeDefaults {
    /// The blob is positional bincode, so a build reads only a blob of its
    /// own shape. The shell names its storage key by this number, so a shape
    /// change bumps it here and nowhere else (#2216). Versions 1 and 3 are
    /// retired, version 3 never reached a tagged build. Version 2, what
    /// v0.19.0 writes, and version 4, what later builds wrote, are carried
    /// across once (#3006, #3111).
    pub const BLOB_VERSION: u32 = 5;
    /// Newest first: the shell sends the first one it finds.
    pub const CARRIED_BLOB_VERSIONS: [u32; 2] = [4, 2];

    fn from_carried_blob(version: u32, bytes: &[u8]) -> Option<Self> {
        match version {
            4 => Self::from_version_4(bytes),
            2 => Self::from_version_2(bytes),
            _ => None,
        }
    }

    /// The FFI format allows trailing bytes, so a newer blob would read as an older one (#3111).
    fn decode_exact<T: Serialize + serde::de::DeserializeOwned>(bytes: &[u8]) -> Option<T> {
        let value: T = BincodeFfiFormat::deserialize(bytes).ok()?;
        let mut again = Vec::with_capacity(bytes.len());
        BincodeFfiFormat::serialize(&mut again, &value).ok()?;
        (again == bytes).then_some(value)
    }

    /// Version 4 had no default item time (#3111).
    fn from_version_4(bytes: &[u8]) -> Option<Self> {
        #[derive(Serialize, Deserialize)]
        struct Version4 {
            click: ClickStart,
            session_length_mins: Option<u16>,
            start_with_warm_up: bool,
        }
        let old: Version4 = Self::decode_exact(bytes)?;
        Some(Self {
            click: old.click,
            session_length_mins: old.session_length_mins,
            start_with_warm_up: old.start_with_warm_up,
            item_minutes: None,
        })
    }

    /// Version 2 held a repetition target first, since removed (#2791), and
    /// had no warm-up switch; an upgrade starts with it on (#3006).
    fn from_version_2(bytes: &[u8]) -> Option<Self> {
        #[derive(Serialize, Deserialize)]
        struct Version2 {
            _rep_target: u8,
            click: ClickStart,
            session_length_mins: Option<u16>,
        }
        let old: Version2 = Self::decode_exact(bytes)?;
        Some(Self {
            click: old.click,
            session_length_mins: old.session_length_mins,
            start_with_warm_up: true,
            item_minutes: None,
        })
    }

    pub(crate) fn length_mins(&self) -> u16 {
        self.session_length_mins
            .unwrap_or(validation::DEFAULT_SESSION_LENGTH_MINS)
    }

    pub(crate) fn item_mins(&self) -> u16 {
        validation::clamp_item_minutes(
            self.item_minutes
                .unwrap_or(validation::DEFAULT_ITEM_MINUTES),
        )
    }

    // The pinned default and blobs from before #3110 hold no length (#3110).
    pub(crate) fn filled(self) -> Self {
        Self {
            session_length_mins: Some(validation::clamp_session_length(self.length_mins())),
            item_minutes: Some(self.item_mins()),
            ..self
        }
    }
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[cfg_attr(feature = "facet_typegen", derive(facet::Facet))]
#[cfg_attr(feature = "facet_typegen", repr(C))]
pub enum PracticeDefaultsEvent {
    Save(PracticeDefaults),
    /// The shell replaying the stored blob at launch: filled and clamped, never re-saved.
    Loaded(PracticeDefaults),
    /// An older blob's bytes and the version its key names, sent once when no
    /// current blob exists: filled, clamped and saved in the new shape.
    Carried {
        version: u32,
        bytes: Vec<u8>,
    },
}

pub fn handle_practice_defaults_event(
    event: PracticeDefaultsEvent,
    model: &mut Model,
) -> Command<Effect, Event> {
    match event {
        PracticeDefaultsEvent::Save(defaults) => {
            let check = validation::validate_session_length(&defaults.session_length_mins)
                .and(validation::validate_item_minutes(&defaults.item_minutes));
            if let Err(e) = check {
                model.raise_error(e.to_string());
                return crux_core::render::render();
            }
            let defaults = defaults.filled();
            model.practice_defaults = defaults;
            model.clear_error();
            Command::all([
                Command::notify_shell(AppEffect::SavePracticeDefaults(defaults)).into(),
                crux_core::render::render(),
            ])
        }
        PracticeDefaultsEvent::Loaded(defaults) => {
            model.practice_defaults = defaults.filled();
            crux_core::render::render()
        }
        PracticeDefaultsEvent::Carried { version, bytes } => {
            let Some(carried) = PracticeDefaults::from_carried_blob(version, &bytes) else {
                return crux_core::render::render();
            };
            let defaults = carried.filled();
            model.practice_defaults = defaults;
            Command::all([
                Command::notify_shell(AppEffect::SavePracticeDefaults(defaults)).into(),
                crux_core::render::render(),
            ])
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::app::Intrada;
    use crate::domain::types::assert_round_trips;
    use crux_core::App;

    fn fixture() -> PracticeDefaults {
        PracticeDefaults {
            click: ClickStart::TwoAndFour,
            session_length_mins: Some(25),
            start_with_warm_up: false,
            item_minutes: Some(8),
        }
    }

    fn carried(version: u32, hex: &str) -> PracticeDefaultsEvent {
        PracticeDefaultsEvent::Carried {
            version,
            bytes: bytes(hex),
        }
    }

    fn send(model: &mut Model, event: PracticeDefaultsEvent) -> Command<Effect, Event> {
        Intrada.update(Event::PracticeDefaults(event), model)
    }

    fn emits_save(cmd: &mut Command<Effect, Event>) -> Option<PracticeDefaults> {
        cmd.effects().find_map(|e| match e {
            Effect::App(req) => match &req.operation {
                AppEffect::SavePracticeDefaults(d) => Some(*d),
                _ => None,
            },
            _ => None,
        })
    }

    fn metre(beats: u8, unit: u8, groups: Option<Vec<u8>>) -> Metre {
        Metre {
            beats,
            unit,
            groups,
        }
    }

    fn bytes(hex: &str) -> Vec<u8> {
        (0..hex.len())
            .step_by(2)
            .map(|i| u8::from_str_radix(&hex[i..i + 2], 16).expect("hex"))
            .collect()
    }

    // ── Starting beats ──

    #[test]
    fn two_and_four_falls_back_to_every_beat_where_the_bar_cannot_hold_it() {
        let cases: &[(Metre, u16, u16)] = &[
            (metre(4, 4, None), 0b1111, 0b1010),
            (metre(5, 4, None), 0b11111, 0b1010),
            (metre(12, 8, None), 0b1111_1111_1111, 0b1010),
            (metre(3, 4, None), 0b111, 0b111),
            (metre(2, 4, None), 0b11, 0b11),
            (metre(2, 2, None), 0b11, 0b11),
            (metre(6, 8, Some(vec![3, 3])), 0b111111, 0b111111),
            (metre(7, 8, Some(vec![2, 2, 3])), 0b1111111, 0b1111111),
            (metre(4, 4, Some(vec![2, 2])), 0b1111, 0b1111),
        ];
        for (m, every, two_and_four) in cases {
            assert_eq!(
                ClickStart::EveryBeat.sounding(m),
                *every,
                "every beat in {m:?}"
            );
            assert_eq!(
                ClickStart::TwoAndFour.sounding(m),
                *two_and_four,
                "2 and 4 in {m:?}"
            );
        }
    }

    // ── Events ──

    #[test]
    fn save_updates_the_model_and_emits_the_save_effect() {
        let mut model = Model::default();
        let mut cmd = send(&mut model, PracticeDefaultsEvent::Save(fixture()));
        assert_eq!(model.practice_defaults, fixture());
        assert_eq!(emits_save(&mut cmd), Some(fixture()));
    }

    /// The save effect is fire-and-forget, so no confirmation clears the
    /// banner: an accepted save must clear it itself (`Store+Feedback.swift`).
    #[test]
    fn an_accepted_save_clears_the_error_a_refused_one_left() {
        let mut model = Model::default();
        let _ = send(
            &mut model,
            PracticeDefaultsEvent::Save(PracticeDefaults {
                session_length_mins: Some(5),
                ..fixture()
            }),
        );
        assert!(model.last_error.is_some());
        let _ = send(&mut model, PracticeDefaultsEvent::Save(fixture()));
        assert_eq!(model.last_error, None);
    }

    #[test]
    fn a_session_length_off_the_stepper_refuses_the_whole_save() {
        for length in [5, 32, 125] {
            let mut model = Model::default();
            let _ = send(&mut model, PracticeDefaultsEvent::Save(fixture()));
            let mut cmd = send(
                &mut model,
                PracticeDefaultsEvent::Save(PracticeDefaults {
                    click: ClickStart::EveryBeat,
                    session_length_mins: Some(length),
                    start_with_warm_up: true,
                    item_minutes: None,
                }),
            );
            assert_eq!(model.practice_defaults, fixture(), "length {length}");
            assert!(model.last_error.is_some(), "length {length}");
            assert_eq!(emits_save(&mut cmd), None, "length {length}");
        }
    }

    #[test]
    fn a_save_with_no_session_length_stores_the_app_default() {
        let mut model = Model::default();
        let _ = send(&mut model, PracticeDefaultsEvent::Save(fixture()));
        let off = PracticeDefaults {
            session_length_mins: None,
            ..fixture()
        };
        let stored = PracticeDefaults {
            session_length_mins: Some(validation::DEFAULT_SESSION_LENGTH_MINS),
            ..fixture()
        };
        let mut cmd = send(&mut model, PracticeDefaultsEvent::Save(off));
        assert_eq!(model.practice_defaults, stored);
        assert_eq!(emits_save(&mut cmd), Some(stored));
    }

    #[test]
    fn a_fresh_install_shows_the_default_session_length() {
        let model = Model::default();
        assert_eq!(
            model.practice_defaults.session_length_mins, None,
            "nothing stored yet"
        );
        assert_eq!(
            Intrada.view(&model).practice_defaults.session_length_mins,
            Some(validation::DEFAULT_SESSION_LENGTH_MINS)
        );
    }

    #[test]
    fn loaded_sets_the_model_without_re_saving() {
        let mut model = Model::default();
        let mut cmd = send(&mut model, PracticeDefaultsEvent::Loaded(fixture()));
        assert_eq!(model.practice_defaults, fixture());
        assert_eq!(
            emits_save(&mut cmd),
            None,
            "restore never re-writes the blob"
        );
    }

    #[test]
    fn loaded_brings_a_stored_session_length_back_onto_the_stepper() {
        for (stored, expected) in [
            (Some(5), Some(10)),
            (Some(32), Some(30)),
            (Some(300), Some(120)),
            (None, Some(validation::DEFAULT_SESSION_LENGTH_MINS)),
        ] {
            let mut model = Model::default();
            let _ = send(
                &mut model,
                PracticeDefaultsEvent::Loaded(PracticeDefaults {
                    session_length_mins: stored,
                    ..fixture()
                }),
            );
            assert_eq!(
                model.practice_defaults.session_length_mins, expected,
                "stored {stored:?}"
            );
            assert_eq!(model.practice_defaults.click, ClickStart::TwoAndFour);
        }
    }

    // ── Default item time (#3111) ──

    #[test]
    fn a_fresh_install_shows_the_default_item_time() {
        let model = Model::default();
        assert_eq!(
            model.practice_defaults.item_minutes, None,
            "nothing stored yet"
        );
        assert_eq!(
            Intrada.view(&model).practice_defaults.item_minutes,
            Some(validation::DEFAULT_ITEM_MINUTES)
        );
    }

    #[test]
    fn an_item_time_out_of_range_refuses_the_whole_save() {
        for minutes in [0, 61, 600] {
            let mut model = Model::default();
            let _ = send(&mut model, PracticeDefaultsEvent::Save(fixture()));
            let mut cmd = send(
                &mut model,
                PracticeDefaultsEvent::Save(PracticeDefaults {
                    item_minutes: Some(minutes),
                    session_length_mins: Some(40),
                    ..fixture()
                }),
            );
            assert_eq!(model.practice_defaults, fixture(), "{minutes} minutes");
            assert!(model.last_error.is_some(), "{minutes} minutes");
            assert_eq!(emits_save(&mut cmd), None, "{minutes} minutes");
        }
    }

    #[test]
    fn an_item_time_at_either_end_of_the_range_is_saved() {
        for minutes in [validation::MIN_ITEM_MINUTES, validation::MAX_ITEM_MINUTES] {
            let mut model = Model::default();
            let saved = PracticeDefaults {
                item_minutes: Some(minutes),
                ..fixture()
            };
            let mut cmd = send(&mut model, PracticeDefaultsEvent::Save(saved));
            assert_eq!(model.practice_defaults, saved, "{minutes} minutes");
            assert_eq!(emits_save(&mut cmd), Some(saved), "{minutes} minutes");
        }
    }

    #[test]
    fn loaded_brings_a_stored_item_time_back_into_range() {
        for (stored, expected) in [
            (Some(0), 1),
            (Some(7), 7),
            (Some(90), 60),
            (None, validation::DEFAULT_ITEM_MINUTES),
        ] {
            let mut model = Model::default();
            let _ = send(
                &mut model,
                PracticeDefaultsEvent::Loaded(PracticeDefaults {
                    item_minutes: stored,
                    ..fixture()
                }),
            );
            assert_eq!(
                model.practice_defaults.item_minutes,
                Some(expected),
                "stored {stored:?}"
            );
            assert_eq!(model.practice_defaults.session_length_mins, Some(25));
        }
    }

    // ── Carrying older blobs across (#2791, #3006, #3111) ──

    #[test]
    fn a_fresh_install_starts_with_a_warm_up() {
        assert!(PracticeDefaults::default().start_with_warm_up);
        assert!(Model::default().practice_defaults.start_with_warm_up);
    }

    fn carried_from_version_2(fields: PracticeDefaults) -> PracticeDefaults {
        PracticeDefaults {
            start_with_warm_up: true,
            item_minutes: Some(validation::DEFAULT_ITEM_MINUTES),
            ..fields
        }
    }

    /// The two version 2 blobs pinned before #2791: what v0.19.0 devices hold.
    #[test]
    fn a_version_2_blob_keeps_its_click_and_length_and_starts_with_a_warm_up() {
        for (hex, expected) in [
            ("0501000000011900", carried_from_version_2(fixture())),
            ("0a0000000000", PracticeDefaults::default().filled()),
            (
                "0301000000010500",
                carried_from_version_2(PracticeDefaults {
                    session_length_mins: Some(10),
                    ..fixture()
                }),
            ),
        ] {
            let mut model = Model {
                practice_defaults: PracticeDefaults {
                    start_with_warm_up: false,
                    ..PracticeDefaults::default()
                },
                ..Model::default()
            };
            let mut cmd = send(&mut model, carried(2, hex));
            assert_eq!(model.practice_defaults, expected, "{hex}");
            assert_eq!(emits_save(&mut cmd), Some(expected), "{hex}");
        }
    }

    /// The two version 4 blobs pinned before #3111: the click, the length and
    /// the warm-up switch all survive, and the item time starts at the default.
    #[test]
    fn a_version_4_blob_keeps_its_click_length_and_warm_up() {
        for (hex, expected) in [
            (
                "0100000001190000",
                PracticeDefaults {
                    item_minutes: Some(validation::DEFAULT_ITEM_MINUTES),
                    ..fixture()
                },
            ),
            ("000000000001", PracticeDefaults::default().filled()),
            (
                "0000000001200001",
                PracticeDefaults {
                    click: ClickStart::EveryBeat,
                    session_length_mins: Some(30),
                    start_with_warm_up: true,
                    item_minutes: Some(validation::DEFAULT_ITEM_MINUTES),
                },
            ),
        ] {
            let mut model = Model::default();
            let mut cmd = send(&mut model, carried(4, hex));
            assert_eq!(model.practice_defaults, expected, "{hex}");
            assert_eq!(emits_save(&mut cmd), Some(expected), "{hex}");
        }
    }

    #[test]
    fn bytes_that_are_not_the_named_version_change_and_write_nothing() {
        for (version, hex) in [
            (2, ""),
            (2, "05"),
            (2, "0509000000"),
            (2, "01000000011900"),
            (2, "0000000000"),
            (2, "0100000001190000"),
            (4, ""),
            (4, "01000000"),
            (4, "0501000000011900"),
            (4, "0a0000000000"),
            (4, "0100000001190000010800"),
            (4, "00000000000100"),
            (2, "050100000001190000"),
            (3, "0100000001190000"),
            (5, "0100000001190000010800"),
            (1, "0501000000011900"),
        ] {
            let mut model = Model::default();
            let mut cmd = send(&mut model, carried(version, hex));
            assert_eq!(
                model.practice_defaults,
                PracticeDefaults::default(),
                "version {version}: {hex}"
            );
            assert_eq!(model.last_error, None, "version {version}: {hex}");
            assert_eq!(emits_save(&mut cmd), None, "version {version}: {hex}");
        }
    }

    // ── View ──

    #[test]
    fn view_model_carries_the_defaults() {
        let mut model = Model::default();
        let _ = send(&mut model, PracticeDefaultsEvent::Save(fixture()));
        assert_eq!(Intrada.view(&model).practice_defaults, fixture());
    }

    // ── Wire ──

    const PINNED_DEFAULTS_HEX: &str = "0100000001190000010800";
    const PINNED_UNTOUCHED_DEFAULTS_HEX: &str = "00000000000100";
    const PINNED_BLOB_VERSION: u32 = 5;

    /// Positional bincode: a new field breaks every stored blob (#1345). The
    /// shell's key follows `BLOB_VERSION` (#2216); the test cannot tell a
    /// re-pin with a bump from one without, so the failure message is the protocol.
    #[test]
    fn practice_defaults_blob_wire_is_pinned() {
        for (defaults, pinned) in [
            (fixture(), PINNED_DEFAULTS_HEX),
            (PracticeDefaults::default(), PINNED_UNTOUCHED_DEFAULTS_HEX),
        ] {
            let mut bytes = Vec::new();
            BincodeFfiFormat::serialize(&mut bytes, &defaults).expect("serialize");
            let hex: String = bytes.iter().map(|b| format!("{b:02x}")).collect();
            assert_eq!(
                (PracticeDefaults::BLOB_VERSION, hex.as_str()),
                (PINNED_BLOB_VERSION, pinned),
                "the practice defaults blob changed shape: bump PracticeDefaults::BLOB_VERSION and PINNED_BLOB_VERSION, then re-pin the hex. Never only the hex."
            );
            let back: PracticeDefaults =
                BincodeFfiFormat::deserialize(&bytes).expect("must decode on the FFI wire (#846)");
            assert_eq!(back, defaults);
        }
    }

    #[test]
    fn practice_defaults_events_round_trip_on_the_ffi_wire() {
        assert_round_trips(Event::PracticeDefaults(PracticeDefaultsEvent::Save(
            fixture(),
        )));
        assert_round_trips(Event::PracticeDefaults(PracticeDefaultsEvent::Loaded(
            PracticeDefaults::default(),
        )));
        assert_round_trips(Event::PracticeDefaults(carried(4, "0100000001190000")));
        assert_round_trips(AppEffect::SavePracticeDefaults(fixture()));
    }
}
