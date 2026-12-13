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

    static let longestRows = [
      Row(
        id: "v4",
        label:
          "Left hand alone with eyes closed, slowly, then up to tempo over three days, legato",
        usage: "On 4 items", chosen: true)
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

    /// Rows in a card split by hairlines; none at all for an empty library.
    struct RowsCard<RowView: View>: View {
      let rows: [Row]
      @ViewBuilder let row: (Row) -> RowView

      var body: some View {
        if !rows.isEmpty {
          VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
              if index > 0 { HairlineDivider() }
              row(item)
            }
          }
          .cardSurface()
        }
      }
    }
  }

  // ── Look A2: Rename in the caption line ──

  /// Every row keeps its tick; a quiet "Rename" follows the caption, at the
  /// caption's size, with its own target. In ink, since the design language
  /// sets anything you can press in ink; in secondary ink it would be quieter
  /// but break that rule.
  struct VariationRenameLookA2: View {
    let rows: [VariationRenameSketch.Row]

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        SectionTitle("All variations")
        VariationRenameSketch.RowsCard(rows: rows) { row in
          TickRow(
            label: row.label, caption: row.usage, chosen: row.chosen,
            captionAction: .init(title: "Rename", perform: {}),
            identifier: "variationsSheet.row", toggle: {})
        }
      }
    }
  }

  // ── Look B2: a Rename mode from the section header ──

  /// The header's Rename turns the ticks off; each row keeps its caption and
  /// names "Rename" at its trailing edge, and a tap anywhere on it renames.
  struct VariationRenameLookB2: View {
    let rows: [VariationRenameSketch.Row]
    let renaming: Bool

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        SectionHeader(
          title: "All variations",
          action: rows.isEmpty
            ? nil : .init(title: renaming ? "Done" : "Rename", perform: {}))
        VariationRenameSketch.RowsCard(rows: rows) { row in
          TickRow(
            label: row.label, caption: row.usage, chosen: row.chosen,
            showsTick: !renaming, trailingLabel: renaming ? "Rename" : nil,
            identifier: "variationsSheet.row", toggle: {})
        }
      }
    }
  }

  // ── Galleries the snapshot test records, one per look ──

  struct VariationRenameLookA2Gallery: View {
    var body: some View {
      VStack(spacing: 0) {
        VariationRenameSketch.Frame(caption: "Look A2, normal") {
          VariationRenameLookA2(rows: VariationRenameSketch.rows)
        }
        VariationRenameSketch.Frame(caption: "Look A2, longest name") {
          VariationRenameLookA2(rows: VariationRenameSketch.longestRows)
        }
        VariationRenameSketch.Frame(caption: "Look A2, largest text", textSize: .xxxLarge) {
          VariationRenameLookA2(rows: VariationRenameSketch.rows)
        }
        VariationRenameSketch.Frame(caption: "Look A2, empty list") {
          VariationRenameLookA2(rows: [])
        }
      }
    }
  }

  struct VariationRenameLookB2Gallery: View {
    var body: some View {
      VStack(spacing: 0) {
        VariationRenameSketch.Frame(caption: "Look B2, normal, ticking") {
          VariationRenameLookB2(rows: VariationRenameSketch.rows, renaming: false)
        }
        VariationRenameSketch.Frame(caption: "Look B2, normal, after Rename") {
          VariationRenameLookB2(rows: VariationRenameSketch.rows, renaming: true)
        }
      }
    }
  }

  /// Split from the normal states only to keep each picture under the
  /// snapshot size ceiling (scripts/check-snapshots.sh).
  struct VariationRenameLookB2EdgesGallery: View {
    var body: some View {
      VStack(spacing: 0) {
        VariationRenameSketch.Frame(caption: "Look B2, longest name") {
          VariationRenameLookB2(rows: VariationRenameSketch.longestRows, renaming: true)
        }
        VariationRenameSketch.Frame(caption: "Look B2, largest text", textSize: .xxxLarge) {
          VariationRenameLookB2(rows: VariationRenameSketch.rows, renaming: true)
        }
        VariationRenameSketch.Frame(caption: "Look B2, empty list") {
          VariationRenameLookB2(rows: [], renaming: false)
        }
      }
    }
  }

  #Preview("Look A2, normal") {
    VariationRenameSketch.Frame(caption: "Look A2, normal") {
      VariationRenameLookA2(rows: VariationRenameSketch.rows)
    }
  }

  #Preview("Look A2, longest name") {
    VariationRenameSketch.Frame(caption: "Look A2, longest name") {
      VariationRenameLookA2(rows: VariationRenameSketch.longestRows)
    }
  }

  #Preview("Look A2, largest text") {
    VariationRenameSketch.Frame(caption: "Look A2, largest text", textSize: .xxxLarge) {
      VariationRenameLookA2(rows: VariationRenameSketch.rows)
    }
  }

  #Preview("Look A2, empty list") {
    VariationRenameSketch.Frame(caption: "Look A2, empty list") {
      VariationRenameLookA2(rows: [])
    }
  }

  #Preview("Look B2, normal") {
    VStack(spacing: 0) {
      VariationRenameSketch.Frame(caption: "Look B2, ticking") {
        VariationRenameLookB2(rows: VariationRenameSketch.rows, renaming: false)
      }
      VariationRenameSketch.Frame(caption: "Look B2, after Rename") {
        VariationRenameLookB2(rows: VariationRenameSketch.rows, renaming: true)
      }
    }
  }

  #Preview("Look B2, longest name") {
    VariationRenameSketch.Frame(caption: "Look B2, longest name") {
      VariationRenameLookB2(rows: VariationRenameSketch.longestRows, renaming: true)
    }
  }

  #Preview("Look B2, largest text") {
    VariationRenameSketch.Frame(caption: "Look B2, largest text", textSize: .xxxLarge) {
      VariationRenameLookB2(rows: VariationRenameSketch.rows, renaming: true)
    }
  }

  #Preview("Look B2, empty list") {
    VariationRenameSketch.Frame(caption: "Look B2, empty list") {
      VariationRenameLookB2(rows: [], renaming: false)
    }
  }
#endif
