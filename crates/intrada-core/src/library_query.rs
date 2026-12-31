//! What the Library shows: where it opens, how a search widens it, and where
//! it moves when something is added (#3283).

use crate::domain::item::ItemKind;
use crate::domain::types::ListQuery;
use crate::model::Model;

/// Runs as items land, and stands back once the musician has chosen a filter.
pub(crate) fn open_on_pieces(model: &mut Model) {
    let has_pieces = model.items.iter().any(|i| i.kind == ItemKind::Piece);
    if model.library_opened || !has_pieces {
        return;
    }
    let searching = model
        .active_query
        .as_ref()
        .is_some_and(|q| q.text.is_some());
    if searching {
        model.library_opened = true;
        model.kind_before_search = Some(ItemKind::Piece);
        return;
    }
    set_query(
        model,
        Some(ListQuery {
            item_type: Some(ItemKind::Piece),
            ..ListQuery::default()
        }),
    );
}

pub(crate) fn set_query(model: &mut Model, query: Option<ListQuery>) {
    let next = query.and_then(ListQuery::normalised);
    if kind_of(next.as_ref()) != kind_of(model.active_query.as_ref()) {
        model.kind_before_search = None;
    }
    model.library_opened = true;
    model.active_query = next;
}

/// A search looks through both types, and clearing it puts the type back.
pub(crate) fn search(model: &mut Model, text: String) {
    let mut query = model.active_query.take().unwrap_or_default();
    let was_searching = query.text.is_some();
    query.text = Some(text).filter(|t| !t.trim().is_empty());
    match (was_searching, query.text.is_some()) {
        (false, true) => model.kind_before_search = query.item_type.take(),
        (true, false) => {
            if let Some(kind) = model.kind_before_search.take() {
                query.item_type = Some(kind);
            }
        }
        _ => {}
    }
    model.active_query = query.normalised();
}

/// A new item is never hidden by a filter on the other type.
pub(crate) fn show_added(model: &mut Model, kind: &ItemKind) {
    model.library_opened = true;
    let filtered = model
        .active_query
        .as_mut()
        .and_then(|q| q.item_type.as_mut());
    for shown in filtered.into_iter().chain(&mut model.kind_before_search) {
        *shown = kind.clone();
    }
}

fn kind_of(query: Option<&ListQuery>) -> Option<&ItemKind> {
    query.and_then(|q| q.item_type.as_ref())
}

#[cfg(test)]
mod tests {
    use crate::app::{Event, Intrada};
    use crate::domain::item::{Item, ItemEvent, ItemKind};
    use crate::domain::types::{CreateItem, ListQuery};
    use crate::model::Model;
    use crate::persistence::PersistenceOutput;
    use crux_core::App;

    fn item(title: &str, kind: ItemKind) -> Item {
        Item {
            title: title.to_string(),
            kind,
            ..Item::fixture(title)
        }
    }

    fn mixed() -> Vec<Item> {
        vec![
            item("Clair de Lune", ItemKind::Piece),
            item("Major scales", ItemKind::Exercise),
        ]
    }

    fn send(model: &mut Model, event: Event) {
        let _ = Intrada.update(event, model);
    }

    fn opened_with(items: Vec<Item>) -> Model {
        let mut model = Model::default();
        load(&mut model, items);
        model
    }

    fn load(model: &mut Model, items: Vec<Item>) {
        send(model, Event::StartApp);
        send(model, Event::StoreLoaded(PersistenceOutput::Items(items)));
    }

    fn pick(model: &mut Model, kind: Option<ItemKind>) {
        send(
            model,
            Event::SetQuery(Some(ListQuery {
                item_type: kind,
                ..ListQuery::default()
            })),
        );
    }

    fn add(model: &mut Model, title: &str, kind: ItemKind) {
        send(
            model,
            Event::Item(ItemEvent::Add(CreateItem {
                title: title.to_string(),
                kind,
                composer: None,
                key: None,
                tempo: None,
                notes: None,
                tags: vec![],
                photo_id: None,
                variation_labels: vec![],
            })),
        );
    }

    fn shown(model: &Model) -> Vec<String> {
        let view = Intrada.view(model);
        view.visible_ids
            .iter()
            .filter_map(|id| model.items.iter().find(|i| &i.id == id))
            .map(|i| i.title.clone())
            .collect()
    }

    #[test]
    fn the_library_opens_on_pieces_and_still_counts_both() {
        let model = opened_with(mixed());
        assert_eq!(shown(&model), ["Clair de Lune"]);
        assert_eq!(
            Intrada.view(&model).library_count_line,
            "1 piece · 1 exercise"
        );
    }

    #[test]
    fn with_no_pieces_yet_it_opens_on_all() {
        let model = opened_with(vec![item("Major scales", ItemKind::Exercise)]);
        assert_eq!(shown(&model), ["Major scales"]);
        assert_eq!(Intrada.view(&model).active_query, None);
    }

    #[test]
    fn a_picked_filter_outlasts_a_reload() {
        for kind in [None, Some(ItemKind::Exercise)] {
            let mut model = opened_with(mixed());
            pick(&mut model, kind.clone());
            let picked = shown(&model);
            load(&mut model, mixed());
            assert_eq!(shown(&model), picked, "{kind:?}");
        }
    }

    #[test]
    fn a_search_looks_through_both_types_then_goes_back() {
        let mut model = opened_with(mixed());
        for typed in ["s", "scales"] {
            send(&mut model, Event::SearchLibrary(typed.to_string()));
        }
        assert_eq!(shown(&model), ["Major scales"]);
        send(&mut model, Event::SearchLibrary(String::new()));
        assert_eq!(shown(&model), ["Clair de Lune"]);
    }

    #[test]
    fn pieces_landing_during_a_search_leave_it_running() {
        let mut model = opened_with(vec![item("Major scales", ItemKind::Exercise)]);
        send(&mut model, Event::SearchLibrary("scales".to_string()));
        load(&mut model, mixed());
        assert_eq!(shown(&model), ["Major scales"]);
        send(&mut model, Event::SearchLibrary(String::new()));
        assert_eq!(shown(&model), ["Clair de Lune"]);
    }

    #[test]
    fn a_first_piece_added_on_all_is_not_filtered_by_a_later_load() {
        let mut model = opened_with(vec![item("Major scales", ItemKind::Exercise)]);
        add(&mut model, "Nocturne", ItemKind::Piece);
        load(&mut model, mixed());
        assert_eq!(shown(&model).len(), 2);
    }

    #[test]
    fn a_type_picked_during_a_search_stays_after_it() {
        let mut model = opened_with(mixed());
        send(&mut model, Event::SearchLibrary("a".to_string()));
        send(
            &mut model,
            Event::SetQuery(Some(ListQuery {
                text: Some("a".to_string()),
                item_type: Some(ItemKind::Exercise),
                ..ListQuery::default()
            })),
        );
        send(&mut model, Event::SearchLibrary(String::new()));
        assert_eq!(shown(&model), ["Major scales"]);
    }

    #[test]
    fn adding_the_other_type_moves_the_filter_to_it() {
        let mut model = opened_with(mixed());
        add(&mut model, "Hanon", ItemKind::Exercise);
        assert!(shown(&model).contains(&"Hanon".to_string()));
        assert!(!shown(&model).contains(&"Clair de Lune".to_string()));

        add(&mut model, "Nocturne", ItemKind::Piece);
        assert!(shown(&model).contains(&"Nocturne".to_string()));
        assert!(!shown(&model).contains(&"Hanon".to_string()));
    }

    #[test]
    fn adding_during_a_search_shows_the_new_item_once_it_ends() {
        let mut model = opened_with(mixed());
        send(&mut model, Event::SearchLibrary("clair".to_string()));
        add(&mut model, "Hanon", ItemKind::Exercise);
        send(&mut model, Event::SearchLibrary(String::new()));
        assert!(shown(&model).contains(&"Hanon".to_string()));
    }

    #[test]
    fn adding_leaves_all_on_all() {
        let mut model = opened_with(mixed());
        pick(&mut model, None);
        add(&mut model, "Hanon", ItemKind::Exercise);
        assert_eq!(shown(&model).len(), 3);
    }
}
