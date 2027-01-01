import SharedTypes
import SwiftUI

struct RootView: View {
  @HotReload private var hotReload
  @Environment(Store.self) private var store
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.intradaMotionDisabled) private var motionDisabled

  enum AppTab {
    case library, practice, routines, progress
  }

  @State private var selectedTab: AppTab = .library
  /// One per app: `isIdleTimerDisabled` is process-global, so two would race.
  @State private var wakeLock = ScreenWakeLock.system()
  /// Held here, not bound to the core's flag: saving the profile in step two
  /// clears that flag while step three is still to come.
  @State private var showingFirstRun = false
  /// Paper from the first frame until launch knows whether the returning
  /// splash plays, so the Library never shows ahead of it.
  @State private var launch: ReturningSplash.Phase =
    UITestFlags.seedSampleData || UITestFlags.animationsDisabled ? .done : .deciding

  init() {
    Self.applyTabBarAppearance()
    Self.applyNavBarAppearance()
  }

  #if DEBUG
    init(previewTab: AppTab) {
      self.init()
      _selectedTab = State(initialValue: previewTab)
    }
  #endif

  var body: some View {
    TabView(selection: $selectedTab) {
      LibrarySplitView().screenTransaction("Library")
        .tabItem { Label("Library", systemImage: "books.vertical") }
        .tag(AppTab.library)
      PracticeSplitView().screenTransaction("Practice")
        .tabItem { Label("Practice", systemImage: "timer") }
        .tag(AppTab.practice)
      RoutinesScreen().screenTransaction("Routines")
        .tabItem { Label("Routines", systemImage: "music.note.list") }
        .tag(AppTab.routines)
      AnalyticsScreen().screenTransaction("Progress")
        .tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }
        .tag(AppTab.progress)
    }
    .tint(IntradaColor.accent)
    // State-driven: building can now start outside the Practice tab (the
    // exercise detail's "Practise this"), and the builder only presents from
    // PracticeScreen's navigationDestination — so follow the core there.
    .onChange(of: store.viewModel?.buildingSetlist != nil) { _, isBuilding in
      if isBuilding { selectedTab = .practice }
    }
    // The session player takes over the whole screen (no tab bar) while the core
    // is Active or Summary — "the app disappears during practice". State-driven:
    // the core drives presentation and dismissal (Save/Discard → Idle), so there's
    // no interactive dismiss to honour.
    .fullScreenCover(isPresented: playerBinding) {
      PlayerHost().environment(store).environment(\.screenWakeLock, wakeLock)
        .marker(markerColour)
        .environment(\.scoreRange, scoreRange)
    }
    .fullScreenCover(isPresented: $showingFirstRun) {
      FirstRunScreen(intro: .play) { added in
        showingFirstRun = false
        if launch == .welcome { launch = .done }
        if added { selectedTab = .practice }
      }
      .environment(store)
      .marker(markerColour)
      .presentationBackground(IntradaColor.paperTop)
      .onAppear { if launch == .welcome { launch = .done } }
    }
    .onChange(of: store.viewModel?.firstRun.showsWelcome == true, initial: true) { _, shows in
      // No slide-up, so the splash starts on the paper the launch screen showed.
      guard shows else { return }
      var instant = Transaction()
      instant.disablesAnimations = true
      withTransaction(instant) { showingFirstRun = true }
    }
    // App-level surfaces below the status bar, above all tabs. Empty when there's
    // nothing to show, so it adds no inset (keeps the plain shell unchanged).
    .safeAreaInset(edge: .top, spacing: 0) {
      AppBannerStack()
    }
    .overlay {
      if !motionDisabled {
        if launch.holdsPaper {
          PaperBackground()
        } else if launch == .playing {
          ReturningSplash { launch = .done }
        }
      }
    }
    .task {
      store.reportUtcOffset()
      // Default (incl. plain DEBUG runs): the Library hydrates from the
      // on-device store so saved items survive restarts. Seeding is opt-in via
      // --seed-sample-data (ios-run-sim.sh / CI screenshots / E2E); it loads
      // demo data and skips StartApp so hydration can't clobber it.
      if seedSampleData {
        store.send(.loadSampleData)
      } else {
        store.send(.startApp)
        store.restorePersistedSort()
        if UITestFlags.resetProfile { store.forgetPersistedProfileDefaultsAndFirstRun() }
        store.restorePersistedProfile()
        store.restorePersistedPracticeDefaults()
        store.restorePersistedFirstRun()
        if UITestFlags.skipWelcome { store.send(.firstRun(.skipWelcome)) }
        store.loadRecoverableSession()
      }
      if launch == .deciding { launch = await ReturningSplash.decide(for: store) }
    }
    // Re-report on foreground: the offset moves under a resident app on DST
    // turnover or travel, and analytics' day boundary must move with it.
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { store.reportUtcOffset() }
    }
    .marker(markerColour)
    .environment(\.scoreRange, scoreRange)
    .environment(\.openPractice, OpenPractice { selectedTab = .practice })
    .environment(\.openLibrary, OpenPractice { selectedTab = .library })
  }

  /// The core's chosen highlighter, applied above every tab and the player
  /// cover so the whole app follows one swatch (#1677).
  private var markerColour: HighlighterColour {
    store.viewModel?.profile.colour ?? .butter
  }

  private var scoreRange: ClosedRange<Int> {
    store.viewModel?.limits.scoreRange ?? EnvironmentValues().scoreRange
  }

  private var playerBinding: Binding<Bool> {
    Binding(
      get: { store.viewModel?.activeSession != nil || store.viewModel?.summary != nil },
      set: { _ in })  // no interactive dismiss — the core owns the session phase
  }

  private var seedSampleData: Bool { UITestFlags.seedSampleData }

  private static func applyTabBarAppearance() {
    let appearance = UITabBarAppearance()
    appearance.configureWithOpaqueBackground()
    appearance.backgroundColor = UIColor(IntradaColor.surfaceSunken)

    // iOS 26's glass tab bar styles itself and ignores these item colours; they
    // apply on iOS 25 and earlier (active tint also comes from `.tint`).
    let normal = appearance.stackedLayoutAppearance.normal
    normal.iconColor = UIColor(IntradaColor.inkSecondary)
    normal.titleTextAttributes = [.foregroundColor: UIColor(IntradaColor.inkSecondary)]

    let selected = appearance.stackedLayoutAppearance.selected
    selected.iconColor = UIColor(IntradaColor.accent)
    selected.titleTextAttributes = [.foregroundColor: UIColor(IntradaColor.accent)]

    UITabBar.appearance().standardAppearance = appearance
    UITabBar.appearance().scrollEdgeAppearance = appearance
  }

  private static func applyNavBarAppearance() {
    let appearance = UINavigationBarAppearance()
    appearance.configureWithOpaqueBackground()
    // The fill hides the blur, but without a blur iOS 26 bar button items lose
    // their glass pill on any bar, transparent (#1829) or opaque (#1868). Pages
    // hide this ground to show the paper fade (#2638); sheets keep it.
    appearance.backgroundEffect = UIBlurEffect(style: .systemChromeMaterial)
    appearance.backgroundColor = UIColor(IntradaColor.paperTop)
    appearance.shadowColor = .clear
    let ink = UIColor(IntradaColor.ink)
    if let large = UIFont(name: IntradaFont.Hanken.semibold, size: IntradaFont.pageTitleSize) {
      appearance.largeTitleTextAttributes = [.font: large, .foregroundColor: ink]
    }
    if let inline = UIFont(name: IntradaFont.Hanken.semibold, size: IntradaFont.cardTitleSize) {
      appearance.titleTextAttributes = [.font: inline, .foregroundColor: ink]
    }
    UINavigationBar.appearance().standardAppearance = appearance
    UINavigationBar.appearance().scrollEdgeAppearance = appearance
    UINavigationBar.appearance().compactAppearance = appearance
  }
}

#if DEBUG
  #Preview {
    RootView()
      .environment(Store.previewSeeded)
  }
#endif

/// Switches to the Practice tab. RootView follows `buildingSetlist` only when it
/// changes, so a build already open needs the tab switched by hand.
struct OpenPractice: Sendable {
  let callAsFunction: @MainActor @Sendable () -> Void
}

private struct OpenPracticeKey: EnvironmentKey {
  static let defaultValue = OpenPractice {}
}

private struct OpenLibraryKey: EnvironmentKey {
  static let defaultValue = OpenPractice {}
}

extension EnvironmentValues {
  var openPractice: OpenPractice {
    get { self[OpenPracticeKey.self] }
    set { self[OpenPracticeKey.self] = newValue }
  }

  /// Switches to the Library tab, where an item's warm-up switch lives (#3007).
  var openLibrary: OpenPractice {
    get { self[OpenLibraryKey.self] }
    set { self[OpenLibraryKey.self] = newValue }
  }
}

extension PlaceholderAction {
  @MainActor static func buildSession(identifier: String, store: Store, openPractice: OpenPractice)
    -> PlaceholderAction
  {
    PlaceholderAction(title: "Build a session", identifier: identifier) {
      if store.viewModel?.buildingSetlist != nil {
        openPractice.callAsFunction()
      } else {
        store.send(.session(.startBuilding))
      }
    }
  }
}
