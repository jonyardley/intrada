import SharedTypes
import SwiftUI
import Testing
import UIKit

@testable import Intrada

/// The hero's lower stop follows the marker (#1877); every swatch must keep the
/// light text and the marker button readable on its lightest corner.
@MainActor
struct HeroGradientContrastTests {
  @Test func titleHoldsLargeTextContrast() {
    for colour in HighlighterColour.all {
      let ground = rgb(IntradaColor.heroGradientBottom(colour))
      #expect(contrast(rgb(IntradaColor.paperTop), ground) >= 3, "\(colour.label)")
    }
  }

  @Test func startButtonStandsOffTheGround() {
    for colour in HighlighterColour.all {
      let ground = rgb(IntradaColor.heroGradientBottom(colour))
      #expect(contrast(rgb(IntradaColor.marker(colour)), ground) >= 3, "\(colour.label)")
    }
  }

  @Test func eachSwatchGetsItsOwnStop() {
    let stops = HighlighterColour.all.map { rgb(IntradaColor.heroGradientBottom($0)) }
    #expect(Set(stops.map { "\($0)" }).count == HighlighterColour.all.count)
  }
}
