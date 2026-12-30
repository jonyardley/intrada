import SharedTypes

extension SetlistEntryView {
  /// Today's keys on a builder row: one by name, several as a count.
  var keysLine: String? {
    planTags.count > 1 ? "\(planTags.count) keys" : planTags.first
  }
}

extension SetlistBlockView {
  var spokenHeading: String {
    let name = pieceTitle.map { "\($0), \(ItemKind.piece.label)" } ?? "Related exercises"
    return [name, relatedLabel, piece?.keysLine].compactMap { $0 }.joined(separator: ", ")
  }
}
