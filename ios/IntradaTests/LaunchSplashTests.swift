import Foundation
import Testing
import UIKit

@testable import Intrada

/// The splash's values at its key times (#2277).
struct LaunchSplashTests {
  private func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.001 }

  @Test func theStaffLinesDrawInFromTheBottomUp() {
    let early = SplashFrame.at(0.1).staff
    #expect(early == early.sorted(by: <))
    #expect(early[4] > early[0])
    #expect(SplashFrame.at(0.75).staff == [1, 1, 1, 1, 1])
  }

  @Test func theLinesArePluckedBottomToTopFiveTimes() {
    #expect(SplashFrame.pluckCues.count == 5)
    #expect(near(SplashFrame.pluckCues[0], 0.6))
    #expect(near(SplashFrame.pluckCues[1] - SplashFrame.pluckCues[0], 0.22))
    for (n, cue) in SplashFrame.pluckCues.enumerated() {
      let line = 4 - n
      let held = SplashFrame.at(cue).bends[line][0]
      #expect(near(held.amount, -6))
      #expect(SplashFrame.at(cue - 0.2).bends[line][0].amount == 0)
    }
  }

  @Test func aPluckedStringRingsAndSettles() {
    let cue = SplashFrame.pluckCues[0]
    let ringing = (1...8).map { SplashFrame.at(cue + Double($0) * 0.05).bends[4][0].amount }
    #expect(ringing.contains { $0 > 0 })
    #expect(abs(SplashFrame.at(cue + 1.5).bends[4][0].amount) < 0.05)
    #expect(SplashFrame.at(3.9).bends.allSatisfy { $0.isEmpty })
  }

  @Test func theStringIsPulledSixPointsAtItsPluckPoint() {
    let bend = SplashFrame.Bend(amount: -6, at: 90)
    #expect(near(bend.offset(at: 90), -6))
    #expect(near(bend.offset(at: -4), 0))
    #expect(near(bend.offset(at: 396), 0))
    #expect(bend.offset(at: 40) < bend.offset(at: 10))
  }

  @Test func eachPluckShowsItsDotThenFadesIt() {
    let cue = SplashFrame.pluckCues[2]
    let before = SplashFrame.at(cue - 0.05).dots[2]
    #expect(before.line == 2)
    #expect(before.opacity > 0)
    #expect(before.pull > 0)
    #expect(SplashFrame.at(cue - 0.3).dots[2].opacity == 0)
    #expect(SplashFrame.at(cue + 0.3).dots[2].opacity == 0)
  }

  @Test func oneStrumBringsTheIconInAndPressesTheKey() {
    let strum = SplashFrame.strumCue
    #expect(near(SplashFrame.at(strum).iconOpacity, 1))
    #expect(SplashFrame.at(strum - 0.3).iconOpacity == 0)
    #expect(near(SplashFrame.at(strum - 0.25).iconScale, 0.94))
    #expect(near(SplashFrame.at(strum + 0.06).keyFill, 1))
    #expect(SplashFrame.at(strum - 0.1).keyFill == 0)
    #expect(SplashFrame.at(strum + 0.15).keyDip > 0)
    #expect(SplashFrame.at(strum + 0.5).keyDip == 0)
    #expect(SplashFrame.at(strum).bends[0].count == 2)
  }

  @Test func theWordAppearsThenSwipes() {
    #expect(SplashFrame.at(2.3).wordOpacity == 0)
    #expect(SplashFrame.at(2.85).wordOpacity == 1)
    #expect(SplashFrame.at(2.9).swipe == 0)
    #expect(SplashFrame.at(3.1).swipe > 0)
    #expect(SplashFrame.at(3.35).swipe == 1)
  }

  @Test(arguments: [
    (2.3, 0.0), (2.8, 0.5), (3.3, 1.0),
  ])
  func theGroupRisesToTheTitleBetweenTwoPointThreeAndThreePointThree(t: Double, travel: Double) {
    #expect(near(SplashFrame.at(t).wordTravel, travel))
  }

  @Test func onlyTheTitleStaysAsTheWelcomeBuilds() {
    #expect(SplashFrame.at(SplashFrame.itemsCue).splashOpacity == 1)
    #expect(SplashFrame.at(SplashFrame.itemsCue + 0.45).splashOpacity == 0)
    #expect(SplashFrame.at(3.0).splashLift == 0)
  }

  @Test func theIconAndStaffFadeOutBeforeTheyHaveRisenFar() {
    #expect(SplashFrame.at(2.3).riseOpacity == 1)
    #expect(SplashFrame.at(2.8).riseOpacity == 0)
    #expect(SplashFrame.at(3.3).riseOpacity == 0)
    let fade = stride(from: 2.3, through: 2.8, by: 0.05).map { SplashFrame.at($0).riseOpacity }
    #expect(fade == fade.sorted(by: >))
    #expect(SplashFrame.at(2.8).wordTravel <= 0.5)
  }

  @Test func theWelcomeBuildsOneItemAtATime() {
    let items = SplashFrame.at(3.5).items.map(\.opacity)
    #expect(items == items.sorted(by: >))
    #expect(items[0] > 0)
    #expect(items[5] == 0)
  }

  @Test func theOpeningTakesAboutFourSeconds() {
    #expect(near(SplashFrame.duration, 4.0))
  }

  @Test func everythingIsAtRestWhenTheSplashEnds() {
    let end = SplashFrame.at(SplashFrame.duration)
    #expect(end.items.allSatisfy { $0.opacity == 1 && $0.offset == 0 })
    #expect(end.wordTravel == 1)
    #expect(end.wordRise == 0)
    #expect(end.splashOpacity == 0)
    #expect(end.keyFill == 0)
    #expect(end.dots.allSatisfy { $0.opacity == 0 })
  }

  @Test func aHapticTapsOnEachPluckAndTheStrum() {
    #expect(SplashFrame.hapticCues == SplashFrame.pluckCues + [SplashFrame.strumCue])
    #expect(SplashFrame.hapticCues.count == 6)
  }

  /// A `UILaunchScreen` key from the generated plist would win over the storyboard.
  @Test func theLaunchScreenIsThePaperFade() throws {
    let info = Bundle.main
    #expect(info.object(forInfoDictionaryKey: "UILaunchScreen") == nil)
    #expect(
      info.object(forInfoDictionaryKey: "UILaunchStoryboardName") as? String == "LaunchScreen")
    let image = try #require(UIImage(named: "LaunchPaper")?.cgImage)
    #expect(try row(0, of: image) == rgb(IntradaColor.paperFadeTop).map { Int($0 * 255 + 0.5) })
    #expect(
      try row(image.height - 1, of: image)
        == rgb(IntradaColor.paperFadeBottom).map { Int($0 * 255 + 0.5) })
  }

  private func row(_ y: Int, of image: CGImage) throws -> [Int] {
    let pixel = try #require(image.cropping(to: CGRect(x: 0, y: y, width: 1, height: 1)))
    let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    var bytes = [UInt8](repeating: 0, count: 4)
    let context = try #require(
      CGContext(
        data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
        space: sRGB,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return bytes.prefix(3).map(Int.init)
  }
}

/// A slow launch must not eat the animation (#3133).
@MainActor
struct SplashClockTests {
  @Test func theClockStartsAtTheFirstFrameNotWhenTheViewIsBuilt() {
    let built = Date(timeIntervalSince1970: 1_000)
    let clock = SplashClock()
    let firstFrame = built.addingTimeInterval(3)
    #expect(clock.start == nil)
    #expect(clock.elapsed(at: firstFrame) == 0)
    #expect(clock.elapsed(at: firstFrame.addingTimeInterval(1.25)) == 1.25)
    #expect(clock.start == firstFrame)
  }

  @Test func hapticsWaitForTheFirstFrame() async {
    let clock = SplashClock()
    let waiting = Task {
      await clock.started()
      return clock.start
    }
    try? await Task.sleep(for: .milliseconds(60))
    _ = clock.elapsed(at: .now)
    #expect(await waiting.value != nil)
  }
}

/// The returning launch's values at its cue times, stretched by a third (#2278).
struct ReturningSplashTests {
  private func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.001 }
  private func frame(_ t: Double) -> SplashFrame { .returning(at: t, reduceMotion: false) }

  @Test func theLinesAppearBottomFirstAndAreDownByTheStrum() {
    let early = frame(0.2).staff
    #expect(early == early.sorted(by: <))
    #expect(early[4] > early[0])
    #expect(frame(SplashFrame.returningStrumCue).staff == [1, 1, 1, 1, 1])
  }

  @Test func oneSoftStrumAtAboutThreeQuartersOfASecond() {
    #expect(near(SplashFrame.returningStrumCue, 0.7333))
    #expect(frame(0.3).bends.allSatisfy { $0[0].amount == 0 })
    let pulled = frame(SplashFrame.returningStrumCue - 0.03).bends.map { $0[0].amount }
    #expect(pulled.allSatisfy { $0 < 0 && $0 >= -3 })
    #expect(frame(1.95).bends.allSatisfy { $0.isEmpty })
  }

  @Test func theIconComesInOnTheStrum() {
    #expect(frame(0.4).iconOpacity == 0)
    #expect(near(frame(SplashFrame.returningStrumCue).iconOpacity, 1))
    #expect(near(frame(SplashFrame.returningStrumCue + 0.07).keyFill, 1))
    #expect(frame(1.9).keyFill == 0)
  }

  @Test func theNameIsHighlightedFromAboutASecond() {
    #expect(near(frame(0.6).wordOpacity, 0))
    #expect(frame(1.14).wordOpacity == 1)
    #expect(frame(1.0).swipe == 0)
    #expect(frame(1.2).swipe > 0)
    #expect(frame(1.2).swipe < 1)
    #expect(frame(1.47).swipe == 1)
  }

  @Test(arguments: [1.47, 1.5, 1.75, 2.0])
  func everythingHoldsBeforeTheLift(t: Double) {
    #expect(frame(t).splashOpacity == 1)
    #expect(frame(t).splashLift == 0)
    #expect(frame(t).paperOpacity == 1)
  }

  @Test func theSplashLiftsAwayAndThePaperClearsInTwoAndAHalfSeconds() {
    #expect(frame(2.3).splashOpacity == 0)
    #expect(near(frame(2.3).splashLift, -12))
    #expect(frame(2.15).paperOpacity == 1)
    #expect(frame(2.5).paperOpacity == 0)
    #expect(SplashFrame.returningDuration(reduceMotion: false) == 2.5)
  }

  @Test func reduceMotionOnlyFadesThePaper() {
    let start = SplashFrame.returning(at: 0, reduceMotion: true)
    #expect(start.iconOpacity == 0)
    #expect(start.wordOpacity == 0)
    #expect(start.staff == [0, 0, 0, 0, 0])
    #expect(start.bends.isEmpty)
    #expect(start.paperOpacity == 1)
    let end = SplashFrame.returning(at: IntradaMotion.reduceFade, reduceMotion: true)
    #expect(end.paperOpacity == 0)
    #expect(SplashFrame.returningDuration(reduceMotion: true) == IntradaMotion.reduceFade)
  }
}

/// Which launches play the returning splash (#2278), through the real bridge
/// so the welcome is only known once the library and history load.
@MainActor
struct ReturningSplashLaunchTests {
  private func defaults() -> UserDefaults {
    UserDefaults(suiteName: "returning-splash-\(UUID().uuidString)") ?? .standard
  }

  @Test func aFreshInstallWaitsForTheWelcomeInstead() async {
    let store = Store(bridge: LiveBridge(), sortDefaults: defaults())
    store.send(.startApp)
    let phase = await ReturningSplash.decide(for: store)
    #expect(phase == .welcome)
    #expect(phase.holdsPaper)
  }

  @Test func thePaperStaysUntilTheWelcomeHasAppeared() {
    #expect(ReturningSplash.Phase.deciding.holdsPaper)
    #expect(ReturningSplash.Phase.welcome.holdsPaper)
    #expect(!ReturningSplash.Phase.playing.holdsPaper)
    #expect(!ReturningSplash.Phase.done.holdsPaper)
  }

  @Test func aReturningMusicianSeesIt() async {
    let suite = defaults()
    let first = Store(bridge: LiveBridge(), sortDefaults: suite)
    first.send(.startApp)
    await first.settle()
    first.send(.firstRun(.skipWelcome))

    let second = Store(bridge: LiveBridge(), sortDefaults: suite)
    second.send(.startApp)
    second.restorePersistedFirstRun()
    #expect(await ReturningSplash.decide(for: second) == .playing)
  }

  @Test func aSessionToReopenSkipsIt() async {
    let store = Store.previewStartHere
    store.recoverableSession = Store.previewPracticeRecovery.recoverableSession
    #expect(await ReturningSplash.decide(for: store) == .done)
  }
}
