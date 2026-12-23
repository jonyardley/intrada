import SharedTypes

extension PlanRowView {
  var spokenSummary: String {
    [title, kind.label, reason].joined(separator: ", ")
  }
}
