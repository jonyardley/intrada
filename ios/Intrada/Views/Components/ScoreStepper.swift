import SwiftUI

/// A number nudged with minus and plus in thin rings (T39), with a word under
/// it saying where a score came from or what unit a length is in. The caller
/// owns the number, the range from the core's limits and the write.
struct ScoreStepper: View {
  @HotReload private var hotReload
  enum Origin {
    case lastTime, today, suggested, notScored

    var caption: String {
      switch self {
      case .lastTime: "last time"
      case .today: "today"
      case .suggested: "suggested"
      case .notScored: "not set"
      }
    }
  }

  enum Caption {
    case origin(Origin)
    case unit(String)

    var text: String {
      switch self {
      case .origin(let origin): origin.caption
      case .unit(let unit): unit
      }
    }
  }

  let score: Int
  let caption: Caption
  let range: ClosedRange<Int>
  let step: Int
  let figure: Font
  let typing: Bool
  let accessibilityLabel: String
  let accessibilityValue: String?
  let onChange: (Int) -> Void

  @State private var draft = ""
  @State private var scoreBeforeTyping: Int?
  @State private var lastSent: Int?
  @State private var heldScore: Int?
  @FocusState private var typingFocused: Bool

  init(
    score: Int, caption: Caption, range: ClosedRange<Int>, step: Int = 1,
    figure: Font = IntradaFont.title, typing: Bool = false,
    accessibilityLabel: String, accessibilityValue: String? = nil,
    onChange: @escaping (Int) -> Void
  ) {
    self.score = score
    self.caption = caption
    self.range = range
    self.step = step
    self.figure = figure
    self.typing = typing
    self.accessibilityLabel = accessibilityLabel
    self.accessibilityValue = accessibilityValue
    self.onChange = onChange
  }

  init(
    score: Int, origin: Origin, range: ClosedRange<Int>, accessibilityLabel: String,
    onChange: @escaping (Int) -> Void
  ) {
    self.init(
      score: score, caption: .origin(origin), range: range,
      accessibilityLabel: accessibilityLabel, onChange: onChange)
  }

  var body: some View {
    HStack(spacing: 0) {
      TempoStepButton(
        systemImage: "minus", label: "Lower", isEnabled: canLower,
        onHold: { held(by: -1, first: $0) }
      ) {
        ringTapped(by: -1)
      }
      valueColumn
      TempoStepButton(
        systemImage: "plus", label: "Higher", isEnabled: canRaise,
        onHold: { held(by: 1, first: $0) }
      ) {
        ringTapped(by: 1)
      }
    }
    .fixedSize()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityValue(spokenValue)
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment where canRaise:
        Haptic.selection.play()
        onChange(stepped(by: 1))
      case .decrement where canLower:
        Haptic.selection.play()
        onChange(stepped(by: -1))
      default:
        break
      }
    }
    .accessibilityAction(.default, numberTapped)
    .accessibilityHint(isUnsetScore ? "Sets this confidence as shown" : "")
  }

  @ViewBuilder private var valueColumn: some View {
    if typing {
      Button(action: numberTapped) { column }
        .buttonStyle(PressRebound())
        .overlay { typingField }
    } else if isUnsetScore {
      Button(action: numberTapped) { column }
        .buttonStyle(PressRebound())
    } else {
      column
    }
  }

  /// Scales with caption text so every row grows together and the rings line up (#3108).
  @ScaledMetric(relativeTo: .caption) private var columnMinWidth: CGFloat = 72

  private var column: some View {
    ZStack {
      // Holds the row's height when a tap takes the word away at large text.
      captionedNumber.opacity(isSetToday ? 0 : 1)
      if isSetToday { number }
    }
    .opacity(typingFocused ? 0 : 1)
    // Keeps a caption that outgrows the column at large text clear of the rings.
    .padding(.horizontal, IntradaSpacing.xSmall)
    .frame(minWidth: columnMinWidth, minHeight: 44)
    .contentShape(Rectangle())
  }

  private var number: some View {
    Text("\(score)")
      .font(figureFont)
      .monospacedDigit()
      .foregroundStyle(figureTint)
  }

  private var captionedNumber: some View {
    VStack(spacing: 0) {
      number
      Text(caption.text)
        .font(IntradaFont.small)
        .foregroundStyle(IntradaColor.inkSecondary)
        .lineLimit(1)
        .fixedSize()
    }
  }

  /// Always present when typing is on, so focus can land on it; seen only while typing.
  private var typingField: some View {
    TextField("", text: $draft)
      .keyboardType(.numberPad)
      .focused($typingFocused)
      .multilineTextAlignment(.center)
      .fixedSize()
      .font(figure)
      .monospacedDigit()
      .foregroundStyle(IntradaColor.ink)
      .opacity(typingFocused ? 1 : 0)
      .allowsHitTesting(typingFocused)
      .accessibilityHidden(!typingFocused)
      .onChange(of: typingFocused) { _, now in
        if now {
          draft = "\(score)"
          scoreBeforeTyping = score
          lastSent = score
        } else if let saved = scoreBeforeTyping {
          typingEnded(draft: draft, saved: saved, lastSent: lastSent ?? score)
          scoreBeforeTyping = nil
          lastSent = nil
        }
      }
      .onChange(of: draft) { _, typed in
        guard typingFocused, let sent = draftChanged(typed, lastSent: lastSent ?? score) else {
          return
        }
        lastSent = sent
      }
      .toolbar {
        if typingFocused {
          ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Done") { typingFocused = false }
          }
        }
      }
  }

  var canLower: Bool { score > range.lowerBound }
  var canRaise: Bool { score < range.upperBound }
  var spokenValue: String { accessibilityValue ?? "\(score), \(caption.text)" }

  func stepped(by steps: Int) -> Int {
    clamped(score + steps * step)
  }

  func typedValue(_ text: String) -> Int? {
    Int(text.trimmingCharacters(in: .whitespaces)).map(clamped)
  }

  /// Each keystroke commits, so a Start tapped while typing plays the typed
  /// number rather than the one before it (#3007).
  @discardableResult
  func draftChanged(_ text: String, lastSent: Int) -> Int? {
    guard let typed = typedValue(text), typed != lastSent else { return nil }
    onChange(typed)
    return typed
  }

  /// An empty entry changes nothing, so typing that ends on one puts back the
  /// number from before typing over whatever a keystroke on the way sent.
  func typingEnded(draft text: String, saved: Int, lastSent: Int) {
    if typedValue(text) == nil, saved != lastSent { onChange(saved) }
  }

  /// A ring tap while typing steps from the typed number and ends the typing,
  /// so one write lands instead of the draft overwriting the step on Done.
  @discardableResult
  private func ringTapped(by steps: Int) -> Int {
    let next =
      typingFocused
      ? stepped(by: steps, fromDraft: draft, saved: scoreBeforeTyping ?? score)
      : stepped(by: steps)
    if typingFocused {
      scoreBeforeTyping = nil
      lastSent = nil
      draft = ""
      typingFocused = false
    }
    onChange(next)
    return next
  }

  /// The caller's `score` is the one from when the press began, so a hold
  /// steps from its own last value rather than waiting for the caller's.
  private func held(by steps: Int, first: Bool) -> Bool {
    if first, typingFocused {
      heldScore = ringTapped(by: steps)
      return true
    }
    guard let next = heldStep(by: steps, from: first ? score : heldScore ?? score) else {
      return false
    }
    heldScore = next
    onChange(next)
    return true
  }

  func heldStep(by steps: Int, from held: Int) -> Int? {
    let next = clamped(held + steps * step)
    return next == held ? nil : next
  }

  func stepped(by steps: Int, fromDraft text: String, saved: Int) -> Int {
    clamped((typedValue(text) ?? saved) + steps * step)
  }

  private func clamped(_ value: Int) -> Int {
    min(range.upperBound, max(range.lowerBound, value))
  }

  private var isSetToday: Bool {
    if case .origin(.today) = caption { true } else { false }
  }

  private var isUnsetScore: Bool {
    if case .origin = caption { !isSetToday } else { false }
  }

  private func numberTapped() {
    if typing {
      typingFocused = true
    } else if isUnsetScore {
      Haptic.selection.play()
      onChange(score)
    }
  }

  private var figureFont: Font { isUnsetScore ? IntradaFont.figureLarge : figure }

  private var figureTint: Color {
    isUnsetScore ? IntradaColor.inkSecondary : IntradaColor.ink
  }
}

#if DEBUG
  #Preview("Score stepper") {
    VStack(spacing: IntradaSpacing.section) {
      ScoreStepper(
        score: 5, origin: .lastTime, range: 1...10, accessibilityLabel: "Confidence for D major"
      ) { _ in }
      ScoreStepper(
        score: 6, origin: .today, range: 1...10, accessibilityLabel: "Confidence for D major"
      ) { _ in }
      ScoreStepper(
        score: 10, origin: .suggested, range: 1...10, accessibilityLabel: "Confidence for D major"
      ) { _ in }
      ScoreStepper(
        score: 20, caption: .unit("minutes"), range: 5...120, step: 5,
        figure: IntradaFont.timer(32), typing: true,
        accessibilityLabel: "Session length", accessibilityValue: "20 minutes"
      ) { _ in }
    }
    .padding(IntradaSpacing.section)
    .background(IntradaColor.paperTop)
  }
#endif
