#if DEBUG
  import SharedTypes
  import SwiftUI

  // ── Today's plan preview on Practice (#3115): three options, removed at the build ──
  // Every option drops the per-row minutes stepper and has one action that opens the builder.

  enum PlanPreviewOption: String, CaseIterable {
    case a = "A"
    case b = "B"
    case c = "C"
  }

  struct PlanPreviewRow: View {
    let row: PlanRowView
    var reasonPrefix: String?

    private static let barWidth: CGFloat = 4

    var body: some View {
      let ticked = row.keys.filter(\.ticked).map(\.label)
      VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
        HStack(spacing: IntradaSpacing.cardCompact) {
          row.kind.bar.frame(width: Self.barWidth, height: 34).clipShape(Capsule())
          VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
            Text(row.title)
              .font(IntradaFont.cardTitle)
              .foregroundStyle(IntradaColor.ink)
              .fixedSize(horizontal: false, vertical: true)
            Text(reason)
              .font(IntradaFont.secondary)
              .foregroundStyle(IntradaColor.inkSecondary)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          Text("\(row.minutes) min")
            .font(IntradaFont.figure)
            .foregroundStyle(IntradaColor.inkSecondary)
        }
        if !ticked.isEmpty {
          FlowLayout(spacing: IntradaSpacing.xSmall) {
            ForEach(ticked, id: \.self) { TagChip($0) }
          }
          .padding(.leading, Self.barWidth + IntradaSpacing.cardCompact)
        }
      }
      .padding(IntradaSpacing.cardCompact)
      .accessibilityElement(children: .combine)
    }

    private var reason: String {
      guard let reasonPrefix else { return row.reason }
      return "\(reasonPrefix) · \(row.reason)"
    }
  }

  struct PlanPreviewSection: View {
    let option: PlanPreviewOption
    let plan: PlanView

    var body: some View {
      switch option {
      case .a: optionA
      case .b: optionB
      case .c: optionC
      }
    }

    private var allRows: [(row: PlanRowView, isWarmUp: Bool)] {
      (plan.warmUp.map { [($0, true)] } ?? []) + plan.rows.map { ($0, false) }
    }

    private var totalPhrase: String { "\(plan.totalMins) min" }

    // A: one written list under one title; the action is the header link.
    private var optionA: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        SectionHeader(
          title: "Today's plan", caption: totalPhrase,
          action: .init(title: "Change", perform: {}))
        VStack(spacing: 0) {
          ForEach(Array(allRows.enumerated()), id: \.element.row.itemId) { index, entry in
            if index > 0 { HairlineDivider().padding(.leading, IntradaSpacing.card) }
            PlanPreviewRow(row: entry.row, reasonPrefix: entry.isWarmUp ? "Warm-up" : nil)
          }
        }
        .cardSurface()
      }
    }

    // B: today's two sections kept, the action is one outline button under them.
    private var optionB: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.section) {
        if let warmUp = plan.warmUp {
          VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
            SectionTitle("Warm-up")
            PlanPreviewRow(row: warmUp).cardSurface()
          }
        }
        VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
          SectionHeader(title: "Session", trailing: totalPhrase)
          VStack(spacing: 0) {
            ForEach(Array(plan.rows.enumerated()), id: \.element.itemId) { index, row in
              if index > 0 { HairlineDivider().padding(.leading, IntradaSpacing.card) }
              PlanPreviewRow(row: row)
            }
          }
          .cardSurface()
          OutlineButton(title: "Change plan") {}
        }
      }
    }

    // C: one card like a page, labelled parts inside, the action is its last line.
    private var optionC: some View {
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        SectionHeader(title: "Today's plan", trailing: totalPhrase)
        VStack(alignment: .leading, spacing: 0) {
          if let warmUp = plan.warmUp {
            SectionTitle("Warm-up")
              .padding(.horizontal, IntradaSpacing.cardCompact)
              .padding(.top, IntradaSpacing.cardCompact)
            PlanPreviewRow(row: warmUp)
            HairlineDivider()
          }
          SectionTitle("Session")
            .padding(.horizontal, IntradaSpacing.cardCompact)
            .padding(.top, IntradaSpacing.cardCompact)
          ForEach(Array(plan.rows.enumerated()), id: \.element.itemId) { index, row in
            if index > 0 { HairlineDivider().padding(.leading, IntradaSpacing.card) }
            PlanPreviewRow(row: row)
          }
          HairlineDivider()
          Button {
          } label: {
            HStack {
              Text("Change plan")
                .font(IntradaFont.bodyMedium)
                .foregroundStyle(IntradaColor.accent)
              Spacer()
              Image(systemName: "chevron.right")
                .foregroundStyle(IntradaColor.inkSecondary)
            }
            .padding(.horizontal, IntradaSpacing.cardCompact)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
        }
        .cardSurface()
      }
    }
  }

  struct PlanPreviewScene: View {
    let option: PlanPreviewOption
    let plan: PlanView

    var body: some View {
      VStack(spacing: 0) {
        ScrollView {
          PlanPreviewSection(option: option, plan: plan)
            .padding(.horizontal, IntradaSpacing.card)
            .padding(.top, IntradaSpacing.card)
            .padding(.bottom, IntradaSpacing.section)
        }
        VStack {
          BrandBarButton(action: {}) {
            Image(systemName: "play.fill")
            Text(plan.startTitle)
          }
        }
        .padding(.horizontal, IntradaSpacing.card)
        .padding(.top, IntradaSpacing.cardCompact)
        .padding(.bottom, IntradaSpacing.section)
        .background(IntradaColor.paperTop)
        .overlay(alignment: .top) { Rectangle().fill(IntradaColor.hairline).frame(height: 1) }
      }
      .background(IntradaColor.paperTop)
    }
  }

  #Preview("A: header link") {
    PlanPreviewScene(option: .a, plan: .previewTypical).frame(height: 480)
  }
  #Preview("A: with keys") {
    PlanPreviewScene(option: .a, plan: .previewWithKeys).frame(height: 480)
  }
  #Preview("B: outline button") {
    PlanPreviewScene(option: .b, plan: .previewTypical).frame(height: 620)
  }
  #Preview("B: with keys") {
    PlanPreviewScene(option: .b, plan: .previewWithKeys).frame(height: 620)
  }
  #Preview("C: card footer") {
    PlanPreviewScene(option: .c, plan: .previewTypical).frame(height: 620)
  }
  #Preview("C: with keys") {
    PlanPreviewScene(option: .c, plan: .previewWithKeys).frame(height: 620)
  }
  #Preview("C: largest text") {
    PlanPreviewScene(option: .c, plan: .previewTypical)
      .dynamicTypeSize(.xxxLarge)
      .frame(height: 760)
  }
#endif
