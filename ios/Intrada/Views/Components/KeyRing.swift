import CoreText
import SwiftUI
import UIKit

/// Where a key-split ring or strip stops splitting (#3102).
enum KeyRingLayout {
  static let maxRingKeys = 12
  static let minStripPartWidth: CGFloat = 6

  /// The inked height of a zero, so the gaps are measured on what is drawn.
  static func digitHeight(font: String, size: CGFloat) -> CGFloat {
    digitInk(font: font, size: size).height
  }

  /// How far a zero's ink middle sits above its baseline.
  static func digitMid(font: String, size: CGFloat) -> CGFloat {
    let ink = digitInk(font: font, size: size)
    return ink.maxY - ink.height / 2
  }

  private static func digitInk(font: String, size: CGFloat) -> CGRect {
    guard let uiFont = UIFont(name: font, size: size) else {
      return CGRect(x: 0, y: 0, width: size * 0.5, height: size * 0.7)
    }
    let path = CTFontCreatePathForGlyph(
      uiFont as CTFont, CTFontGetGlyphWithName(uiFont as CTFont, "zero" as CFString), nil)
    return path?.boundingBoxOfPath ?? CGRect(x: 0, y: 0, width: size * 0.5, height: size * 0.7)
  }

  /// How far a centre line's middle sits from the circle's centre: half the
  /// digits, the gap, then half the line's own digit height.
  static func slotOffset(
    timerDigits: CGFloat, lineDigits: CGFloat, gap: CGFloat
  ) -> CGFloat {
    timerDigits / 2 + gap + lineDigits / 2
  }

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

extension View {
  fileprivate func digitsCentred(_ font: String, _ size: CGFloat) -> some View {
    alignmentGuide(VerticalAlignment.center) {
      $0[.firstTextBaseline] - KeyRingLayout.digitMid(font: font, size: size)
    }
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

/// The player's timer ring. An item played in several keys draws one round-ended
/// arc per key and times the key being played (#3102); any other item draws one.
struct KeyRing: View {
  @HotReload private var hotReload
  var size = PlayerClockSize.large
  /// One per key; empty times the whole item.
  var fills: [Double] = []
  var current = 0
  var keyName: String?
  var countLabel: String?
  let elapsed: Int
  let planned: Int?
  var overMinutes: Int?

  static let lineWidth: CGFloat = 10
  static let capGap: CGFloat = 3
  /// How far the digits rise when lines sit only below them, as a share of the
  /// rise that would centre the whole group; the owner's pick (#3213).
  private static let rise: CGFloat = 0.45

  var body: some View {
    ZStack {
      ring.padding(Self.lineWidth / 2)
      centre
    }
    .frame(width: size.ring, height: size.ring)
    .accessibilityElement(children: .ignore)
    // Named for the item or key, as the strip carries a session time too (T19).
    .accessibilityLabel(keyName.map { "This key, \($0)" } ?? "This item")
    .accessibilityValue(spokenValue)
  }

  var spokenValue: String {
    let time = SessionClock.clockDisplay(elapsed)
    let key = fills.isEmpty ? nil : "key \(current + 1) of \(fills.count)"
    let over = overMinutes.map { "\($0) \($0 == 1 ? "minute" : "minutes") over" }
    return [
      planned.map { "\(time) of \(SessionClock.clockDisplay($0))" } ?? time, key, over,
    ].compactMap { $0 }.joined(separator: ", ")
  }

  // ── The time, and the lines above and below it ──

  private var digitHeight: CGFloat {
    KeyRingLayout.digitHeight(font: IntradaFont.Hanken.semibold, size: size.digits)
  }
  private var lineHeight: CGFloat {
    KeyRingLayout.digitHeight(font: IntradaFont.Hanken.regular, size: size.lineText)
  }
  private var slot: CGFloat {
    KeyRingLayout.slotOffset(timerDigits: digitHeight, lineDigits: lineHeight, gap: size.lineGap)
  }

  /// Set by which lines show, never by the time, so it holds still as the digits change.
  private var lift: CGFloat {
    guard countLabel == nil, planned != nil else { return 0 }
    let last = slot + (overMinutes == nil ? 0 : size.lineStep)
    return Self.rise * (last + lineHeight / 2 - digitHeight / 2) / 2
  }

  private var centre: some View {
    let digits = elapsed >= 3600 ? size.hourDigits : size.digits
    return ZStack {
      Text(SessionClock.clockDisplay(elapsed))
        .font(IntradaFont.timer(digits))
        .monospacedDigit()
        .foregroundStyle(IntradaColor.ink)
        .fixedSize()
        .digitsCentred(IntradaFont.Hanken.semibold, digits)
      if let countLabel { line(countLabel).offset(y: -slot) }
      if let planned { line("of \(SessionClock.clockDisplay(planned))").offset(y: slot) }
      if let overMinutes { line("\(overMinutes) min over").offset(y: slot + size.lineStep) }
    }
    .offset(y: -lift)
    .animation(nil, value: overMinutes)
    .dynamicTypeSize(.large)
  }

  private func line(_ text: String) -> some View {
    Text(text)
      .font(size.lineFont)
      .monospacedDigit()
      .foregroundStyle(IntradaColor.inkSecondary)
      .fixedSize()
      .digitsCentred(IntradaFont.Hanken.regular, size.lineText)
  }

  // ── The arcs ──

  private var wholeFill: Double {
    if !fills.isEmpty { return fill(current) }
    guard let planned, planned > 0 else { return 0 }
    return min(max(Double(elapsed) / Double(planned), 0), 1)
  }

  private func fill(_ index: Int) -> Double {
    fills.indices.contains(index) ? min(max(fills[index], 0), 1) : 0
  }

  @ViewBuilder private var ring: some View {
    let count = KeyRingLayout.ringParts(keyCount: fills.count)
    if count == 1 {
      ZStack {
        Circle().stroke(IntradaColor.track, lineWidth: Self.lineWidth)
        if wholeFill > 0 {
          Circle()
            .trim(from: 0, to: wholeFill)
            .stroke(
              IntradaColor.ink, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
            )
            .rotationEffect(.degrees(-90))
        }
      }
    } else {
      let inset = (Self.lineWidth / 2 + Self.capGap) / (.pi * (size.ring - Self.lineWidth))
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
        KeyRing(
          fills: [1, 0.35, 0], current: 1, keyName: "G major", countLabel: "Key 2 of 3",
          elapsed: 70, planned: 200)
        KeyRing(size: .medium, elapsed: 740, planned: 480, overMinutes: 4)
        KeyRing(size: .small, elapsed: 252, planned: nil)
      }
    }
  }
#endif
