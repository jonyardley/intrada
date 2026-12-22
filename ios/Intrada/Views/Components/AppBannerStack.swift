import SharedTypes
import SwiftUI

enum AppBanner: Equatable, Identifiable {
  case halted
  case storageUnavailable
  case error(String)
  case notice(String)
  case undoDelete(String)
  case undoPhoto(String)

  static let storageMessage = "Storage unavailable · changes this session won't be saved."

  static let undoLifetime: Duration = .seconds(5)

  static func stack(
    halted: Bool, degraded: Bool, error: String?, notice: String?, undoDelete: String?,
    undoPhoto: String?
  ) -> [AppBanner] {
    var banners: [AppBanner] = []
    if halted { banners.append(.halted) }
    if degraded { banners.append(.storageUnavailable) }
    if let error { banners.append(.error(error)) }
    if let notice { banners.append(.notice(notice)) }
    if let undoDelete { banners.append(.undoDelete(undoDelete)) }
    if let undoPhoto { banners.append(.undoPhoto(undoPhoto)) }
    return banners
  }

  var id: String {
    switch self {
    case .halted: "halted"
    case .storageUnavailable: "storage"
    case .error: "error"
    case .notice: "notice"
    case .undoDelete: "undoDelete"
    case .undoPhoto: "undoPhoto"
    }
  }
}

/// App-level banners below the status bar, shared by the tab shell and the
/// player cover so neither loses one the other shows (#2036).
struct AppBannerStack: View {
  @HotReload private var hotReload
  @Environment(Store.self) private var store

  var body: some View {
    VStack(spacing: 0) {
      ForEach(banners) { banner in
        row(banner)
      }
    }
  }

  private var banners: [AppBanner] {
    AppBanner.stack(
      halted: store.halted, degraded: store.degraded,
      error: store.viewModel?.error, notice: store.viewModel?.notice,
      undoDelete: store.viewModel?.undoDelete, undoPhoto: store.viewModel?.undoPhoto)
  }

  @ViewBuilder
  private func row(_ banner: AppBanner) -> some View {
    switch banner {
    case .halted:
      GlobalBanner(message: Store.haltedMessage)
    case .storageUnavailable:
      GlobalBanner(message: AppBanner.storageMessage)
    case .error(let message):
      GlobalBanner(message: message) { store.send(.clearError) }
    case .notice(let message):
      GlobalBanner(message: message, tone: .notice) { store.send(.clearNotice) }
    case .undoDelete(let message):
      GlobalBanner(
        message: message, tone: .notice,
        action: .init(label: "Undo") {
          store.send(.session(.undoDelete(now: SessionClock.nowRFC3339())))
        }
      ) { store.send(.session(.dismissUndoDelete)) }
      .task { await closeAfterLifetime(.session(.dismissUndoDelete)) }
    case .undoPhoto(let message):
      GlobalBanner(
        message: message, tone: .notice,
        action: .init(label: "Undo") { store.send(.item(.undoClearPhoto)) }
      ) { store.send(.item(.dismissUndoClearPhoto)) }
      .task { await closeAfterLifetime(.item(.dismissUndoClearPhoto)) }
    }
  }

  /// A VoiceOver user may need longer than the lifetime to reach Undo (WCAG 2.2.1),
  /// so the banner waits for them; checked after the wait, as it can turn on meanwhile.
  private func closeAfterLifetime(_ dismiss: Event) async {
    guard (try? await Task.sleep(for: AppBanner.undoLifetime)) != nil else { return }
    guard !UIAccessibility.isVoiceOverRunning, !UITestFlags.undoBannersStay else { return }
    store.send(dismiss)
  }
}
