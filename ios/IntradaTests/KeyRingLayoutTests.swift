import SwiftUI
import Testing

@testable import Intrada

struct KeyRingLayoutTests {
  @Test func theRingSplitsIntoOnePartPerKeyUpToTwelve() {
    #expect(KeyRingLayout.ringParts(keyCount: 3) == 3)
    #expect(KeyRingLayout.ringParts(keyCount: 12) == 12)
  }

  @Test func aboveTwelveKeysTheRingIsOneForTheCurrentKey() {
    #expect(KeyRingLayout.ringParts(keyCount: 13) == 1)
  }

  @Test func oneKeyOrNoneIsOneRing() {
    #expect(KeyRingLayout.ringParts(keyCount: 1) == 1)
    #expect(KeyRingLayout.ringParts(keyCount: 0) == 1)
  }

  @Test func theStripSplitsWhileEachPartIsSixPointsWide() {
    let width: CGFloat = 342
    #expect(KeyRingLayout.stripSplits(keyCount: 3, itemCount: 3, width: width))
    #expect(KeyRingLayout.stripSplits(keyCount: 3, itemCount: 8, width: width))
    #expect(KeyRingLayout.stripSplits(keyCount: 8, itemCount: 3, width: width))
  }

  @Test func theStripShowsOneSegmentWhenPartsWouldBeNarrower() {
    let width: CGFloat = 342
    #expect(!KeyRingLayout.stripSplits(keyCount: 8, itemCount: 8, width: width))
    #expect(!KeyRingLayout.stripSplits(keyCount: 1, itemCount: 3, width: width))
  }

  @Test func theStripBoundaryIsSixPoints() {
    let exact = KeyRingLayout.stripPartWidth(keyCount: 3, itemCount: 1, width: 22)
    #expect(exact == 6)
    #expect(KeyRingLayout.stripSplits(keyCount: 3, itemCount: 1, width: 22))
    #expect(!KeyRingLayout.stripSplits(keyCount: 3, itemCount: 1, width: 21))
  }

  @Test func theLineBelowSitsTheGapFromTheDigitsBottomEdge() {
    let timer = KeyRingLayout.digitHeight(
      font: IntradaFont.Hanken.semibold, size: KeyRingLayout.timerSize)
    let line = KeyRingLayout.digitHeight(
      font: IntradaFont.Hanken.regular, size: KeyRingLayout.lineSize)
    let offset = KeyRingLayout.slotOffset(timerDigits: timer, lineDigits: line)
    let lineTop = offset - line / 2
    #expect(abs(lineTop - (timer / 2 + KeyRingLayout.centreGap)) < 0.001)
  }

  @Test func aSlotAboveIsTheSameDistanceAsTheSlotBelow() {
    let offset = KeyRingLayout.slotOffset(timerDigits: 34, lineDigits: 10, gap: 12)
    #expect(offset == 34)
    let bottomAbove: CGFloat = -offset + 5
    #expect(bottomAbove == -29)
  }

  @Test func theGapIsTwentyFourPoints() {
    #expect(KeyRingLayout.centreGap == 24)
  }

  @Test func aDigitsInkMiddleIsAboveItsBaselineByAboutHalfItsHeight() {
    let height = KeyRingLayout.digitHeight(font: IntradaFont.Hanken.semibold, size: 48)
    let mid = KeyRingLayout.digitMid(font: IntradaFont.Hanken.semibold, size: 48)
    #expect(abs(mid - height / 2) < 1)
  }

  @Test func theDigitHeightIsRealFontMetrics() {
    let height = KeyRingLayout.digitHeight(font: IntradaFont.Hanken.semibold, size: 48)
    #expect(height > 30 && height < 40)
  }
}
