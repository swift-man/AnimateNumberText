#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import AnimateNumberText

@MainActor
struct CharacterTransitionHostingTests {
  // Attach views to the same backing scale without showing a window or taking focus.
  private func host(_ views: NSView...) -> NSWindow {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 160, height: 100),
                          styleMask: .borderless, backing: .buffered, defer: false)
    let container = NSView(frame: window.contentLayoutRect)
    window.contentView = container
    for view in views {
      view.frame = container.bounds
      container.addSubview(view)
    }
    return window
  }

  private func waitForLayout(
    _ view: NSView,
    waitingFor condition: String,
    observed: @autoclosure () -> String,
    sourceLocation: SourceLocation = #_sourceLocation,
    until ready: () -> Bool
  ) async throws {
    let deadline = ProcessInfo.processInfo.systemUptime + 3
    while true {
      view.layoutSubtreeIfNeeded()
      view.displayIfNeeded()
      // Check again after the final sleep before reporting a timeout.
      let satisfied = ready()
      if satisfied || ProcessInfo.processInfo.systemUptime >= deadline {
        try #require(satisfied,
                     "Timed out after 3 seconds waiting for \(condition). Last observation: \(observed())",
                     sourceLocation: sourceLocation)
        return
      }
      try await Task.sleep(nanoseconds: 16_000_000)
    }
  }

  @Test
  func recordsIntermediatePositionBeforeRetargeting() async throws {
    let roll = CharacterRoll(previous: "한", target: "사", symbols: ["사"], ordinal: 0, animation: .smooth())
    let presentation = LetterPresentation()
    func strip(at position: Double) -> CharacterStrip {
      CharacterStrip(roll: roll, position: position) { presentation.frame = roll.frame(at: $0) }
    }

    let view = NSHostingView(rootView: strip(at: 0))
    let window = host(view)
    defer { window.contentView = nil }
    view.layoutSubtreeIfNeeded()
    // Drive the real SwiftUI change callback without relying on a particular refresh rate.
    view.rootView = strip(at: 0.375)
    try await waitForLayout(view, waitingFor: "37.5% progress", observed: "\(presentation.frame)") {
      presentation.frame.fraction == 0.375
    }
    let frame = presentation.frame
    #expect(frame == LetterFrame(current: "한", incoming: "사", fraction: 0.375))
    let next = CharacterRoll(previous: frame.current, target: "별", symbols: ["별"],
                             ordinal: 0, animation: .smooth(), interrupted: frame)
    #expect(next.frame(at: next.start.fraction) == frame)
  }

  @Test
  func rollingCharacterKeepsIncomingLetterWhenRetargeted() async throws {
    let presentation = LetterPresentation()
    let font = Font.system(size: 48)
    func letter(_ target: String, duration: TimeInterval = 0.3, reduceMotion: Bool = false,
                initial: LetterPresentation = LetterPresentation()) -> some View {
      RollingCharacter(target: target, symbols: [target], ordinal: 0,
                       animation: .smooth(duration: duration), glyphBleed: EdgeInsets(),
                       reduceMotion: reduceMotion, presentation: initial)
        .font(font)
    }

    // Seed the observer only once. SwiftUI must preserve the same state across root updates.
    let view = NSHostingView(rootView: letter("i", reduceMotion: true, initial: presentation))
    let wide = NSHostingView(rootView: Text(verbatim: "W").font(font))
    let narrow = NSHostingView(rootView: Text(verbatim: "l").font(font))
    let window = host(view, wide, narrow)
    defer { window.contentView = nil }
    try #require(wide.fittingSize.width > narrow.fittingSize.width)
    try await waitForLayout(view, waitingFor: "initial i", observed: "\(presentation.frame)") {
      presentation.frame.current == "i"
    }

    // Keep the intermediate frame observable throughout the wait, even on busy runners.
    view.rootView = letter("W", duration: 6)
    try await waitForLayout(view, waitingFor: "i moving to W", observed: "\(presentation.frame)") {
      presentation.frame.current == "i" && presentation.frame.incoming == "W"
    }
    try #require(presentation.frame.fraction > 0 && presentation.frame.fraction < 1)

    // Both endpoints are narrow. Only the interrupted frame can contribute W's width.
    view.rootView = letter("l")
    view.layoutSubtreeIfNeeded()
    #expect(view.fittingSize.width == wide.fittingSize.width)
    try await waitForLayout(view, waitingFor: "settled l at width \(narrow.fittingSize.width)",
                            observed: "\(presentation.frame), width \(view.fittingSize.width)") {
      presentation.frame.current == "l" && view.fittingSize.width == narrow.fittingSize.width
    }
    #expect(presentation.frame == LetterFrame(current: "l"))
    #expect(view.fittingSize.width == narrow.fittingSize.width)
  }

  @Test
  func stringViewFollowsReduceMotionChanges() async throws {
    let font = Font.system(size: 48)
    func label(reduced: Bool) -> some View {
      AnimateNumberText(font: font, value: "Wi", animation: .reel(spinningDuration: 30))
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.numberTextReduceMotion, reduced)
    }

    // While spinning, both columns reserve W's width. Reduce Motion restores i's width.
    let view = NSHostingView(rootView: label(reduced: false))
    func reference(_ second: String) -> some View {
      HStack(spacing: 0) {
        Text(verbatim: "W")
        Text(verbatim: second)
      }
      .font(font.weight(.regular))
    }
    let wide = NSHostingView(rootView: reference("W"))
    let narrow = NSHostingView(rootView: reference("i"))
    let window = host(view, wide, narrow)
    defer { window.contentView = nil }

    let spinning = wide.fittingSize.width
    let stationary = narrow.fittingSize.width
    try #require(spinning > stationary)
    try await waitForLayout(view, waitingFor: "spinning width \(spinning)",
                            observed: "width \(view.fittingSize.width)") {
      view.fittingSize.width == spinning
    }

    view.rootView = label(reduced: true)
    try await waitForLayout(view, waitingFor: "static width \(stationary)",
                            observed: "width \(view.fittingSize.width)") {
      view.fittingSize.width == stationary
    }
  }

  @Test(arguments: [AnimateNumberTextAnimation.smooth(duration: 0.2),
                    .reel(spinningDuration: 0.2, settleDuration: 0)])
  func recordsFinalFrameAndReleasesTemporaryWidth(_ animation: AnimateNumberTextAnimation) async throws {
    let font = Font.system(size: 48)
    let presentation = LetterPresentation()
    presentation.frame = LetterFrame(current: "W")
    let roll = CharacterRoll(previous: "W", target: "i", symbols: ["W", "i"],
                             ordinal: 1, animation: animation)
    let view = NSHostingView(rootView: CharacterTransition(roll: roll, presentation: presentation).font(font))
    let wide = NSHostingView(rootView: Text(verbatim: "W").font(font))
    let narrow = NSHostingView(rootView: Text(verbatim: "i").font(font))
    let window = host(view, wide, narrow)
    defer { window.contentView = nil }

    try #require(wide.fittingSize.width > narrow.fittingSize.width)
    #expect(view.fittingSize.width == wide.fittingSize.width)
    try await waitForLayout(view, waitingFor: "i at width \(narrow.fittingSize.width)",
                            observed: "\(presentation.frame), width \(view.fittingSize.width)") {
      presentation.frame.current == "i" && view.fittingSize.width == narrow.fittingSize.width
    }
    #expect(presentation.frame == LetterFrame(current: "i", direction: roll.direction))
    #expect(view.fittingSize.width == narrow.fittingSize.width)
  }
}
#endif
