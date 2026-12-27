import Foundation

/// Keep column identities and reel offsets scoped to one continuous animated display.
struct ColumnState {
  var columns: [TextColumn] = []
  var displayedString: String?
  var reelPositions: [UUID: Double] = [:]

  mutating func resetForStaticText() {
    self = ColumnState()
  }

  @discardableResult
  mutating func initializeIfNeeded(for text: String, isReel: Bool) -> Bool {
    guard displayedString == nil else { return false }
    columns = text.map { TextColumn(value: TextType($0)) }
    if isReel { reelPositions = columns.currentDigitPositions() }
    displayedString = text
    return true
  }
}

extension String {
  // A row of separate Text views cannot perform bidi ordering or contextual shaping.
  private static let contextualText = try? NSRegularExpression(
    pattern: #"[\p{bc=R}\p{bc=AL}\p{bc=AN}\p{Bidi_Control}\p{Joining_Type=Dual_Joining}\p{sc=Mongolian}]"#
  )

  var requiresUnifiedText: Bool {
    // A newline in its own HStack column cannot move subsequent letters to a new line.
    if contains(where: \.isNewline) { return true }
    guard let pattern = Self.contextualText else { return true }
    return pattern.firstMatch(in: self, range: NSRange(startIndex..., in: self)) != nil
  }
}

extension TextType {
  var rollingSymbol: String? {
    guard case .string(let text) = self, let character = text.first,
          character.isLetter else { return nil }
    return text
  }
}

extension Array where Element == TextColumn {
  var rollingSymbols: [String] {
    compactMap { $0.value.rollingSymbol }
  }

  /// Match fields from the left, and digits within each field from the right.
  /// For example, in "1:9" → "1:10" the minutes stay in their own field.
  mutating func alignStringColumns(to text: String) {
    var target = text.map { TextColumn(placeholderFor: $0) }
    let oldFields = digitFields
    let newFields = target.digitFields
    let sources = indices.filter { self[$0].value.rollingSymbol != nil }
    let destinations = target.indices.filter { target[$0].value.rollingSymbol != nil }
    guard count != target.count || oldFields != newFields || sources != destinations else { return }

    for (old, new) in zip(oldFields, newFields) {
      for (source, destination) in zip(old.reversed(), new.reversed()) {
        target[destination] = self[source]
      }
    }
    // Retain letter identities so existing characters can roll into their replacements.
    for (source, index) in zip(sources, destinations) {
      let value = target[index].value
      target[index] = self[source]
      target[index].value = value
    }
    self = target
  }

  private var digitFields: [[Int]] {
    var fields: [[Int]] = []
    var startsField = true
    for index in indices {
      if self[index].value.isNumber {
        if startsField { fields.append([]) }
        fields[fields.count - 1].append(index)
        startsField = false
      } else {
        // Keep comma-grouped amounts such as 1,000 in a single field.
        startsField = self[index].value != .string(",") || startsField
      }
    }
    return fields
  }
}
