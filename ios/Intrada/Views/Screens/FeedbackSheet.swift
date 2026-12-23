import SwiftUI
import UIKit

/// Send feedback during the beta (#598): a note, and from a shake the screen
/// the tester was on, sent to Sentry with the build and recent steps.
struct FeedbackSheet: View {
  @HotReload private var hotReload
  @Environment(\.dismiss) private var dismiss

  let screenshot: Data?
  let onFittedHeight: (CGFloat) -> Void
  @State private var note = ""
  @State private var includeScreenshot = true
  @FocusState private var noteFocused: Bool

  init(screenshot: Data? = nil, onFittedHeight: @escaping (CGFloat) -> Void = { _ in }) {
    self.screenshot = screenshot
    self.onFittedHeight = onFittedHeight
  }

  private var report: FeedbackReport? {
    FeedbackReport(note: note, screenshot: screenshot, includeScreenshot: includeScreenshot)
  }

  var body: some View {
    BottomSheet(
      title: "Feedback",
      fitsContent: true,
      confirmationLabel: "Send",
      confirmationIdentifier: "feedback.send",
      confirmationDisabled: report == nil,
      dismissesOnDone: false,
      onFittedHeight: onFittedHeight,
      onDone: send,
      leadingAction: {
        Button("Cancel") { dismiss() }
          .accessibilityIdentifier("feedback.cancel")
      },
      content: {
        VStack(alignment: .leading, spacing: IntradaSpacing.card) {
          FieldCard("Note") {
            TextField("Bug or idea", text: $note, axis: .vertical)
              .lineLimit(4...8)
              .font(IntradaFont.body)
              .foregroundStyle(IntradaColor.ink)
              .focused($noteFocused)
              .accessibilityIdentifier("feedback.note")
          }
          if let image = screenshot.flatMap(UIImage.init(data:)) {
            screenshotCard(image)
          }
        }
        .padding(IntradaSpacing.card)
      }
    )
    .interactiveDismissDisabled(!note.isEmpty)
    .onAppear { noteFocused = true }
    // Hosted outside RootView, so the app's text cap misses it (#1411).
    .dynamicTypeSize(.xSmall ... .xxxLarge)
  }

  @ViewBuilder
  private func screenshotCard(_ image: UIImage) -> some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      SwitchRow(
        title: "Include screenshot", isOn: $includeScreenshot,
        identifier: "feedback.includeScreenshot.toggle")
      if includeScreenshot {
        Image(uiImage: image)
          .resizable()
          .scaledToFit()
          .frame(maxHeight: 220)
          .clipShape(RoundedRectangle(cornerRadius: IntradaRadius.card))
          .overlay(
            RoundedRectangle(cornerRadius: IntradaRadius.card)
              .stroke(IntradaColor.divider, lineWidth: 1)
          )
          .frame(maxWidth: .infinity)
          .accessibilityLabel("Screenshot of the screen you were on")
      }
    }
    .fieldCardSurface()
  }

  private func send() {
    guard let report else { return }
    FeedbackReport.send(report)
    Haptic.success.play()
    dismiss()
  }
}

#if DEBUG
  #Preview("From Profile") {
    FeedbackSheet()
  }

  #Preview("From a shake") {
    FeedbackSheet(screenshot: UIImage(systemName: "music.note.list")?.pngData())
  }
#endif
