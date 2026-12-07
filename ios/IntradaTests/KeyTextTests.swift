import CoreText
import SharedTypes
import SwiftUI
import Testing

@testable import Intrada

struct KeyTextTests {
  private func signRuns(_ string: String, face: KeyText.Face = .body) -> (
    signs: String, rest: String
  ) {
    var signs = ""
    var rest = ""
    for run in KeyText.attributed(string, face).runs {
      let text = String(KeyText.attributed(string, face)[run.range].characters)
      if run.font == face.accidental { signs += text } else { rest += text }
    }
    return (signs, rest)
  }

  @Test("every sign in a core-spelled key name is drawn in the accidentals face, nothing else is")
  func signsGoThroughTheHelper() throws {
    let keys = KeyHelper.circle(.major) + KeyHelper.circle(.minor)
    #expect(keys.count == 24)
    for key in keys {
      let label = try #require(KeyHelper.display(key))
      let signCount = label.filter(KeyText.accidentals.contains).count
      let split = signRuns(label)
      #expect(split.signs.count == signCount, "\(label)")
      #expect(split.signs.allSatisfy(KeyText.accidentals.contains), "\(label)")
      #expect(split.rest.allSatisfy { !KeyText.accidentals.contains($0) }, "\(label)")
    }
    #expect(signRuns("D\u{266D} major").signs == "\u{266D}")
    #expect(signRuns("F\u{266F} major").signs == "\u{266F}")
    #expect(signRuns("C major").signs.isEmpty)
  }

  @Test("a sign followed by a combining mark still takes the sign face, and runs join")
  func combiningMarkAndRuns() {
    let marked = "D\u{266D}\u{0301} major"
    #expect(signRuns(marked).signs == "\u{266D}\u{0301}")
    #expect(KeyText.attributed("B\u{266D} and E\u{266D}", .body).runs.count == 4)
    #expect(KeyText.attributed("C major", .body).runs.count == 1)
  }

  @Test("the wheel's prettified spellings reach the sign face too")
  func prettifiedSpellingsGoThroughTheHelper() {
    #expect(signRuns(KeyHelper.prettify("Bb")).signs == "\u{266D}")
    #expect(signRuns(KeyHelper.prettify("F#") + "m").signs == "\u{266F}")
  }

  @Test("the bundled accidentals face holds the three signs and Hanken holds none of them")
  func accidentalsFaceHoldsTheSigns() {
    IntradaFonts.register()
    let signs: [UniChar] = [0x266D, 0x266E, 0x266F]
    var glyphs = [CGGlyph](repeating: 0, count: 3)
    let accidentals = CTFontCreateWithName(IntradaAccidental.face as CFString, 17, nil)
    #expect(CTFontGetGlyphsForCharacters(accidentals, signs, &glyphs, 3))
    #expect(CTFontCopyPostScriptName(accidentals) as String == IntradaAccidental.face)

    let hanken = CTFontCreateWithName(IntradaFont.Hanken.regular as CFString, 17, nil)
    #expect(!CTFontGetGlyphsForCharacters(hanken, signs, &glyphs, 3))
  }
}
