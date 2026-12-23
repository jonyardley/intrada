import SwiftUI

/// The player's ring and the gaps round it, chosen by the whole screen's height,
/// so neither an item nor a banner changes the clock's size (#3213).
enum PlayerClockSize {
  case large, medium, small

  init(screenHeight: CGFloat) {
    self = screenHeight >= 830 ? .large : screenHeight >= 750 ? .medium : .small
  }

  var ring: CGFloat {
    switch self {
    case .large: 206
    case .medium: 190
    case .small: 174
    }
  }

  var digits: CGFloat {
    switch self {
    case .large: 56
    case .medium: 50
    case .small: 44
    }
  }

  /// Past an hour, seven characters need more room from the ring than five.
  var hourDigits: CGFloat {
    switch self {
    case .large: 50
    case .medium: 45
    case .small: 40
    }
  }

  /// From the digits to the lines above and below them.
  var lineGap: CGFloat {
    switch self {
    case .large: 21
    case .medium: 18
    case .small: 15
    }
  }

  var lineText: CGFloat { self == .small ? 13 : 15 }
  var lineFont: Font { self == .small ? IntradaFont.small : IntradaFont.secondary }
  /// From the middle of one line to the middle of the next.
  var lineStep: CGFloat { self == .small ? 16 : 18 }

  var controlGap: CGFloat { self == .small ? IntradaSpacing.cardCompact : IntradaSpacing.section }
  var metronomeGap: CGFloat {
    switch self {
    case .large: IntradaSpacing.card
    case .medium: IntradaSpacing.cardCompact
    case .small: IntradaSpacing.controlGap
    }
  }
}
