import CoreGraphics
import Testing

@testable import Intrada

struct FlowLayoutTests {
  @Test func chipRowThatFilledItsMeasuredWidthStaysOnOneRowWhenSnappedShort() {
    let widths: [CGFloat] = [60, 60, 60, 35.667]
    let spacing: CGFloat = 8
    let measured = widths.reduce(0, +) + spacing * 3
    let snapped = measured - 0.3
    var x: CGFloat = 0
    var rows = 1
    for width in widths {
      if FlowLayout.wraps(x: x, width: width, maxWidth: snapped) {
        x = 0
        rows += 1
      }
      x += width + spacing
    }
    #expect(rows == 1)
  }

  @Test func chipThatReallyDoesNotFitWraps() {
    #expect(FlowLayout.wraps(x: 200, width: 60, maxWidth: 250))
    #expect(!FlowLayout.wraps(x: 0, width: 400, maxWidth: 250))
  }
}
