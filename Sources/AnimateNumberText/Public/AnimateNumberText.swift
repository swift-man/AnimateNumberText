//
//  AnimateNumberText.swift
//
//
//  Created by SwiftMan on 2023/02/26.
//

import SwiftUI

/// A SwiftUI view that animates digit changes for a number or a preformatted string.
@available(iOS 15.0, macOS 12.0, tvOS 15.0, watchOS 8.0, *)
public struct AnimateNumberText: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.layoutDirection) private var layoutDirection

  private let formatter: AnimateNumberTextFormatter?

  @Binding
  private var stringInput: String
  
  // MARK: - Text Properties
  private let font: Font
  private let weight: Font.Weight
  
  @Binding
  private var value: Double
  
  @Binding
  private var textColor: Color

  // MARK: - Animation Properties
  private let animation: AnimateNumberTextAnimation
  private let glyphBleed: EdgeInsets

  @State
  private var animationRange: [TextColumn] = []

  @State
  private var displayedString: String?

  /// Continuous reel positions keyed by digit column id. Used by `.reel`
  /// animations so each digit can spin through multiple 0–9 turns.
  @State
  private var reelPositions: [UUID: Double] = [:]

  /// Creates an animated number text view.
  ///
  /// - Parameters:
  ///   - font: The font used to render each character.
  ///   - weight: The font weight used to render each character.
  ///   - value: The numeric value to display and animate.
  ///   - textColor: The text color used for the rendered value.
  ///   - numberFormatter: An optional formatter for numeric presentation.
  ///   - stringFormatter: An optional string format, such as `"%@ ms"`.
  ///   - animation: The animation configuration used for digit updates.
  ///   - glyphBleed: Extra clipping space for custom fonts whose glyphs draw outside their column.
  @available(iOS 15.0, macOS 12.0, tvOS 15.0, watchOS 8.0, *)
  public init(
    font: Font = .largeTitle,
    weight: Font.Weight = .regular,
    value: Binding<Double>,
    textColor: Binding<Color>,
    numberFormatter: NumberFormatter? = nil,
    stringFormatter: String? = nil,
    animation: AnimateNumberTextAnimation = .smooth(),
    glyphBleed: EdgeInsets = EdgeInsets()
  ) {
    self.font = font
    self.weight = weight
    self._value = value
    self._stringInput = .constant("")
    self._textColor = textColor
    self.animation = animation
    self.glyphBleed = glyphBleed.sanitizedGlyphBleed
    self.formatter = AnimateNumberTextFormatter(numberFormatter: numberFormatter,
                                                stringFormatter: stringFormatter)
  }

  /// Creates an animated number text view for a read-only numeric value.
  ///
  /// Use this initializer when the caller does not need to mutate `value` or
  /// `textColor` through bindings.
  ///
  /// - Parameters:
  ///   - font: The font used to render each character.
  ///   - weight: The font weight used to render each character.
  ///   - value: The numeric value to display and animate.
  ///   - textColor: The text color used for the rendered value.
  ///   - numberFormatter: An optional formatter for numeric presentation.
  ///   - stringFormatter: An optional string format, such as `"%@ ms"`.
  ///   - animation: The animation configuration used for digit updates.
  ///   - glyphBleed: Extra clipping space for custom fonts whose glyphs draw outside their column.
  @available(iOS 15.0, macOS 12.0, tvOS 15.0, watchOS 8.0, *)
  public init(
    font: Font = .largeTitle,
    weight: Font.Weight = .regular,
    value: Double,
    textColor: Color = .primary,
    numberFormatter: NumberFormatter? = nil,
    stringFormatter: String? = nil,
    animation: AnimateNumberTextAnimation = .smooth(),
    glyphBleed: EdgeInsets = EdgeInsets()
  ) {
    self.init(font: font,
              weight: weight,
              value: .constant(value),
              textColor: .constant(textColor),
              numberFormatter: numberFormatter,
              stringFormatter: stringFormatter,
              animation: animation,
              glyphBleed: glyphBleed)
  }

  /// Rolls letters and ASCII digits in a bound string, preserving leading zeros and separators.
  public init(
    font: Font = .largeTitle,
    weight: Font.Weight = .regular,
    value: Binding<String>,
    textColor: Binding<Color> = .constant(.primary),
    animation: AnimateNumberTextAnimation = .smooth(),
    glyphBleed: EdgeInsets = EdgeInsets()
  ) {
    self.font = font
    self.weight = weight
    self._value = .constant(0)
    self._stringInput = value
    self._textColor = textColor
    self.animation = animation
    self.glyphBleed = glyphBleed.sanitizedGlyphBleed
    self.formatter = nil
  }

  /// Rolls letters on appearance and animates changes to letters and ASCII digits.
  public init(
    font: Font = .largeTitle,
    weight: Font.Weight = .regular,
    value: String,
    textColor: Color = .primary,
    animation: AnimateNumberTextAnimation = .smooth(),
    glyphBleed: EdgeInsets = EdgeInsets()
  ) {
    self.init(font: font,
              weight: weight,
              value: .constant(value),
              textColor: .constant(textColor),
              animation: animation,
              glyphBleed: glyphBleed)
  }

  var displayText: String {
    formatter?.string(from: value) ?? stringInput
  }

  public var body: some View {
    let stringValue = displayText
    if formatter != nil {
      animatedColumns(for: stringValue)
    } else if layoutDirection == .rightToLeft || stringValue.requiresUnifiedText {
      Text(verbatim: stringValue)
        .font(font.weight(weight))
        .foregroundColor(textColor)
    } else {
      animatedColumns(for: stringValue)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: stringValue))
    }
  }

  private func animatedColumns(for stringValue: String) -> some View {
    let columns = renderedColumns
    let symbols = formatter == nil ? animationRange.rollingSymbols : []

    return HStack(spacing: 0) {
      ForEach(columns) { renderedColumn in
        switch renderedColumn.column.value {
        case .string(let string):
          if let ordinal = renderedColumn.letterOrdinal {
            RollingCharacter(target: string, symbols: symbols, ordinal: ordinal,
                             animation: animation, glyphBleed: glyphBleed)
              .font(font.weight(weight))
              .foregroundColor(textColor)
          } else {
            Text(string)
              .font(font)
              .fontWeight(weight)
              .foregroundColor(textColor)
          }
        case .number:
          if formatter == nil && reduceMotion {
            digitText(renderedColumn.column.value.digitValue ?? 0)
          } else {
            digitColumn(for: renderedColumn.column,
                        digitOrdinal: renderedColumn.digitOrdinal,
                        digitCount: renderedColumn.digitCount)
          }
        }
      }
    }
    .onAppear {
      initializeAnimationRangeIfNeeded(for: stringValue)
    }
    .task(id: stringValue) {
      scheduleAnimationUpdateIfNeeded(for: stringValue)
    }
  }

  @MainActor
  private func scheduleAnimationUpdateIfNeeded(for stringValue: String) {
    if initializeAnimationRangeIfNeeded(for: stringValue) {
      return
    }
    guard displayedString != stringValue || animationRange.count != stringValue.count else { return }

    resizeAnimationRange(to: stringValue)

    guard animationRange.count == stringValue.count else { return }

    if formatter == nil && reduceMotion {
      settingAnimationRange(stringValue, isAnimate: false)
      synchronizeReelPositionsToCurrentDigits()
    } else {
      settingAnimationRange(stringValue, isAnimate: true)
    }
    displayedString = stringValue
  }

  @MainActor
  @discardableResult
  private func initializeAnimationRangeIfNeeded(for stringValue: String) -> Bool {
    guard displayedString == nil else { return false }

    animationRange = stringValue.map { TextColumn(value: TextType($0)) }
    synchronizeReelPositions()
    displayedString = stringValue
    return true
  }

  @MainActor
  private func resizeAnimationRange(to stringValue: String) {
    withoutAnimation {
      if formatter == nil {
        animationRange.alignStringColumns(to: stringValue)
      } else {
        animationRange.resizeForAnimation(to: stringValue)
      }
      synchronizeReelPositions()
    }
  }

  private var renderedColumns: [RenderedTextColumn] {
    var digitOrdinal = 0
    var letterOrdinal = 0
    let digitCount = animationRange.digitCount

    return animationRange.map { column in
      let ordinal = column.value.isNumber ? digitOrdinal : nil
      let letter = formatter == nil && column.value.rollingSymbol != nil ? letterOrdinal : nil
      if letter != nil { letterOrdinal += 1 }

      if column.value.isNumber {
        digitOrdinal += 1
      }

      return RenderedTextColumn(column: column,
                                letterOrdinal: letter,
                                digitOrdinal: ordinal,
                                digitCount: digitCount)
    }
  }

  @ViewBuilder
  private func digitColumn(for column: TextColumn, digitOrdinal: Int?, digitCount: Int) -> some View {
    if animation.isReel {
      let number = column.value.digitValue ?? 0
      let position = reelPositions[column.id] ?? Double(number)
      let ordinal = digitOrdinal ?? 0

      ReelDigitColumn(position: position,
                      font: font,
                      weight: weight,
                      textColor: textColor,
                      glyphBleed: glyphBleed)
        .animation(animation.digitAnimation(at: ordinal,
                                            digitCount: digitCount), value: position)
    } else {
      smoothDigitColumn(for: column.value)
    }
  }

  private func smoothDigitColumn(for textType: TextType) -> some View {
    // Measure every digit so proportional fonts use the widest glyph without horizontal bleed.
    ZStack {
      ForEach(0...9, id: \.self) { number in
        digitText(number)
          .hidden()
      }
    }
    .overlay {
      GeometryReader { proxy in
        let size = proxy.size

        VStack(spacing: 0) {
          ForEach(0...9, id: \.self) { number in
            digitText(number)
              .frame(width: size.width,
                     height: size.height,
                     alignment: .center)
          }
        }
        .offset(y: settingOffset(for: textType, height: size.height))
      }
      .clipShape(GlyphBleedClipShape(glyphBleed: glyphBleed))
    }
  }

  private func digitText(_ number: Int) -> some View {
    Text("\(number)")
      .font(font)
      .fontWeight(weight)
      .foregroundColor(textColor)
  }

  @MainActor
  private func settingAnimationRange(_ string: String, isAnimate: Bool) {
    let characters = Swift.Array<Character>(string)
    let immediateUpdates = characters.enumerated().filter { index, value in
      animationRange.needsUpdate(to: value, index: index)
        && (!isAnimate || !animationRange.canAnimateDigitChange(to: value, index: index))
    }

    if !immediateUpdates.isEmpty {
      withoutAnimation {
        for (index, value) in immediateUpdates {
          animationRange.set(value, index: index)
        }
      }
    }

    guard isAnimate else { return }

    if animation.isReel {
      settingReelAnimationRange(characters)
    } else {
      settingSmoothAnimationRange(characters)
    }
  }

  @MainActor
  private func settingSmoothAnimationRange(_ characters: [Character]) {
    let digitCount = animationRange.digitCount
    let digitOrdinals = animationRange.digitOrdinalsByIndex()

    for (index, value) in characters.enumerated()
      where animationRange.needsUpdate(to: value, index: index)
        && animationRange.canAnimateDigitChange(to: value, index: index) {
      let digitOrdinal = digitOrdinals[index] ?? index

      withAnimation(animation.digitAnimation(at: digitOrdinal,
                                             digitCount: digitCount)) {
        animationRange.set(value, index: index)
      }
    }

    synchronizeReelPositionsToCurrentDigits()
  }

  @MainActor
  private func settingReelAnimationRange(_ characters: [Character]) {
    synchronizeReelPositions()
    let nextPositions = animationRange.reelPositions(updatingTo: characters,
                                                     animation: animation,
                                                     currentPositions: reelPositions)

    for (index, value) in characters.enumerated()
      where animationRange.canAnimateDigitChange(to: value, index: index) {
      animationRange.set(value, index: index)
    }

    reelPositions = nextPositions
  }

  @MainActor
  private func synchronizeReelPositions() {
    guard animation.isReel else { return }

    let nextPositions = animationRange.preservingReelPositions(reelPositions)
    guard reelPositions != nextPositions else { return }

    reelPositions = nextPositions
  }

  @MainActor
  private func synchronizeReelPositionsToCurrentDigits() {
    let nextPositions = animationRange.currentDigitPositions()
    guard reelPositions != nextPositions else { return }

    reelPositions = nextPositions
  }

  private func withoutAnimation(_ updates: () -> Void) {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true

    withTransaction(transaction) {
      updates()
    }
  }
  
  private func settingOffset(for textType: TextType, height: CGFloat) -> CGFloat {
    switch textType {
    case .string:
      return 0
      
    case .number(let number):
      return -CGFloat(number) * height
    }
  }
}

@available(iOS 15.0, macOS 12.0, tvOS 15.0, watchOS 8.0, *)
private struct RenderedTextColumn: Identifiable {
  let column: TextColumn
  let letterOrdinal: Int?
  let digitOrdinal: Int?
  let digitCount: Int

  var id: UUID {
    column.id
  }
}

@MainActor
@available(iOS 15.0, macOS 12.0, tvOS 15.0, watchOS 8.0, *)
private struct ReelDigitColumn: View, @preconcurrency Animatable {
  var position: Double

  let font: Font
  let weight: Font.Weight
  let textColor: Color
  let glyphBleed: EdgeInsets

  var animatableData: Double {
    get { position }
    set { position = newValue }
  }

  var body: some View {
    ZStack {
      ForEach(0...9, id: \.self) { number in
        digitText(number)
          .hidden()
      }
    }
    .overlay {
      GeometryReader { proxy in
        let size = proxy.size
        let basePosition = floor(position)
        let baseDigit = Int(basePosition)
        let fraction = position - basePosition

        VStack(spacing: 0) {
          ForEach(-1...1, id: \.self) { offset in
            digitText(wrappedDigit(baseDigit + offset))
              .frame(width: size.width,
                     height: size.height,
                     alignment: .center)
          }
        }
        .offset(y: -(CGFloat(fraction) + 1) * size.height)
      }
      .clipShape(GlyphBleedClipShape(glyphBleed: glyphBleed))
    }
  }

  private func digitText(_ number: Int) -> some View {
    Text("\(number)")
      .font(font)
      .fontWeight(weight)
      .foregroundColor(textColor)
  }

  private func wrappedDigit(_ value: Int) -> Int {
    let remainder = value % 10
    return remainder >= 0 ? remainder : remainder + 10
  }
}

extension EdgeInsets {
  var sanitizedGlyphBleed: EdgeInsets {
    EdgeInsets(top: Swift.max(0, top),
               leading: Swift.max(0, leading),
               bottom: Swift.max(0, bottom),
               trailing: Swift.max(0, trailing))
  }
}

struct GlyphBleedClipShape: Shape {
  let glyphBleed: EdgeInsets

  func path(in rect: CGRect) -> Path {
    let expandedRect = CGRect(x: rect.minX - glyphBleed.leading,
                              y: rect.minY - glyphBleed.top,
                              width: rect.width + glyphBleed.leading + glyphBleed.trailing,
                              height: rect.height + glyphBleed.top + glyphBleed.bottom)

    return Path(expandedRect)
  }
}
