import SwiftUI

/// Where a key-split ring or strip stops splitting (#3102).
enum KeyRingLayout {
  static let maxRingKeys = 12
  static let minStripPartWidth: CGFloat = 6

  static func ringParts(keyCount: Int) -> Int {
    keyCount > 1 && keyCount <= maxRingKeys ? keyCount : 1
  }

  static func stripPartWidth(
    keyCount: Int, itemCount: Int, width: CGFloat,
    itemGap: CGFloat = IntradaSpacing.segmentGap, partGap: CGFloat = IntradaSpacing.xxSmall
  ) -> CGFloat {
    guard keyCount > 0, itemCount > 0 else { return 0 }
    let segment = (width - itemGap * CGFloat(itemCount - 1)) / CGFloat(itemCount)
    return (segment - partGap * CGFloat(keyCount - 1)) / CGFloat(keyCount)
  }

  static func stripSplits(
    keyCount: Int, itemCount: Int, width: CGFloat,
    itemGap: CGFloat = IntradaSpacing.segmentGap, partGap: CGFloat = IntradaSpacing.xxSmall
  ) -> Bool {
    keyCount > 1
      && stripPartWidth(
        keyCount: keyCount, itemCount: itemCount, width: width, itemGap: itemGap, partGap: partGap)
        >= minStripPartWidth
  }
}

private struct KeyRingArc: Shape {
  let from: Double
  let to: Double

  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.addArc(
      center: CGPoint(x: rect.midX, y: rect.midY), radius: min(rect.width, rect.height) / 2,
      startAngle: .degrees(-90 + 360 * from), endAngle: .degrees(-90 + 360 * to),
      clockwise: false)
    return path
  }
}

/// The player's timer ring for an item played in several keys: one round-ended
/// arc per key, the time in the middle that of the key being played (#3102).
struct KeyRing: View {
  /// Each key's used share from 0 to 1, in the order played.
  let fills: [Double]
  let current: Int
  let keyName: String
  let elapsed: Int
  let share: Int

  static let size: CGFloat = 200
  static let inset: CGFloat = 18
  static let lineWidth: CGFloat = 10
  static let capGap: CGFloat = 3

  private var radius: CGFloat { (Self.size - 2 * Self.inset) / 2 }
  private var centreWidth: CGFloat { Self.size - 2 * (Self.inset + Self.lineWidth) }

  var body: some View {
    ZStack {
      ring.padding(Self.inset)
      VStack(spacing: IntradaSpacing.xSmall) {
        Text(SessionClock.clockDisplay(elapsed))
          .font(IntradaFont.timer(48))
          .monospacedDigit()
          .foregroundStyle(IntradaColor.ink)
          .lineLimit(1)
          .minimumScaleFactor(0.6)
        Text("of \(SessionClock.clockDisplay(share))")
          .font(IntradaFont.secondary)
          .monospacedDigit()
          .foregroundStyle(IntradaColor.inkSecondary)
          .lineLimit(1)
          .minimumScaleFactor(0.6)
      }
      .frame(width: centreWidth)
    }
    .frame(width: Self.size, height: Self.size)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("This key, \(keyName)")
    .accessibilityValue(
      "\(SessionClock.clockDisplay(elapsed)) of \(SessionClock.clockDisplay(share)), key \(current + 1) of \(fills.count)"
    )
  }

  private func fill(_ index: Int) -> Double {
    fills.indices.contains(index) ? min(max(fills[index], 0), 1) : 0
  }

  @ViewBuilder private var ring: some View {
    let count = KeyRingLayout.ringParts(keyCount: fills.count)
    if count == 1 {
      ZStack {
        Circle().stroke(IntradaColor.track, lineWidth: Self.lineWidth)
        Circle()
          .trim(from: 0, to: fill(current))
          .stroke(
            IntradaColor.ink, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
          )
          .rotationEffect(.degrees(-90))
      }
    } else {
      let inset = (Self.lineWidth / 2 + Self.capGap) / (2 * .pi * radius)
      ForEach(0..<count, id: \.self) { index in
        let start = Double(index) / Double(count) + inset
        let end = Double(index + 1) / Double(count) - inset
        let used = fill(index)
        ZStack {
          KeyRingArc(from: start, to: end)
            .stroke(
              IntradaColor.track,
              style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
          if used > 0 {
            KeyRingArc(from: start, to: start + (end - start) * used)
              .stroke(
                IntradaColor.ink,
                style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
          }
        }
      }
    }
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.section) {
        KeyRing(fills: [1, 0.35, 0], current: 1, keyName: "G major", elapsed: 70, share: 200)
        KeyRing(fills: [1, 1, 0, 0, 0], current: 2, keyName: "D major", elapsed: 330, share: 120)
      }
    }
  }
#endif
