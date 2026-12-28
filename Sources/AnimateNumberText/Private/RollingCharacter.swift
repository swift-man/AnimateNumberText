import SwiftUI

private enum NumberTextMotionKey: EnvironmentKey {
  static let defaultValue: Bool? = nil
}

extension EnvironmentValues {
  // Use the system preference unless the hosting environment supplies a local value.
  var numberTextReduceMotion: Bool {
    get { self[NumberTextMotionKey.self] ?? accessibilityReduceMotion }
    set { self[NumberTextMotionKey.self] = newValue }
  }
}

/// The two glyphs on either side of a partially completed step.
struct LetterFrame: Equatable {
  let current: String
  var incoming = ""
  var fraction = 0.0
  var direction: CGFloat = 1

  func aligned(to newDirection: CGFloat) -> LetterFrame {
    guard fraction > 0, direction != newDirection else { return self }
    return LetterFrame(current: incoming, incoming: current, fraction: 1 - fraction, direction: newDirection)
  }
}

struct CharacterRoll {
  let previous: String
  let target: String
  let symbols: [String]
  let ordinal: Int
  let animation: AnimateNumberTextAnimation

  var interrupted: LetterFrame?

  var start: LetterFrame {
    interrupted?.aligned(to: direction) ?? LetterFrame(current: previous)
  }

  private var extraStep: Double { start.fraction > 0 ? 1 : 0 }

  // Match the ten stops of a digit reel. Start each window at its own target.
  private var cycleLength: Int { min(10, symbols.count) }

  private func candidate(at offset: Int) -> String {
    symbols[(ordinal + offset) % symbols.count]
  }

  var steps: Double {
    extraStep + 1 + Double(animation.reelRevolutions) * Double(cycleLength)
  }

  var direction: CGFloat {
    if animation.isReel { return ordinal.isMultiple(of: 2) ? 1 : -1 }
    return animation.letterDirection == .down ? -1 : 1
  }

  var startDelay: TimeInterval {
    let delay = animation.letterStagger * Double(ordinal)
    return delay.isFinite ? delay : 0
  }

  func symbol(at step: Double) -> String {
    if step <= 0 { return start.current }
    if step == extraStep { return start.incoming }
    if step > steps { return "" }
    if step == steps || symbols.isEmpty { return target }
    let offset = Int((step - extraStep - 1).truncatingRemainder(dividingBy: Double(cycleLength)))
    return candidate(at: offset)
  }

  func frame(at position: Double) -> LetterFrame {
    let base = floor(position)
    let fraction = position - base
    return LetterFrame(current: symbol(at: base),
                       incoming: fraction > 0 ? symbol(at: base + 1) : "",
                       fraction: fraction, direction: direction)
  }

  var measuredLetters: [String] {
    var letters = [start.current, start.incoming, target]
    if animation.reelRevolutions > 0 {
      letters += (0..<cycleLength).map { candidate(at: $0) }
    }
    var seen = Set<String>()
    return letters.filter { !$0.isEmpty && seen.insert($0).inserted }
  }
}

// Keep presentation progress across target changes without invalidating the parent every frame.
final class LetterPresentation {
  var frame = LetterFrame(current: "")
}

struct RollingCharacter: View {
  let target: String
  let symbols: [String]
  let ordinal: Int
  let animation: AnimateNumberTextAnimation
  let glyphBleed: EdgeInsets
  let reduceMotion: Bool
  @State private var presentation: LetterPresentation

  init(target: String, symbols: [String], ordinal: Int,
       animation: AnimateNumberTextAnimation, glyphBleed: EdgeInsets,
       reduceMotion: Bool, presentation: LetterPresentation = LetterPresentation()) {
    self.target = target
    self.symbols = symbols
    self.ordinal = ordinal
    self.animation = animation
    self.glyphBleed = glyphBleed
    self.reduceMotion = reduceMotion
    _presentation = State(initialValue: presentation)
  }

  var body: some View {
    if reduceMotion {
      Text(verbatim: target)
        .onAppear { presentation.frame = LetterFrame(current: target) }
        .onChange(of: target) { presentation.frame = LetterFrame(current: $0) }
    } else {
      let frame = presentation.frame
      CharacterTransition(roll: CharacterRoll(previous: frame.current, target: target,
                                               symbols: symbols, ordinal: ordinal,
                                               animation: animation, interrupted: frame),
                          presentation: presentation)
        .id(target)
        .clipShape(GlyphBleedClipShape(glyphBleed: glyphBleed))
    }
  }
}

struct CharacterTransition: View {
  @State private var roll: CharacterRoll
  @State private var position: Double
  @State private var settled = false
  let presentation: LetterPresentation

  init(roll: CharacterRoll, presentation: LetterPresentation) {
    _roll = State(initialValue: roll)
    _position = State(initialValue: roll.start.fraction)
    self.presentation = presentation
  }

  var body: some View {
    ZStack {
      ForEach(settled ? [roll.target] : roll.measuredLetters, id: \.self) { letter in
        Text(verbatim: letter).fixedSize().hidden()
      }
    }
    .overlay {
      CharacterStrip(roll: roll, position: position) { value in
        presentation.frame = roll.frame(at: value)
        if value == roll.steps { settled = true }
      }
    }
    .onAppear {
      guard roll.start.current != roll.target || roll.start.fraction > 0 else {
        settled = true
        return
      }
      let motion = roll.animation.digitAnimation(at: roll.ordinal, digitCount: roll.symbols.count)
      withAnimation(roll.startDelay > 0 ? motion.delay(roll.startDelay) : motion) {
        position = roll.steps
      }
    }
  }
}

struct CharacterStrip: View, @preconcurrency Animatable {
  let roll: CharacterRoll
  var position: Double
  let recordPosition: (Double) -> Void

  var animatableData: Double {
    get { position }
    set { position = newValue }
  }

  var body: some View {
    GeometryReader { proxy in
      let base = floor(position)
      let fraction = CGFloat(position - base)
      ForEach(0...1, id: \.self) { offset in
        Text(verbatim: roll.symbol(at: base + Double(offset)))
          .fixedSize()
          .frame(width: proxy.size.width, height: proxy.size.height)
          .offset(y: roll.direction * (CGFloat(offset) - fraction) * proxy.size.height)
      }
    }
    .onChange(of: position, perform: recordPosition)
  }
}
