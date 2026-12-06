#if DEBUG
  import SharedTypes
  import SwiftUI

  // ── Session length fit (#3112): three start bars, removed at the build ──

  enum FitSketchOption: String, CaseIterable {
    case a = "A"
    case b = "B"
    case c = "C"
  }

  enum FitSketchState: CaseIterable {
    case over
    case exact
    case under
  }

  enum FitSketchData {
    static let lengthMins = 10
    static let planMins = 21

    static func usedMins(_ state: FitSketchState) -> Int {
      switch state {
      case .over: planMins
      case .exact: lengthMins
      case .under: 6
      }
    }

    static func summary(_ state: FitSketchState) -> String {
      "\(usedMins(state)) of \(lengthMins) min"
    }

    static func stateLine(_ state: FitSketchState) -> String {
      switch state {
      case .over: "\(planMins - lengthMins) min over"
      case .exact: "Fits exactly"
      case .under: "\(lengthMins - usedMins(state)) min left"
      }
    }

    static func fitState(_ state: FitSketchState) -> FitState {
      switch state {
      case .over: .over
      case .exact: .exact
      case .under: .under
      }
    }
  }

  struct SessionLengthFitStartBar: View {
    let option: FitSketchOption
    let state: FitSketchState

    var body: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
        MinutesUsedMeter(
          summary: FitSketchData.summary(state), stateLine: FitSketchData.stateLine(state),
          usedMins: FitSketchData.usedMins(state), lengthMins: FitSketchData.lengthMins,
          state: FitSketchData.fitState(state))
        offers
        BrandBarButton(action: {}) {
          Image(systemName: "play.fill")
          Text(startTitle).multilineTextAlignment(.center)
        }
      }
      .padding(.horizontal, IntradaSpacing.card)
      .padding(.top, IntradaSpacing.cardCompact)
      .padding(.bottom, IntradaSpacing.section)
      .background(IntradaColor.paperTop)
      .overlay(alignment: .top) { Rectangle().fill(IntradaColor.hairline).frame(height: 1) }
    }

    private var startTitle: String {
      switch (option, state) {
      case (.b, .over): "Start session"
      case (.c, .over): "Make it \(FitSketchData.planMins) min and start"
      default: "Start \(FitSketchData.lengthMins) min session"
      }
    }

    private var offerTitles: [String] {
      switch (option, state) {
      case (_, .exact): []
      case (_, .under): ["Fill with suggestions", "Stretch to fit"]
      case (.a, .over): ["Make it \(FitSketchData.planMins) min", "Trim to fit"]
      case (.b, .over): ["Trim to fit", "Drop last item"]
      case (.c, .over): ["Trim to fit"]
      }
    }

    @ViewBuilder private var offers: some View {
      if !offerTitles.isEmpty {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: IntradaSpacing.controlGap) { buttons }
          VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) { buttons }
        }
      }
    }

    private var buttons: some View {
      ForEach(offerTitles, id: \.self) { OutlineButton(title: $0) {} }
    }
  }

  /// Option B after Start is pressed while over: the bar under a scrim, and the sheet.
  struct SessionLengthFitSheetScene: View {
    var body: some View {
      ZStack(alignment: .bottom) {
        IntradaColor.paperTop
        VStack(spacing: 0) {
          Spacer()
          SessionLengthFitStartBar(option: .b, state: .over)
        }
        IntradaColor.sheetScrim
        BottomSheet(title: "Session length", confirmationLabel: "Cancel") {
          VStack(alignment: .leading, spacing: IntradaSpacing.section) {
            Text(
              "Your plan is \(FitSketchData.planMins) min and the session is \(FitSketchData.lengthMins) min."
            )
            .font(IntradaFont.body).foregroundStyle(IntradaColor.ink)
            VStack(spacing: IntradaSpacing.controlGap) {
              BrandBarButton(action: {}) { Text("Make it \(FitSketchData.planMins) min") }
              OutlineButton(title: "Trim to \(FitSketchData.lengthMins) min") {}
              Button {
              } label: {
                Text("Start anyway, the rest shortens")
                  .font(IntradaFont.label).foregroundStyle(IntradaColor.ink)
                  .frame(minHeight: 44)
              }
              .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
          }
          .padding(IntradaSpacing.card)
        }
        .frame(height: 380)
        .clipShape(
          UnevenRoundedRectangle(
            topLeadingRadius: IntradaRadius.card, topTrailingRadius: IntradaRadius.card))
      }
    }
  }

  #Preview("A: bar, all states") {
    VStack(spacing: IntradaSpacing.section) {
      ForEach(FitSketchState.allCases, id: \.self) { SessionLengthFitStartBar(option: .a, state: $0) }
    }
  }

  #Preview("B: bar, all states") {
    VStack(spacing: IntradaSpacing.section) {
      ForEach(FitSketchState.allCases, id: \.self) { SessionLengthFitStartBar(option: .b, state: $0) }
    }
  }

  #Preview("B: sheet") {
    SessionLengthFitSheetScene().frame(height: 600)
  }

  #Preview("C: bar, all states") {
    VStack(spacing: IntradaSpacing.section) {
      ForEach(FitSketchState.allCases, id: \.self) { SessionLengthFitStartBar(option: .c, state: $0) }
    }
  }

  #Preview("C: over, large text") {
    SessionLengthFitStartBar(option: .c, state: .over).dynamicTypeSize(.xxxLarge)
  }
#endif
