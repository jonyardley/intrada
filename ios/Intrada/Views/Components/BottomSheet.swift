import SwiftUI

/// Shared bottom-sheet chrome; Done runs `onDone` then dismisses.
struct BottomSheet<Content: View, LeadingAction: View>: View {
  @HotReload private var hotReload
  private let title: String
  private let detents: Set<PresentationDetent>
  private let fitsContent: Bool
  private let confirmationLabel: String
  private let confirmationIdentifier: String
  private let confirmationDisabled: Bool
  private let dismissesOnDone: Bool
  private let onFittedHeight: (CGFloat) -> Void
  private let onDone: () -> Void
  private let leadingAction: LeadingAction
  private let content: Content

  @Environment(\.dismiss) private var dismiss
  @State private var contentHeight: CGFloat = 0

  init(
    title: String,
    detents: Set<PresentationDetent> = [.medium, .large],
    fitsContent: Bool = false,
    confirmationLabel: String = "Done",
    confirmationIdentifier: String = "sheet.done",
    confirmationDisabled: Bool = false,
    dismissesOnDone: Bool = true,
    onFittedHeight: @escaping (CGFloat) -> Void = { _ in },
    onDone: @escaping () -> Void = {},
    @ViewBuilder leadingAction: () -> LeadingAction,
    @ViewBuilder content: () -> Content
  ) {
    self.title = title
    self.detents = detents
    self.fitsContent = fitsContent
    self.confirmationLabel = confirmationLabel
    self.confirmationIdentifier = confirmationIdentifier
    self.confirmationDisabled = confirmationDisabled
    self.dismissesOnDone = dismissesOnDone
    self.onFittedHeight = onFittedHeight
    self.onDone = onDone
    self.leadingAction = leadingAction()
    self.content = content()
  }

  var body: some View {
    NavigationStack {
      ZStack {
        IntradaColor.paperTop.ignoresSafeArea()
        if fitsContent {
          ScrollView {
            VStack(spacing: 0) { content }
              .onGeometryChange(for: CGFloat.self) {
                $0.size.height
              } action: {
                contentHeight = $0
                onFittedHeight($0 + Self.barHeight)
              }
          }
        } else {
          VStack(spacing: 0) { content }
        }
      }
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { leadingAction }
        ToolbarItem(placement: .confirmationAction) {
          Button(confirmationLabel) {
            onDone()
            if dismissesOnDone { dismiss() }
          }
          .disabled(confirmationDisabled)
          .accessibilityIdentifier(confirmationIdentifier)
        }
      }
    }
    .presentationDetents(fitsContent ? [fitted, .large] : detents)
  }

  private var fitted: PresentationDetent {
    .height(contentHeight > 0 ? contentHeight + Self.barHeight : Self.openingHeight)
  }

  /// The inline title bar and grabber above the content.
  private static var barHeight: CGFloat { 64 }
  private static var openingHeight: CGFloat { 320 }
}

extension BottomSheet where LeadingAction == EmptyView {
  init(
    title: String,
    detents: Set<PresentationDetent> = [.medium, .large],
    fitsContent: Bool = false,
    confirmationLabel: String = "Done",
    confirmationIdentifier: String = "sheet.done",
    confirmationDisabled: Bool = false,
    onDone: @escaping () -> Void = {},
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      title: title, detents: detents, fitsContent: fitsContent,
      confirmationLabel: confirmationLabel, confirmationIdentifier: confirmationIdentifier,
      confirmationDisabled: confirmationDisabled, onDone: onDone,
      leadingAction: { EmptyView() }, content: content)
  }
}
