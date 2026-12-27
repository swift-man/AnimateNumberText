import SwiftUI

struct CharacterRoll {
  let previous: String
  let target: String
  let symbols: [String]
  let ordinal: Int
  let animation: AnimateNumberTextAnimation

  var steps: Double {
    1 + Double(animation.reelRevolutions) * Double(symbols.count)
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
    if step <= 0 { return previous }
    if step > steps { return "" }
    if step == steps || symbols.isEmpty { return target }
    let offset = Int((step - 1).truncatingRemainder(dividingBy: Double(symbols.count)))
    return symbols[(ordinal + offset) % symbols.count]
  }
}

struct RollingCharacter: View {
  let target: String
  let symbols: [String]
  let ordinal: Int
  let animation: AnimateNumberTextAnimation
  let glyphBleed: EdgeInsets

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var lastTarget = ""

  var body: some View {
    Text(verbatim: target)
      .hidden()
      .overlay {
        if reduceMotion {
          Text(verbatim: target)
        } else {
          CharacterTransition(roll: CharacterRoll(previous: lastTarget,
                                                  target: target,
                                                  symbols: symbols,
                                                  ordinal: ordinal,
                                                  animation: animation))
            .id(target)
            .onAppear { lastTarget = target }
        }
      }
      .clipShape(GlyphBleedClipShape(glyphBleed: glyphBleed))
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: target))
  }
}

private struct CharacterTransition: View {
  // Freeze the start and reel contents for this target, including during parent redraws.
  @State var roll: CharacterRoll
  @State private var position = 0.0

  var body: some View {
    CharacterStrip(roll: roll, position: position)
      .onAppear {
        let motion = roll.animation.digitAnimation(at: roll.ordinal, digitCount: roll.symbols.count)
        withAnimation(roll.startDelay > 0 ? motion.delay(roll.startDelay) : motion) {
          position = roll.steps
        }
      }
  }
}

private struct CharacterStrip: View, @preconcurrency Animatable {
  let roll: CharacterRoll
  var position: Double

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
  }
}
