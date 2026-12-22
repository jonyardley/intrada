import SwiftUI

/// Redraws the view that holds it when InjectionLite loads edited code into the
/// running Debug app on the simulator (#3245); does nothing in Release.
@MainActor
@propertyWrapper
struct HotReload: DynamicProperty {
  #if DEBUG
    // ObservableObject, not @Observable: a DynamicProperty's subscription
    // invalidates the view without its body reading anything.
    @ObservedObject private var reloads = HotReloadCounter.shared
  #endif

  // Not Void: Swift warns on every property inferred as Void.
  var wrappedValue: Self { self }
}

#if DEBUG
  @MainActor
  final class HotReloadCounter: ObservableObject {
    static let shared = HotReloadCounter()
    @Published private(set) var count = 0

    private init() {
      // `just ios-hot` sends the package's compile errors to a file, where they
      // would sit in a buffer unseen.
      if ProcessInfo.processInfo.environment["INJECTION_DIRECTORIES"] != nil {
        setvbuf(stdout, nil, _IOLBF, 0)
      }
      NotificationCenter.default.addObserver(
        forName: Notification.Name("INJECTION_BUNDLE_NOTIFICATION"), object: nil, queue: .main
      ) { _ in
        MainActor.assumeIsolated { HotReloadCounter.shared.count += 1 }
      }
    }
  }
#endif
