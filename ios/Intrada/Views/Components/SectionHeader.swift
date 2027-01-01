import SwiftUI

/// Names a section, sentence case, in grey above its card, or a card, in bold
/// ink inside it (T35 in `docs/design-principles.md`).
struct SectionTitle: View {
  enum Place { case aboveCard, inCard }

  @HotReload private var hotReload
  let text: String
  let place: Place
  // Override for a section title on a dark or coloured surface (the Practice
  // and Up next heroes); a trailing `.foregroundStyle` can't
  // override the inner Text, so the tint must be set here.
  var tint: Color = IntradaColor.inkSecondary
  init(
    _ text: String, _ place: Place = .aboveCard, tint: Color = IntradaColor.inkSecondary
  ) {
    self.text = text
    self.place = place
    self.tint = tint
  }

  var body: some View {
    switch place {
    case .aboveCard: FieldLabel(text, tint: tint)
    case .inCard: Text(text).font(IntradaFont.cardTitle).foregroundStyle(IntradaColor.ink)
    }
  }
}

/// A section title with an optional trailing caption ("This month", "best week ·
/// 95 min"). `caption` sits against the title instead, for a count that
/// qualifies it rather than commenting on the section ("Used in · 3 pieces").
struct SectionHeader: View {
  @HotReload private var hotReload
  struct Action {
    let title: String
    var accessibilityLabel: String?
    var isDisabled = false
    var identifier: String?
    let perform: () -> Void
  }

  let title: String
  var place = SectionTitle.Place.aboveCard
  var caption: String?
  // VoiceOver already hears the list's length, so a bare count is noise there.
  var captionAccessibilityHidden = false
  var trailing: String?
  var action: Action?

  var body: some View {
    // The caption brings its own dot, so the gap is one word space (rule 5, tone of voice).
    HStack(alignment: .firstTextBaseline, spacing: IntradaSpacing.xSmall) {
      SectionTitle(title, place)
      if let caption { captionView("· \(caption)") }
      if let trailing {
        Spacer(minLength: IntradaSpacing.controlGap)
        meta(trailing)
      } else if action != nil {
        Spacer(minLength: IntradaSpacing.controlGap)
      }
      actionButton
    }
  }

  @ViewBuilder private func captionView(_ text: String) -> some View {
    if captionAccessibilityHidden {
      meta(text).accessibilityHidden(true)
    } else {
      meta(text)
    }
  }

  @ViewBuilder private var actionButton: some View {
    if let action {
      TapButton(action: action.perform) {
        Text(action.title).plainAction()
      }
      .disabled(action.isDisabled)
      .opacity(action.isDisabled ? 0 : 1)
      .accessibilityLabel(action.accessibilityLabel ?? action.title)
      .accessibilityHidden(action.isDisabled)
      .accessibilityIdentifier(action.identifier ?? "")
    }
  }

  private func meta(_ text: String) -> some View {
    Text(text)
      .font(IntradaFont.secondary)
      .foregroundStyle(IntradaColor.inkSecondary)
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: IntradaSpacing.section) {
        SectionTitle("Recent mastery")
        SectionHeader(title: "This month", trailing: "best week · 95 min")
        SectionHeader(title: "Used in", caption: "3 pieces")
        SectionHeader(
          title: "Chord chart", place: .inCard, action: .init(title: "Edit", perform: {}))
      }
      .padding(IntradaSpacing.card)
    }
  }
#endif
