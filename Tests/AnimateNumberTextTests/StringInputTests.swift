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
