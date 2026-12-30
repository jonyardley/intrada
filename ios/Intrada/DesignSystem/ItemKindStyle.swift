import SharedTypes
import SwiftUI

extension Image {
  /// Drawn for the app, because Apple's set has no pair of notes (#3278).
  static let beamedNotes = "beamed.notes"

  /// Any glyph by name, the app's own or Apple's.
  init(glyph name: String) {
    self = name == Self.beamedNotes ? Image(name) : Image(systemName: name)
  }
}

/// The glyph and words for each `ItemKind`, defined once here so every surface
/// that names the type stays in sync.
extension ItemKind {
  /// Ink for both kinds: a pastel border on white misses 3:1 (WCAG 1.4.11).
  var accent: Color { IntradaColor.accent }

  var iconName: String {
    switch self {
    case .piece: Image.beamedNotes
    case .exercise: "dumbbell.fill"
    }
  }

  var label: String {
    switch self {
    case .piece: "Piece"
    case .exercise: "Exercise"
    }
  }

  var caption: String {
    switch self {
    case .piece: "Repertoire to learn and keep up"
    case .exercise: "Drills and studies to build technique"
    }
  }
}
