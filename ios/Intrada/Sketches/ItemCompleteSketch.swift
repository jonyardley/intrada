#if DEBUG
  import SharedTypes
  import SwiftUI

  // Options for #3116: item complete on a full screen, with a way back to the item.
  // Each wraps the real ReflectionSheet and differs only in where Back sits.

  private struct SketchSheet: View {
    var body: some View {
      ReflectionSheet(
        itemTitle: "Scales · D♭", elapsedDisplay: "7:00", tempoTarget: nil,
        tempoRows: [.preview("p1", lastScore: 7, startScore: 7)],
        plays: [.preview("p1", nil, "7:00")],
        limits: .preview,
        onSave: { _ in }, onSkip: {})
    }
  }

  /// Option A: a bar along the top, Back to item at its left, as a pushed screen has.
  struct ItemCompleteOptionA: View {
    var body: some View {
      ZStack {
        PaperBackground()
        VStack(spacing: 0) {
          HStack {
            Button {
            } label: {
              HStack(spacing: IntradaSpacing.xSmall) {
                Image(systemName: "chevron.left").iconSize(.caption, weight: .semibold)
                Text("Back to item").font(IntradaFont.bodyMedium)
              }
              .foregroundStyle(IntradaColor.ink)
              .frame(minHeight: 44)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("reflection.back")
            Spacer()
          }
          .padding(.horizontal, IntradaSpacing.section)
          SketchSheet()
        }
      }
    }
  }

  /// Option B: Back to item as a quiet action under Skip, at the foot of the screen.
  struct ItemCompleteOptionB: View {
    var body: some View {
      ZStack {
        PaperBackground()
        SketchSheet()
          .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
            } label: {
              Text("Back to item")
                .font(IntradaFont.bodyMedium)
                .foregroundStyle(IntradaColor.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("reflection.back")
            .padding(.bottom, IntradaSpacing.cardCompact)
          }
      }
    }
  }

  /// Option C: a hairline-topped bar at the foot, Back to item at its left.
  struct ItemCompleteOptionC: View {
    var body: some View {
      ZStack {
        PaperBackground()
        SketchSheet()
          .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
              HairlineDivider()
              HStack {
                Button {
                } label: {
                  HStack(spacing: IntradaSpacing.xSmall) {
                    Image(systemName: "chevron.left").iconSize(.caption, weight: .semibold)
                    Text("Back to item")
                  }
                  .frame(minHeight: 44)
                  .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("reflection.back")
                Spacer()
              }
              .font(IntradaFont.bodyMedium)
              .foregroundStyle(IntradaColor.ink)
              .padding(.horizontal, IntradaSpacing.section)
            }
            .background(IntradaColor.paperTop)
          }
      }
    }
  }

  #Preview("A, top bar") { ItemCompleteOptionA() }
  #Preview("B, under Skip") { ItemCompleteOptionB() }
  #Preview("C, foot bar") { ItemCompleteOptionC() }
#endif
