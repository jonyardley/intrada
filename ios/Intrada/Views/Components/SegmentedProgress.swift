import SharedTypes
import SwiftUI

/// Stepped, not a continuous fill, so it reads as "which one" beside the timer's bar (T24).
/// The current item's segment splits into its parts when it has two or more and each
/// part stays wide enough to read (#3010, #3102).
struct SegmentedProgress: View {
  @HotReload private var hotReload
  private let fills: [Color]
  private let filled: Int
  private let parts: [Double]
  private let spokenLabel: String
  private let height: CGFloat

  init(types: [ItemKind], filled: Int, parts: [Double] = []) {
    fills = types.map(\.accent)
    self.filled = filled
    self.parts = parts
    spokenLabel = "Item \(filled) of \(types.count)"
    height = 4
  }

  /// A plain count of equal segments: how many of an exercise's variations
  /// are solid, say (#1739).
  init(count: Int, filled: Int, label: String) {
    fills = Array(repeating: IntradaColor.accent, count: max(count, 0))
    self.filled = filled
    parts = []
    spokenLabel = label
    height = 6
  }

  var body: some View {
    GeometryReader { geo in
      HStack(spacing: IntradaSpacing.segmentGap) {
        ForEach(Array(fills.enumerated()), id: \.offset) { index, fill in
          if index == filled - 1 && splits(width: geo.size.width) {
            HStack(spacing: IntradaSpacing.xxSmall) {
              ForEach(Array(parts.enumerated()), id: \.offset) { _, fraction in
                part(fraction, fill: fill)
              }
            }
            .frame(height: height)
          } else {
            Capsule()
              .fill(index < filled ? fill : IntradaColor.divider)
              .frame(height: height)
          }
        }
      }
    }
    .frame(height: height)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spokenLabel)
  }

  private func splits(width: CGFloat) -> Bool {
    parts.count > 1
      && KeyRingLayout.stripSplits(keyCount: parts.count, itemCount: fills.count, width: width)
  }

  private func part(_ fraction: Double, fill: Color) -> some View {
    GeometryReader { geo in
      ZStack(alignment: .leading) {
        Rectangle().fill(IntradaColor.divider)
        Rectangle()
          .fill(fill)
          .frame(width: geo.size.width * min(max(fraction, 0), 1))
      }
    }
    .clipShape(Capsule())
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.card) {
        SegmentedProgress(types: [.piece, .exercise, .exercise, .piece, .piece], filled: 2)
        SegmentedProgress(types: [.piece, .exercise, .piece], filled: 2, parts: [1, 0.4, 0])
        SegmentedProgress(count: 12, filled: 7, label: "7 of 12 solid")
      }
      .padding(IntradaSpacing.card)
    }
  }
#endif
