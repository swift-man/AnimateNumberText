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
    guard count != target.count || oldFields != newFields else { return }

    for (old, new) in zip(oldFields, newFields) {
      for (source, destination) in zip(old.reversed(), new.reversed()) {
        target[destination] = self[source]
      }
    }
    // Retain letter identities so existing characters can roll into their replacements.
    let letters = filter { $0.value.rollingSymbol != nil }
    let destinations = target.indices.filter { target[$0].value.rollingSymbol != nil }
    for (old, index) in zip(letters, destinations) {
      let value = target[index].value
      target[index] = old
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
