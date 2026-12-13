use super::*;

/// `next` is `None` for a clear. The file the item stops pointing at is left on
/// disk for the reaping pass (#1442): a leaked file costs disk, an eagerly
/// deleted one costs the user their photo, and the write that would justify
/// deleting can still fail after the delete has run
/// (`specs/piece-from-photo.md` decision 2, #1443).
pub(super) fn set_photo(
    model: &mut Model,
    id: String,
    next: Option<String>,
) -> Command<Effect, Event> {
    if let Some(photo_id) = next.as_deref() {
        if let Err(e) = validation::validate_photo_id(photo_id) {
            model.raise_error(e.to_string());
            return crux_core::render::render();
        }
    }

    let Some(item) = model.items.iter_mut().find(|i| i.id == id) else {
        model.raise_error(LibraryError::NotFound { id }.to_string());
        return crux_core::render::render();
    };

    model.last_error = None;
    if item.photo_id == next {
        return crux_core::render::render();
    }

    item.photo_id = next;
    item.updated_at = chrono::Utc::now();
    let item = item.clone();
    forget_replaced_photo(model);

    model.clear_error();
    Command::all([
        crate::persistence::save_item(model, item),
        crux_core::render::render(),
    ])
}

/// The file stays on disk (see `set_photo`), so its undo only sets the id back.
pub(super) fn clear_photo(model: &mut Model, id: String) -> Command<Effect, Event> {
    let removed = model
        .items
        .iter()
        .find(|i| i.id == id)
        .and_then(|i| i.photo_id.clone());
    if let Some(photo_id) = removed {
        model.cleared_photo = Some((id.clone(), photo_id));
    }
    set_photo(model, id, None)
}

pub(super) fn undo_clear(model: &mut Model) -> Command<Effect, Event> {
    match model.cleared_photo.take() {
        Some((id, photo_id)) if still_cleared(model, &id) => set_photo(model, id, Some(photo_id)),
        _ => crux_core::render::render(),
    }
}

/// The banner's words while the last removed photo can be put back. A photo
/// added since, or the item deleted, leaves nothing to undo.
pub(crate) fn undo_photo_offer(model: &Model) -> Option<String> {
    let (id, _) = model.cleared_photo.as_ref()?;
    still_cleared(model, id).then(|| "Photo removed".to_string())
}

/// Once the item holds a photo again, or is gone, the old one never comes
/// back, even if a later reload empties the item again.
pub(crate) fn forget_replaced_photo(model: &mut Model) {
    let replaced = model
        .cleared_photo
        .as_ref()
        .is_some_and(|(id, _)| !still_cleared(model, id));
    if replaced {
        model.cleared_photo = None;
    }
}

fn still_cleared(model: &Model, id: &str) -> bool {
    model
        .items
        .iter()
        .any(|i| i.id == id && i.photo_id.is_none())
}
