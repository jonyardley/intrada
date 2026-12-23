import SharedTypes
import SwiftUI
import Testing
import UIKit

@testable import Intrada

@MainActor
struct PlayerWordsTests {
  private func text(title: String = "Scales", aim: String? = nil, notes: String? = nil)
    -> PlayerItemText
  {
    var active = ActiveSessionView.previewActiveOver
    active.currentItemTitle = title
    active.currentItemIntention = aim
    active.currentItemNotes = notes
    return PlayerItemText(active)
  }

  @Test func theFoldedLineNamesOnlyWhatTheItemHas() {
    #expect(text(aim: "Even", notes: "Light").foldedLine == "Exercise · aim and notes")
    #expect(text(aim: "Even", notes: " ").foldedLine == "Exercise · aim")
    #expect(text(aim: "", notes: "Light").foldedLine == "Exercise · notes")
    #expect(text(aim: "", notes: nil).detailName == nil)
  }

  @Test(arguments: [120.0, 200, 400], [DynamicTypeSize.large, .xxxLarge])
  func notesThatDoNotFitCanAlwaysBeOpened(height: Double, size: DynamicTypeSize) {
    let long = String(repeating: "Keep the left hand light. ", count: 190)
    #expect(opensInFull(text(notes: long), height: height, size: size))
    #expect(opensInFull(text(aim: "Even", notes: long), height: height, size: size))
  }

  @Test func aTitleTooLongToShowOpensInFull() {
    let title = String(repeating: "Enclosures ", count: 45)
    #expect(opensInFull(text(title: title), height: 200, size: .large))
  }

  @Test func wordsThatFitHaveNothingToOpen() {
    #expect(!opensInFull(text(aim: "Even", notes: "Light"), height: 300, size: .large))
  }

  private func opensInFull(_ text: PlayerItemText, height: Double, size: DynamicTypeSize) -> Bool {
    IntradaFonts.register()
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 343, height: height))
    let screen = UIHostingController(
      rootView: PlayerWords(text: text) { Color.clear.frame(height: 44) }.dynamicTypeSize(size)
        .ignoresSafeArea())
    window.rootViewController = screen
    window.makeKeyAndVisible()
    window.layoutIfNeeded()
    return finds("player.readNotes", in: screen.view)
  }

  private func finds(_ identifier: String, in element: NSObject) -> Bool {
    if (element as? UIAccessibilityIdentification)?.accessibilityIdentifier == identifier {
      return true
    }
    let children = (element.accessibilityElements ?? []).compactMap { $0 as? NSObject }
    let subviews = (element as? UIView)?.subviews ?? []
    return (children + subviews).contains { finds(identifier, in: $0) }
  }
}
