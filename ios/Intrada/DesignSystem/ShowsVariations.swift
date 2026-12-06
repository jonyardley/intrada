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

  /// Plays that differ only by a hidden variation would read as one row, so repeats are counted.
  static func hiddenTitles(_ names: [String?]) -> [String] {
    let titles = names.map { $0 ?? "Played" }
    var seen: [String: Int] = [:]
    return titles.map { title in
      let total = titles.filter { $0 == title }.count
      guard total > 1 else { return title }
      seen[title, default: 0] += 1
      return "\(title), \(seen[title] ?? 1) of \(total)"
    }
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
