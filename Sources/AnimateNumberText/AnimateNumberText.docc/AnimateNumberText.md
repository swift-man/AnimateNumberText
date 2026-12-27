# ``AnimateNumberText``

Animate letters and digits in SwiftUI.

## Overview

Use `AnimateNumberText` with a `String` to roll letters and digits, or with a `Double` to roll digits while keeping formatted units and separators static.

The package supports `NumberFormatter` for localized number formatting and an optional string format for appending units such as `"ms"` or `"원"`.

## Installation

Add AnimateNumberText to your Swift package dependencies.

```swift
dependencies: [
  .package(url: "https://github.com/swift-man/AnimateNumberText.git", from: "0.7.2")
]
```

## Basic Usage

Bind a numeric value and text color to `AnimateNumberText`.

```swift
import SwiftUI
import AnimateNumberText

struct ContentView: View {
  @State private var value = 58.09
  @State private var textColor = Color.green

  var body: some View {
    VStack {
      AnimateNumberText(
        font: .system(size: 55),
        weight: .black,
        value: $value,
        textColor: $textColor
      )

      Button("Change Value") {
        value += 1
      }
    }
  }
}
```

## Animated Strings

Pass a `String` or `Binding<String>` to animate letters, including Hangul,
on first appearance and whenever they change. Each letter rolls as a whole
Swift `Character`. With Reduce Motion enabled, letters and digits in string inputs
appear immediately. VoiceOver reads the string as a single label.

Use animated strings for short labels that fit on one line. The columns
do not wrap or truncate together when space is limited. Explicit line breaks
such as `"A\nB"` use one static SwiftUI `Text` to preserve the lines.

Right-to-left layouts and strings containing right-to-left characters,
bidirectional controls or contextual joining characters use a single static
SwiftUI `Text` to preserve reading order and letter forms.

- `.smooth()` slides the new letter up into place.
- `.reel()` cycles through letters in the input, alternating direction
  between adjacent letters and settling from left to right.

```swift
import SwiftUI
import AnimateNumberText

struct GreetingView: View {
  @State private var word = "한글"

  var body: some View {
    VStack {
      AnimateNumberText(value: word)
      AnimateNumberText(value: $word, animation: .reel())

      Button("Change") {
        word = word == "한글" ? "사랑" : "한글"
      }
    }
  }
}
```

### Sliding letters down

Use `.down` to slide letters in from above once. Set `stagger` to delay
each successive letter in seconds. The default is zero, so all letters
start together. These options leave digit animations unchanged.

```swift
AnimateNumberText(value: "안녕하세요", animation: .smooth(direction: .down, stagger: 0.15))
```

### Mixed text and numbers

In `.reel()`, letters and digits settle independently. Each group follows
its own left-to-right sequence, so a trailing letter can stop before the
last digit. Each letter reel cycles through at most ten letters per revolution,
starting at its own position and wrapping to the beginning of the input.
The ten-letter limit applies to each revolution. The delay between stops
still applies to every letter. For 40 letters, the last reel stops after
10.65 seconds by default. Use `.reel(settleDuration: 0.03)` to reduce this
to 2.07 seconds, or set `settleDuration` to zero to stop all reels together.

String inputs such as `"잔액 01,250원"` preserve leading zeros and spacing
without numeric formatting. ASCII digits roll when the value changes.
Spaces, punctuation and emoji update immediately. For numeric inputs,
formatted units and other text remain static.

Digit groups are matched from left to right, with digits aligned from the
right within each group. Commas keep digits together as in `1,000`.
A colon separates groups, so the two parts of `01:59` update independently.

## Number Formatting

Without a custom formatter, `AnimateNumberText` keeps fractional digits from
`Double` values and does not add grouping separators. Pass a `NumberFormatter`
to display currency, localized separators, or explicit fraction digit rules.

```swift
import SwiftUI
import AnimateNumberText

struct PriceView: View {
  @State private var value = 5000000.0
  @State private var textColor = Color.primary

  private var numberFormatter: NumberFormatter {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.maximumFractionDigits = 0
    return formatter
  }

  var body: some View {
    AnimateNumberText(
      value: $value,
      textColor: $textColor,
      numberFormatter: numberFormatter
    )
  }
}
```

## Read-only Values

Use a plain `Double` when the view only needs to display a value and the caller
does not need binding-based updates. The default animation is used when
`animation` is omitted.

```swift
import SwiftUI
import AnimateNumberText

struct SnapshotScoreView: View {
  let value = 10.23

  var body: some View {
    AnimateNumberText(value: value)
  }
}
```

## String Formatting

Use `stringFormatter` when the formatted number needs a suffix or wrapper.
Prefer a `%@` placeholder such as `"%@ ms"` when wrapping the already formatted
display string. Numeric placeholders such as `"%.2f"` and `"%d"` are applied to
the original `Double` value for compatibility, but ``AnimateNumberTextFormatter``
with a custom `NumberFormatter` remains the recommended path for currency,
locale, and fraction digit rules.

```swift
import SwiftUI
import AnimateNumberText

struct LatencyView: View {
  @State private var value = 10.23
  @State private var textColor = Color.primary

  var body: some View {
    AnimateNumberText(
      value: $value,
      textColor: $textColor,
      stringFormatter: "%@ ms"
    )
  }
}
```

## Animation Timing

The default animation uses `.smooth(duration:)`, a critically damped spring that
accelerates then decelerates while preserving in-flight velocity. Pass an
``AnimateNumberTextAnimation`` value when the smooth rolling duration needs to
be customized or when a rolling digit animation is preferred.

```swift
import SwiftUI
import AnimateNumberText

struct ScoreView: View {
  @State private var value = 120.0
  @State private var textColor = Color.primary

  var body: some View {
    AnimateNumberText(
      value: $value,
      textColor: $textColor,
      animation: .smooth(duration: 0.5)
    )
  }
}
```

Use `.reel(spinningDuration:settleDuration:revolutions:)` to make each digit spin through 0...9
before settling. Digit columns start together, alternate direction from left to
right, and stop sequentially by the settle duration. `spinningDuration` is the
time the first digit spins before settling.

```swift
AnimateNumberText(
  value: $value,
  textColor: $textColor,
  stringFormatter: "%@ ms",
  animation: .reel(spinningDuration: 1.5,
                   settleDuration: 0.25,
                   revolutions: 1)
)
```

For values updated at high frequency, such as drag gestures or timers, throttle
or debounce the bound value at the call site when every intermediate value does
not need to be rendered.

## Custom Font Clipping

Use `glyphBleed` when a script or brush font clips a stroke at the edge of
an animated letter or digit. Each inset expands the clipping area in points.
The column width and spacing stay the same. Negative insets are treated as zero.

For example, allow four extra points on either side of each rolling letter
to show the flourishes in “Swift”.

```swift
AnimateNumberText(
  font: .custom("SignPainter", size: 48),
  value: "Swift",
  animation: .reel(),
  glyphBleed: EdgeInsets(top: 2, leading: 4, bottom: 2, trailing: 4)
)
```

The same option works with a numeric binding.

```swift
AnimateNumberText(
  font: .custom("SignPainter", size: 48),
  value: $value,
  textColor: $textColor,
  glyphBleed: EdgeInsets(top: 2,
                         leading: 4,
                         bottom: 2,
                         trailing: 4)
)
```

## Topics

### Views

- ``AnimateNumberText``

### Formatting

- ``AnimateNumberTextFormatter``

### Animation

- ``AnimateNumberTextAnimation``
