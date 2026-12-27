import SwiftUI
import Testing
@testable import AnimateNumberText

struct StringInputTests {
  @MainActor
  @Test(arguments: ["", "001.00", "잔액 01,250원", "🕒 01:59", "１２٣", "Lv.99", "ABC"])
  func preservesInput(_ text: String) {
    #expect(AnimateNumberText(value: text).displayText == text)
    let bound = AnimateNumberText(value: .constant(text), textColor: .constant(.red), animation: .reel())
    #expect(bound.displayText == text)
  }

  @Test
  func growingFieldKeepsEarlierDigits() {
    var columns = "1:9".map { TextColumn(value: TextType($0)) }
    let old = columns
    columns.alignStringColumns(to: "1:10")
    #expect(columns[0] == old[0])
    #expect(columns[2].value == .number(0))
    #expect(columns[3] == old[2])
    columns.alignStringColumns(to: "1:0")
    #expect(columns[0] == old[0])
    #expect(columns[2] == old[2])
  }

  @Test
  func matchesThousandsAcrossGroupingChanges() {
    var columns = "999원".map { TextColumn(value: TextType($0)) }
    let digits = columns.prefix(3).map(\.id)
    columns.alignStringColumns(to: "1,000원")
    #expect(columns[2...4].map(\.id) == digits)
    #expect(columns[1].value == .string(","))
  }

  @Test
  func handlesMovedDigitsAndEmptyText() {
    var columns = "A1".map { TextColumn(value: TextType($0)) }
    let digit = columns[1]
    columns.alignStringColumns(to: "2B")
    #expect(columns[0] == digit)
    #expect(columns[1].value == .string("B"))
    columns.alignStringColumns(to: "")
    #expect(columns.isEmpty)
    columns.alignStringColumns(to: "🙂7")
    #expect(columns.map(\.value) == [.string("🙂"), .number(0)])
  }
}

struct CharacterRollTests {
  @Test
  func downwardSlideMovesOnceAndDelaysOnlyLetters() {
    let animation = AnimateNumberTextAnimation.smooth(direction: .down, stagger: 0.15)
    for index in 0...1 {
      let roll = CharacterRoll(previous: "", target: "한", symbols: ["한", "글"],
                               ordinal: index, animation: animation)
      #expect(roll.direction == -1)
      #expect(roll.steps == 1)
      #expect(roll.startDelay == Double(index) * 0.15)
      #expect(animation.digitDuration(at: index, digitCount: 2) == 0.5)
    }
    #expect(AnimateNumberTextAnimation.smooth(direction: .up) == .smooth())
    #expect(AnimateNumberTextAnimation.smooth(direction: .down).letterStagger == 0)
    #expect(AnimateNumberTextAnimation.smooth(direction: .down, stagger: -.infinity).letterStagger == 0)
  }

  @Test
  func hangulUsesWholeCharactersAndSkipsSeparators() {
    let columns = "한글 42, A! 👋".map { TextColumn(value: TextType($0)) }
    #expect(columns.rollingSymbols == ["한", "글", "A"])
  }

  @Test
  func smoothSlidesFromPreviousLetterToTarget() {
    let roll = CharacterRoll(previous: "한", target: "사", symbols: ["사", "랑"],
                             ordinal: 0, animation: .smooth())
    #expect(roll.steps == 1)
    #expect(roll.symbol(at: 0) == "한")
    #expect(roll.symbol(at: 1) == "사")
  }

  @Test
  func reelStartsBlankAndSettlesOnEachLetter() {
    let symbols = ["한", "글"]
    let rolls = symbols.enumerated().map { index, letter in
      CharacterRoll(previous: "", target: letter, symbols: symbols,
                    ordinal: index, animation: .reel(revolutions: 2))
    }
    #expect(rolls[0].direction == -rolls[1].direction)
    #expect(rolls[0].steps == 5)
    #expect(rolls[0].symbol(at: 0) == "")
    #expect(rolls[0].symbol(at: 1) == "한")
    #expect(rolls[0].symbol(at: 4) == "글")
    #expect(rolls[0].symbol(at: 5) == "한")
    #expect(rolls[1].symbol(at: 5) == "글")
  }

  @Test
  func preservesLetterIdentityAcrossLengthChanges() {
    var columns = "한글".map { TextColumn(value: TextType($0)) }
    let ids = columns.map(\.id)
    columns.alignStringColumns(to: "안녕하세요")
    #expect(columns.prefix(2).map(\.id) == ids)
    #expect(columns.rollingSymbols == ["안", "녕", "하", "세", "요"])
  }
}

struct StringReviewRegressionTests {
  @Test(arguments: [false, true])
  func returningFromUnifiedTextStartsWithCurrentDigits(isReel: Bool) {
    var state = ColumnState()
    for text in ["ABC 12", "مرحبا 98", "XYZ 34"] {
      if text.requiresUnifiedText {
        state.resetForStaticText()
        #expect(state.columns.isEmpty)
        #expect(state.displayedString == nil)
        #expect(state.reelPositions.isEmpty)
      } else {
        let initialized = state.initializeIfNeeded(for: text, isReel: isReel)
        #expect(initialized)
      }
    }
    #expect(state.displayedString == "XYZ 34")
    #expect(state.columns.compactMap { $0.value.digitValue } == [3, 4])
    #expect(state.reelPositions == (isReel ? state.columns.currentDigitPositions() : [:]))
  }

  @Test
  func longReelsBoundMeasurementAndWrapAtTheEnd() {
    let letters = (0..<500).compactMap { Unicode.Scalar(0xAC00 + $0).map { String($0) } }
    for index in letters.indices {
      let roll = CharacterRoll(previous: "", target: letters[index], symbols: letters,
                               ordinal: index, animation: .reel())
      #expect(roll.steps == 11)
      #expect(roll.measuredLetters.count == 10)
      #expect(roll.symbol(at: 1) == letters[index])
      #expect(roll.symbol(at: 10) == letters[(index + 9) % letters.count])
      #expect(roll.symbol(at: roll.steps) == letters[index])
    }
  }

  @Test
  func movesLettersPastSeparatorsWithoutReplacingThem() {
    var columns = "한 글".map { TextColumn(value: TextType($0)) }
    let ids = [columns[0].id, columns[2].id]
    columns.alignStringColumns(to: "한글!")
    #expect(columns.prefix(2).map(\.id) == ids)
    #expect(columns.map(\.value) == [.string("한"), .string("글"), .string("!")])
  }

  @Test(arguments: ["\n", "\r", "\r\n", "\u{000B}", "\u{000C}", "\u{0085}", "\u{2028}", "\u{2029}"])
  func keepsExplicitLineBreaksInOneText(_ separator: String) {
    #expect("A\(separator)B".requiresUnifiedText)
    #expect("\(separator)한글 12\(separator)".requiresUnifiedText)
    #expect(!"A B".requiresUnifiedText)
  }

  @Test
  func preservesContextualText() {
    for text in ["مرحبا", "ABC שלום", "A\u{2067}B\u{2069}", "١٢٣", "ᠮᠣᠩᠭᠣᠯ"] {
      #expect(text.requiresUnifiedText)
    }
    #expect(!"한글 Wi 1:20 👋".requiresUnifiedText)
  }

  @Test
  func interruptionDuringDelaySkipsUnseenTarget() {
    let animation = AnimateNumberTextAnimation.smooth(direction: .down, stagger: 0.15)
    let pending = CharacterRoll(previous: "A", target: "B", symbols: Array(repeating: "B", count: 4),
                                ordinal: 3, animation: animation)
    #expect(pending.startDelay > 0.1)
    let frame = pending.frame(at: 0)
    let next = CharacterRoll(previous: frame.current, target: "C", symbols: Array(repeating: "C", count: 4),
                             ordinal: 3, animation: animation, interrupted: frame)
    #expect(next.symbol(at: 0) == "A")
    #expect(next.symbol(at: 1) == "C")
  }

  @Test
  func interruptionRetainsBothVisibleLettersAndTheirOffset() {
    let first = CharacterRoll(previous: "A", target: "B", symbols: ["B"], ordinal: 0, animation: .smooth())
    let frame = first.frame(at: 0.375)
    let next = CharacterRoll(previous: frame.current, target: "C", symbols: ["C"], ordinal: 0,
                             animation: .smooth(), interrupted: frame)
    #expect(next.frame(at: next.start.fraction) == frame)
    #expect(next.frame(at: next.steps).current == "C")
    #expect(frame.aligned(to: -1).fraction == 0.625)
    #expect(frame.aligned(to: -1).current == "B")
  }

  @Test
  func measuresWiderPreviousLettersAndReelCandidates() {
    let slide = CharacterRoll(previous: "W", target: "i", symbols: ["i"], ordinal: 0, animation: .smooth())
    let reel = CharacterRoll(previous: "", target: "i", symbols: ["W", "i"], ordinal: 1, animation: .reel())
    #expect(slide.measuredLetters == ["W", "i"])
    #expect(reel.measuredLetters == ["i", "W"])
  }
}
