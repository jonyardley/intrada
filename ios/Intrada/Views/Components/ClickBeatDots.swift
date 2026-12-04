import SharedTypes
import SwiftUI

/// The bar as dots inside the start pill: one per beat, filled where the click
/// sounds and hollow where it does not, with a ring travelling on the beat being
/// heard. Filled and hollow, never colour alone (T3). A bar too wide for the
/// line tightens its gaps, then shows one dot per group (T43, #2139).
struct ClickBeatDots: View {
  enum Fit { case full, compact, grouped }

  let metre: Metre
  let sounding: UInt16
  let fit: Fit
  /// Nil settles the ring: a snapshot, Reduce Motion, or no click sounding.
  var currentBeat: (() -> Int?)?

  var body: some View {
    if let currentBeat {
      TimelineView(.animation(minimumInterval: 1.0 / 30)) { _ in
        line(current: currentBeat())
      }
    } else {
      line(current: nil)
    }
  }

  private func line(current: Int?) -> some View {
    let ranges = Self.groupRanges(metre)
    return HStack(spacing: IntradaSpacing.controlGap) {
      ForEach(ranges.indices, id: \.self) { g in
        if fit == .grouped {
          BeatDot(
            sounding: ranges[g].contains(where: sounds),
            current: current.map(ranges[g].contains) ?? false)
        } else {
          HStack(spacing: fit == .full ? IntradaSpacing.small : IntradaSpacing.xSmall) {
            ForEach(ranges[g], id: \.self) { beat in
              BeatDot(sounding: sounds(beat), current: beat == current)
            }
          }
        }
      }
    }
  }

  private func sounds(_ beat: Int) -> Bool { sounding & (1 << UInt16(beat)) != 0 }

  /// One run per group (3+2+2 reads as the shape of the bar); a single run
  /// when the metre declares none.
  static func groupRanges(_ metre: Metre) -> [Range<Int>] {
    let groups = metre.groups.map { $0.map(Int.init) } ?? [Int(metre.beats)]
    var ranges: [Range<Int>] = []
    var start = 0
    for group in groups {
      ranges.append(start..<(start + group))
      start += group
    }
    return ranges
  }

  static func spokenValue(metre: Metre, sounding: UInt16) -> String {
    let beats = (0..<Int(metre.beats)).filter { sounding & (1 << UInt16($0)) != 0 }
      .map { "\($0 + 1)" }
    let sounded =
      beats.count == Int(metre.beats)
      ? "every beat" : "beat\(beats.count == 1 ? "" : "s") \(beats.joined(separator: ", "))"
    return "\(metre.beats) \(TempoUnit.spokenName(metre.unit)) beats, metronome on \(sounded)"
  }
}

private struct BeatDot: View {
  let sounding: Bool
  let current: Bool
  // Scales with Dynamic Type, capped so a long bar still fits the line (#1950).
  @ScaledMetric(relativeTo: .caption) private var scale: CGFloat = 1
  private var diameter: CGFloat { IntradaSpacing.small * min(scale, 1.4) }

  var body: some View {
    Circle()
      .fill(sounding ? IntradaColor.accent : Color.clear)
      .frame(width: diameter, height: diameter)
      .overlay(
        Circle().strokeBorder(sounding ? Color.clear : IntradaColor.inkSecondary, lineWidth: 1.5)
      )
      .overlay(
        Circle()
          .strokeBorder(IntradaColor.ink, lineWidth: 1.5)
          .padding(-3)
          .opacity(current ? 1 : 0)
      )
  }
}
