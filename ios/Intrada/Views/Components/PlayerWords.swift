import SharedTypes
import SwiftUI

/// What the player says about the item, with empty text counted as none.
struct PlayerItemText: Equatable {
  let kind: ItemKind
  let title: String
  let relatedPiece: String?
  let aim: String?
  let notes: String?

  init(_ active: ActiveSessionView) {
    func filled(_ text: String?) -> String? {
      text.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
    }
    kind = active.currentItemType
    title = active.currentItemTitle
    relatedPiece = filled(active.currentRelatedPieceTitle)
    aim = filled(active.currentItemIntention)
    notes = filled(active.currentItemNotes)
  }

  var kindAndPiece: String { relatedPiece.map { "\(kind.label), for \($0)" } ?? kind.label }

  /// Names what the sheet holds; nil when there is neither.
  var detailName: String? {
    switch (aim, notes) {
    case (nil, nil): nil
    case (_, nil): "Aim"
    case (nil, _): "Notes"
    default: "Aim and notes"
    }
  }

  var foldedLine: String {
    detailName.map { "\(kind.label) · \($0.lowercased())" } ?? kind.label
  }
}

/// The player's words, folding in steps so they never reach the strip or the
/// ring. Whatever a step leaves out opens in a sheet (#3213).
struct PlayerWords<Way: View>: View {
  @HotReload private var hotReload
  let text: PlayerItemText
  @ViewBuilder let way: () -> Way

  @State private var reading = false

  var body: some View {
    ViewThatFits(in: .vertical) {
      open(foldingNotes: false)
      if text.notes != nil { open(foldingNotes: true) }
      if text.detailName == nil {
        open(foldingNotes: false, font: IntradaFont.title)
      } else {
        folded(IntradaFont.pageTitle)
        folded(IntradaFont.title)
      }
      ForEach([4, 3, 2, 1], id: \.self) { folded(IntradaFont.title, titleLines: $0) }
      // A banner over the largest text on the shortest phone leaves no step room.
      ScrollView { folded(IntradaFont.title, titleLines: 1) }
    }
    .sheet(isPresented: $reading) { PlayerNotesSheet(text: text) }
  }

  // ── Steps, fullest first ──

  private func open(foldingNotes: Bool, font: Font = IntradaFont.pageTitle) -> some View {
    VStack(spacing: IntradaSpacing.controlGap) {
      VStack(spacing: IntradaSpacing.xSmall) {
        title(font)
        Text(text.kindAndPiece)
          .font(IntradaFont.segment)
          .foregroundStyle(IntradaColor.ink)
          .fixedSize(horizontal: false, vertical: true)
        if foldingNotes {
          opens("Shows the notes") {
            aim
            opensLine("Notes")
          }
        } else {
          aim
          if let notes = text.notes { detail("Notes: \(notes)") }
        }
      }
      way()
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: .infinity)
  }

  private func folded(_ font: Font, titleLines: Int? = nil) -> some View {
    VStack(spacing: IntradaSpacing.controlGap) {
      opens(text.detailName.map { "Shows the \($0.lowercased())" } ?? "Shows the full title") {
        title(font).lineLimit(titleLines)
        opensLine(text.foldedLine)
      }
      way()
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: .infinity)
  }

  // ── Parts ──

  private func title(_ font: Font) -> some View {
    Text(text.title)
      .font(font)
      .foregroundStyle(IntradaColor.ink)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityIdentifier("player.itemTitle")
  }

  @ViewBuilder private var aim: some View {
    if let aim = text.aim { detail("Aim: \(aim)") }
  }

  private func detail(_ text: String) -> some View {
    Text(text)
      .font(IntradaFont.secondary)
      .foregroundStyle(IntradaColor.inkSecondary)
      .fixedSize(horizontal: false, vertical: true)
  }

  private func opens<Label: View>(_ hint: String, @ViewBuilder label: () -> Label) -> some View {
    Button {
      reading = true
    } label: {
      VStack(spacing: IntradaSpacing.xSmall) { label() }
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(PressRebound())
    .accessibilityHint(hint)
    .accessibilityIdentifier("player.readNotes")
  }

  private func opensLine(_ line: String) -> some View {
    HStack(spacing: IntradaSpacing.xSmall) {
      Text(line).font(IntradaFont.segment).lineLimit(1)
      Image(systemName: "chevron.right").iconSize(.caption).accessibilityHidden(true)
    }
    .foregroundStyle(IntradaColor.ink)
  }
}
