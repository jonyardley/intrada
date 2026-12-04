import SharedTypes

enum ReflectionHandoff {
  /// A halted app has no core error to read, and a retry can never succeed (#2009).
  @MainActor static func refusalMessage(halted: Bool, error: String?) -> String {
    if halted { return Store.haltedMessage }
    return error ?? "Couldn't save. Try again."
  }

  /// The core refuses Back only when the item already has all its plays (#3116).
  @MainActor static func backRefusalMessage(halted: Bool) -> String {
    if halted { return Store.haltedMessage }
    return "This item has all its plays, so save or skip to carry on."
  }
}
