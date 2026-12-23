import SharedTypes

extension SetlistEntryView {
  /// Today's keys on a builder row: one by name, several as a count.
  var keysLine: String? {
    planTags.count > 1 ? "\(planTags.count) keys" : planTags.first
  }
}
