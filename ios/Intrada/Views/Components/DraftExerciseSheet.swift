import SharedTypes
import SwiftUI

struct DraftExerciseSheet: View {
  @HotReload private var hotReload
  @Environment(\.dismiss) private var dismiss

  @State private var title = ""
  @State private var key: Key?
  @State private var bpm = ""

  let onDone: (StagedExercise) -> Void

  var body: some View {
    BottomSheet(
      title: "New exercise",
      confirmationIdentifier: "draftExercise.done",
      confirmationDisabled: title.trimmingCharacters(in: .whitespaces).isEmpty,
      dismissesOnDone: false,
      onDone: done,
      leadingAction: { Button("Cancel") { dismiss() } },
      content: {
        ScrollView {
          VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
            VStack(spacing: 0) {
              FormField(
                label: "Title", text: $title, placeholder: "Required",
                identifier: "draftExercise.title")
              HairlineDivider()
              KeyPicker(label: "Key", key: $key)
              HairlineDivider()
              FormField(
                label: "Beats per minute", text: $bpm, keyboard: .numberPad,
                identifier: "draftExercise.bpm")
            }
            .cardSurface()

            Text("It joins the list here.")
              .font(IntradaFont.secondary)
              .foregroundStyle(IntradaColor.inkSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .padding(IntradaSpacing.card)
        }
      }
    )
  }

  private func done() {
    onDone(
      .draft(
        id: UUID(), title: title, key: key, bpm: bpm.trimmingCharacters(in: .whitespaces)))
    dismiss()
  }
}

#if DEBUG
  #Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
      DraftExerciseSheet(onDone: { _ in })
    }
  }
#endif
