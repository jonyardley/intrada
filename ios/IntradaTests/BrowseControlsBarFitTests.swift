import SwiftUI
import Testing
import UIKit

@testable import Intrada

@MainActor
struct BrowseControlsBarFitTests {
  @Test("The browse bar stays on one row at 375 points and the largest standard text size")
  func singleRowFitsOnASmallPhone() {
    IntradaFonts.register()
    let vc = UIHostingController(
      rootView: BrowseControlsBar(showsStarFilter: true)
        .environment(Store.previewLibrary)
        .dynamicTypeSize(.xxxLarge))
    let height = vc.sizeThatFits(
      in: CGSize(width: 375, height: CGFloat.greatestFiniteMagnitude)
    ).height
    #expect(height < 88, "the bar stacked into two rows at \(height)pt tall")
  }
}
