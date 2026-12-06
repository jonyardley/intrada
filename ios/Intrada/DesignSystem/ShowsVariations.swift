import SharedTypes
import SwiftUI

// ── The one switch for variations on every screen; off for v0.20.1 (#3105) ──

enum VariationVisibility {
  static let showsVariations = false

  static var current: Bool {
    #if DEBUG
      showsVariations || CommandLine.arguments.contains("--show-variations")
    #else
      showsVariations
    #endif
  }
}

private struct ShowsVariationsKey: EnvironmentKey {
  static let defaultValue = VariationVisibility.current
}

extension EnvironmentValues {
  var showsVariations: Bool {
    get { self[ShowsVariationsKey.self] }
    set { self[ShowsVariationsKey.self] = newValue }
  }
}

extension PlayView {
  func displayLabel(showingVariations: Bool) -> String {
    guard showingVariations else { return keyName ?? "Played" }
    return label ?? "No variation"
  }

  func namesWay(showingVariations: Bool) -> Bool {
    showingVariations ? label != nil : key != nil
  }

  private var keyName: String? { key.flatMap(KeyHelper.display) }
}
