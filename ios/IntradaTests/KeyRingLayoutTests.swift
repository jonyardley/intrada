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
}
