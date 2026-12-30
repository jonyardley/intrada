import SwiftUI

/// Key names with ♭ ♮ ♯ drawn in the bundled accidentals face, sized to the
/// letters beside them: the Hanken faces have no such signs, and the system's
/// stand-in sits loose and thin between them (#3062).
enum KeyText {
  struct Face {
    let letters: Font
    let accidental: Font

    static let title = Face(
      letters: IntradaFont.title, accidental: IntradaAccidental.font(20, relativeTo: .title3))
    static let body = Face(
      letters: IntradaFont.body, accidental: IntradaAccidental.font(17, relativeTo: .body))
    static let bodyMedium = Face(
      letters: IntradaFont.bodyMedium, accidental: IntradaAccidental.font(17, relativeTo: .body))
    static let secondary = Face(
      letters: IntradaFont.secondary,
      accidental: IntradaAccidental.font(15, relativeTo: .subheadline))
    static let segment = Face(
      letters: IntradaFont.segment,
      accidental: IntradaAccidental.font(15, relativeTo: .subheadline))
    static let smallMedium = Face(
      letters: IntradaFont.smallMedium, accidental: IntradaAccidental.font(13, relativeTo: .caption)
    )
    static let badge = Face(
      letters: IntradaFont.badge, accidental: IntradaAccidental.font(13, relativeTo: .caption))
    static let small = Face(
      letters: IntradaFont.small, accidental: IntradaAccidental.font(13, relativeTo: .caption))

    static func scoreNumeral(_ size: CGFloat) -> Face {
      Face(
        letters: IntradaFont.scoreNumeral(size),
        accidental: IntradaAccidental.font(size, relativeTo: .title3))
    }
  }

  static let accidentals: Set<Character> = ["\u{266D}", "\u{266E}", "\u{266F}"]

  static func text(_ string: String, _ face: Face) -> Text {
    Text(attributed(string, face))
  }

  static func attributed(_ string: String, _ face: Face) -> AttributedString {
    var out = AttributedString()
    var pending = ""
    var pendingIsAccidental = false

    func flush() {
      guard !pending.isEmpty else { return }
      var run = AttributedString(pending)
      run.font = pendingIsAccidental ? face.accidental : face.letters
      out.append(run)
      pending = ""
    }

    for character in string {
      let isAccidental =
        character.unicodeScalars.first.map { accidentals.contains(Character($0)) }
        ?? false
      if isAccidental != pendingIsAccidental { flush() }
      pendingIsAccidental = isAccidental
      pending.append(character)
    }
    flush()
    return out
  }
}
