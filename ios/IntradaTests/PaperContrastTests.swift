import SwiftUI
import Testing

@testable import Intrada

/// The fade is darkest at the foot of the screen, where grey text and the past
/// weeks on Progress have the least to stand on (#2638).
@MainActor
struct PaperContrastTests {
  @Test func greysHoldOnTheDarkestPaper() {
    let darkest = rgb(IntradaColor.paperFadeBottom)
    #expect(contrast(rgb(IntradaColor.inkSecondary), darkest) >= 4.5)
    #expect(contrast(rgb(IntradaColor.inkFaintIcon), darkest) >= 3)
  }
}
