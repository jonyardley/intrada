import SwiftUI

/// Bottom sheet for filtering the Library by tags. Lists the whole tag
/// vocabulary; tapping toggles a tag in the active filter (the core applies OR
/// semantics — any selected tag matches). The shell supplies `available` +
/// `selected` and writes back via `onChange`; this view owns no domain logic.
struct TagFilterSheet: View {
  @HotReload private var hotReload
  let available: [String]
  let selected: [String]
  let onChange: ([String]) -> Void

  var body: some View {
    BottomSheet(
      title: "Filter by tag",
      fitsContent: available.isEmpty,
      leadingAction: {
        Button("Clear", action: { onChange([]) })
          .disabled(selected.isEmpty)
      },
      content: {
        if available.isEmpty {
          PlaceholderContent(
            systemImage: "tag",
            message: "No tags yet. Add tags to items to filter by them.",
            fillsHeight: false)
        } else {
          ScrollView {
            VStack(spacing: 0) {
              ForEach(available, id: \.self) { tag in
                let isOn = isSelected(tag)
                Button {
                  toggle(tag, isOn: isOn)
                } label: {
                  HStack(spacing: IntradaSpacing.cardCompact) {
                    Text(tag)
                      .font(IntradaFont.body)
                      .foregroundStyle(IntradaColor.ink)
                    Spacer(minLength: 0)
                    if isOn {
                      Image(systemName: "checkmark")
                        .font(IntradaFont.bodyMedium)
                        .foregroundStyle(IntradaColor.accent)
                    }
                  }
                  .padding(.vertical, IntradaSpacing.card)
                  .padding(.horizontal, IntradaSpacing.card)
                  .frame(maxWidth: .infinity, alignment: .leading)
                  .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)

                if tag != available.last {
                  HairlineDivider().padding(.leading, IntradaSpacing.card)
                }
              }
            }
            .cardSurface()
            .padding(IntradaSpacing.card)
          }
        }
      })
  }

  private func isSelected(_ tag: String) -> Bool {
    selected.contains { $0.localizedCaseInsensitiveCompare(tag) == .orderedSame }
  }

  private func toggle(_ tag: String, isOn: Bool) {
    var next = selected.filter { $0.localizedCaseInsensitiveCompare(tag) != .orderedSame }
    if !isOn { next.append(tag) }
    onChange(next)
    Haptic.selection.play()
  }
}

#if DEBUG
  #Preview {
    TagFilterSheet(
      available: ["classical", "jazz", "recital", "warm-up", "technique"],
      selected: ["jazz", "recital"],
      onChange: { _ in })
  }
#endif
