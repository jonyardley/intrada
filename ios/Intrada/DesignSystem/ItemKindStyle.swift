import SharedTypes
import SwiftUI

/// The glyph and words for each `ItemKind`, defined once here so every surface
/// that names the type stays in sync.
extension ItemKind {
  /// Ink for both kinds: a pastel border on white misses 3:1 (WCAG 1.4.11).
  var accent: Color { IntradaColor.accent }

  var iconName: String {
    switch self {
    case .piece: "music.note"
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
