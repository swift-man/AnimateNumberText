# AnimateNumberText

Animate letters and digits in SwiftUI. [See the string animations](#animated-strings).

![Badge](https://img.shields.io/badge/swift-white.svg?style=flat-square&logo=Swift)
![Badge](https://img.shields.io/badge/SwiftUI-001b87.svg?style=flat-square&logo=Swift&logoColor=black)
![Badge - Version](https://img.shields.io/badge/Version-0.7.2-1177AA?style=flat-square)
![Badge - Swift Package Manager](https://img.shields.io/badge/SPM-compatible-orange?style=flat-square)
![Badge - Platform](https://img.shields.io/badge/platform-mac_12|ios_15|watchos_8|tvos_15-yellow?style=flat-square)
![Badge - License](https://img.shields.io/badge/license-MIT-black?style=flat-square)  

--- 
## Support Double
![Image](/Assets/double.mov.gif)  

## Support Int
![Image](/Assets/int.mov.gif)

## Support Minus
![Image](/Assets/minus.mov.gif)

## Support NumberFormatter
![Image](/Assets/numberformatter.mov.gif)

## Support StringFormat
![Image](/Assets/stringformatter.mov.gif)

## Animated Strings

Pass a `String` or `Binding<String>` to animate letters on first appearance
and when they change. Each Hangul syllable moves as a single Swift
`Character`. With Reduce Motion enabled, letters and digits in string inputs
appear immediately. VoiceOver reads the string as a single label.

Use animated strings for short labels that fit on one line. The columns
do not wrap or truncate together when space is limited. Explicit line breaks
such as `"A\nB"` use one static SwiftUI `Text` to preserve the lines.

Right-to-left layouts and strings containing right-to-left characters,
bidirectional controls or contextual joining characters use a single static
SwiftUI `Text` to preserve reading order and letter forms.

| Animation | Letter movement |
| --- | --- |
| `.smooth()` or `.smooth(direction: .up)` | Slide up once (default). |
| `.smooth(direction: .down)` | Slide down once, all together. |
| `.smooth(direction: .down, stagger: 0.15)` | Slide down once, starting 0.15 seconds apart. |
| `.reel()` | Cycle through the input letters in alternating directions and stop from left to right. |

### Smooth and reel

![한글 changes to 사랑 and back with smooth above and reel below](Assets/hangul-comparison.gif)

```swift
import SwiftUI
import AnimateNumberText

struct GreetingView: View {
  @State private var word = "한글"

  var body: some View {
    VStack {
      AnimateNumberText(value: word, animation: .smooth())
      AnimateNumberText(value: $word, animation: .reel())

      Button("Change") {
        word = word == "한글" ? "사랑" : "한글"
      }
    }
  }
}
```

### Sliding letters down

![안녕하세요 changes to 반갑습니다 with simultaneous slides above and staggered slides below](Assets/hangul-down.gif)

The `direction` and `stagger` options apply only to letters. With either
`.up` or `.down`, `stagger` adds a delay in seconds for each successive
letter. It defaults to zero.

```swift
VStack {
  AnimateNumberText(value: "안녕하세요", animation: .smooth(direction: .down))
  AnimateNumberText(value: "안녕하세요", animation: .smooth(direction: .down, stagger: 0.15))
}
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

![잔액 01,250원 changes to 잔액 08,976원 with smooth above and reel below](Assets/string-comparison.gif)

```swift
struct BalanceView: View {
  @State private var balance = "잔액 01,250원"

  var body: some View {
    VStack {
      AnimateNumberText(value: balance, animation: .smooth())
      AnimateNumberText(value: $balance, animation: .reel())

      Button("Update") {
        balance = balance == "잔액 01,250원" ? "잔액 08,976원" : "잔액 01,250원"
      }
    }
  }
}
```

Digit groups are matched from left to right, with digits aligned from the
right within each group. Commas keep digits together as in `1,000`.
A colon separates groups, so the two parts of `01:59` update independently.

## Example
```swift
import SwiftUI
import AnimateNumberText

struct ContentView: View {
  @State private var value: Double = 58.090
  @State private var textColor: Color = .green
    
  var body: some View {
    VStack {
      AnimateNumberText(font: .system(size: 55),
                        weight: .black,
                        value: $value,
                        textColor: $textColor)

      Button("Change Value") {
        value += 1
        textColor = Color.random
      }
    }
  }
}

extension Color {
  static var random: Color {
    return Color(
      red: .random(in: 0...1),
      green: .random(in: 0...1),
      blue: .random(in: 0...1)
    )
  }
}
```

## NumberFormatter Example

Without a custom formatter, `AnimateNumberText` keeps fractional digits from
`Double` values and does not add grouping separators. Pass a `NumberFormatter`
when you need currency, localized separators, or explicit fraction digit rules.

```swift
import SwiftUI
import AnimateNumberText

struct ContentView: View {
  @State private var value: Double = 0
  @State private var textColor: Color = .primary
  
  var numberFormatter: NumberFormatter {
    let numberFormatter = NumberFormatter()
    numberFormatter.numberStyle = .currency
    numberFormatter.locale = .current
    numberFormatter.maximumFractionDigits = 1
    return numberFormatter
  }
  
  var body: some View {
    VStack {
      AnimateNumberText(value: $value,
                        textColor: $textColor,
                        numberFormatter: numberFormatter)
    }
  }
}
```

## Read-only Value Example

Use a plain `Double` when the view only needs to display a value and the caller
does not need binding-based updates. The default animation is used when
`animation` is omitted.

```swift
AnimateNumberText(value: 10.23)
```

## StringFormat Example

Prefer a `%@` placeholder such as `"%@ ms"` when wrapping the already formatted
display string. Numeric placeholders such as `"%.2f"` and `"%d"` are applied to
the original `Double` value for compatibility, but `NumberFormatter` remains
the recommended path for currency, locale, and fraction digit rules.

```swift
import SwiftUI
import AnimateNumberText

struct ContentView: View {
  @State private var value: Double = 0
  @State private var textColor: Color = .primary
  
  var body: some View {
    VStack {
      AnimateNumberText(value: $value,
                        textColor: $textColor,
                        stringFormatter: "%@ ms")
    }
  }
}
```

## Animation Example

The default animation uses `.smooth(duration:)`, a critically damped spring that
accelerates then decelerates while preserving in-flight velocity. Pass
`animation` only when you want to control the smooth rolling duration or use
the reel style.

```swift
AnimateNumberText(value: $value,
                  textColor: $textColor,
                  animation: .smooth(duration: 0.5))
```

Use `.reel(spinningDuration:settleDuration:revolutions:)` when each digit should spin through
0...9 before settling. Digit columns start together, alternate direction from
left to right, and stop sequentially by the settle duration. `spinningDuration` is the
time the first digit spins before settling.

```swift
AnimateNumberText(value: $value,
                  textColor: $textColor,
                  stringFormatter: "%@ ms",
                  animation: .reel(spinningDuration: 1.5,
                                   settleDuration: 0.25,
                                   revolutions: 1))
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
AnimateNumberText(font: .custom("SignPainter", size: 48),
                  value: $value,
                  textColor: $textColor,
                  glyphBleed: EdgeInsets(top: 2,
                                         leading: 4,
                                         bottom: 2,
                                         trailing: 4))
```

## Documentation

- [DocC Documentation](https://docs.gorani.me/AnimateNumberText/documentation/animatenumbertext/)

## Installation
### Swift Package Manager

The [Swift Package Manager](https://swift.org/package-manager/) is a tool for automating the distribution of Swift code and is integrated into the `swift` compiler. 

Once you have your Swift package set up, adding AnimateNumberText as a dependency is as easy as adding it to the `dependencies` value of your `Package.swift`.

```swift
dependencies: [
    .package(url: "https://github.com/swift-man/AnimateNumberText.git", from: "0.7.2")
]
```
