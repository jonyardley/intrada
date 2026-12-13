#if DEBUG
  import SwiftUI

  // Two looks for a visible rename control on the Variations sheet's rows (#2615).
  // Design brief: https://github.com/jonyardley/intrada/issues/2615#issuecomment-7673299228
  // Fixture data only; the real sheet is untouched until Jon picks a look.

  enum VariationRenameSketch {
    struct Row: Identifiable {
      let id: String
      let label: String
      let usage: String?
      let chosen: Bool
    }

    static let rows = [
      Row(id: "v1", label: "Hands separately", usage: "On 3 items", chosen: true),
      Row(id: "v2", label: "Dotted rhythms", usage: nil, chosen: false),
      Row(id: "v3", label: "Left hand leaps only", usage: "On 2 items", chosen: true),
    ]

    static let longestRows =
      [
        Row(
          id: "v4",
          label:
            "Left hand alone with eyes closed, slowly, then up to tempo over three days, legato",
          usage: "On 4 items", chosen: true),
        rows[1],
      ]

    /// The sheet's "All variations" block, on paper, at one text size.
    struct Frame<Content: View>: View {
      let caption: String
      var textSize: DynamicTypeSize = .large
      @ViewBuilder let content: Content

      var body: some View {
        VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
          Text(caption)
            .font(IntradaFont.small)
            .foregroundStyle(IntradaColor.inkSecondary)
          content
        }
        .padding(IntradaSpacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IntradaColor.paperTop)
        .dynamicTypeSize(textSize)
      }
    }
  }

  // ── Look A: a pencil on every row ──

  /// An ink pencil at the trailing edge of each tick row, its own 44 point
  /// target, so the tick keeps the rest of the row.
  struct VariationRenameLookA: View {
    let rows: [VariationRenameSketch.Row]

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        SectionTitle("All variations")
        VStack(spacing: 0) {
          ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            if index > 0 { HairlineDivider() }
            HStack(spacing: 0) {
              TickRow(
                label: row.label, caption: row.usage, chosen: row.chosen,
                identifier: "variationsSheet.row", toggle: {})
              Button {
              } label: {
                Image(systemName: "pencil")
                  .iconSize(.inline, weight: .medium)
                  .foregroundStyle(IntradaColor.inkSecondary)
                  .frame(width: 44, height: 44)
                  .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .accessibilityLabel("Rename \(row.label)")
              .padding(.trailing, IntradaSpacing.controlGap)
            }
          }
        }
        .cardSurface()
      }
    }
  }

  // ── Look B: a Rename mode from the section header ──

  /// The header's Rename turns the list into rename rows: ticks step aside,
  /// each row names its label and the word Rename, and Done turns it back.
  struct VariationRenameLookB: View {
    let rows: [VariationRenameSketch.Row]
    let renaming: Bool

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        SectionHeader(
          title: "All variations",
          action: .init(title: renaming ? "Done" : "Rename", perform: {}))
        VStack(spacing: 0) {
          ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            if index > 0 { HairlineDivider() }
            if renaming {
              renameRow(row)
            } else {
              TickRow(
                label: row.label, caption: row.usage, chosen: row.chosen,
                identifier: "variationsSheet.row", toggle: {})
            }
          }
        }
        .cardSurface()
      }
    }

    private func renameRow(_ row: VariationRenameSketch.Row) -> some View {
      Button {
      } label: {
        HStack(spacing: IntradaSpacing.cardCompact) {
          KeyText.text(row.label, .body)
            .foregroundStyle(IntradaColor.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
          Text("Rename")
            .font(IntradaFont.button)
            .foregroundStyle(IntradaColor.ink)
        }
        .padding(.vertical, IntradaSpacing.cardCompact)
        .padding(.horizontal, IntradaSpacing.card)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Rename \(row.label)")
    }
  }

  // ── Galleries the snapshot test records, one per look ──

  struct VariationRenameLookAGallery: View {
    var body: some View {
      VStack(spacing: 0) {
        VariationRenameSketch.Frame(caption: "Look A, normal") {
          VariationRenameLookA(rows: VariationRenameSketch.rows)
        }
        VariationRenameSketch.Frame(caption: "Look A, longest name") {
          VariationRenameLookA(rows: VariationRenameSketch.longestRows)
        }
        VariationRenameSketch.Frame(caption: "Look A, largest text", textSize: .xxxLarge) {
          VariationRenameLookA(rows: VariationRenameSketch.rows)
        }
      }
    }
  }

  struct VariationRenameLookBGallery: View {
    var body: some View {
      VStack(spacing: 0) {
        VariationRenameSketch.Frame(caption: "Look B, normal, ticking") {
          VariationRenameLookB(rows: VariationRenameSketch.rows, renaming: false)
        }
        VariationRenameSketch.Frame(caption: "Look B, normal, after Rename") {
          VariationRenameLookB(rows: VariationRenameSketch.rows, renaming: true)
        }
        VariationRenameSketch.Frame(caption: "Look B, longest name") {
          VariationRenameLookB(rows: VariationRenameSketch.longestRows, renaming: true)
        }
        VariationRenameSketch.Frame(caption: "Look B, largest text", textSize: .xxxLarge) {
          VariationRenameLookB(rows: VariationRenameSketch.rows, renaming: true)
        }
      }
    }
  }

  #Preview("Look A, normal") {
    VariationRenameSketch.Frame(caption: "Look A, normal") {
      VariationRenameLookA(rows: VariationRenameSketch.rows)
    }
  }

  #Preview("Look A, longest name") {
    VariationRenameSketch.Frame(caption: "Look A, longest name") {
      VariationRenameLookA(rows: VariationRenameSketch.longestRows)
    }
  }

  #Preview("Look A, largest text") {
    VariationRenameSketch.Frame(caption: "Look A, largest text", textSize: .xxxLarge) {
      VariationRenameLookA(rows: VariationRenameSketch.rows)
    }
  }

  #Preview("Look B, normal") {
    VStack(spacing: 0) {
      VariationRenameSketch.Frame(caption: "Look B, ticking") {
        VariationRenameLookB(rows: VariationRenameSketch.rows, renaming: false)
      }
      VariationRenameSketch.Frame(caption: "Look B, after Rename") {
        VariationRenameLookB(rows: VariationRenameSketch.rows, renaming: true)
      }
    }
  }

  #Preview("Look B, longest name") {
    VariationRenameSketch.Frame(caption: "Look B, longest name") {
      VariationRenameLookB(rows: VariationRenameSketch.longestRows, renaming: true)
    }
  }

  #Preview("Look B, largest text") {
    VariationRenameSketch.Frame(caption: "Look B, largest text", textSize: .xxxLarge) {
      VariationRenameLookB(rows: VariationRenameSketch.rows, renaming: true)
    }
  }
#endif
