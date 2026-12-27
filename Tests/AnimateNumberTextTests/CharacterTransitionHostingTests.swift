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

  private func waitForLayout(_ view: NSView, until ready: () -> Bool) async throws {
    let deadline = ProcessInfo.processInfo.systemUptime + 3
    repeat {
      view.layoutSubtreeIfNeeded()
      view.displayIfNeeded()
      if ready() { return }
      try await Task.sleep(nanoseconds: 16_000_000)
    } while ProcessInfo.processInfo.systemUptime < deadline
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
    try await waitForLayout(view) { presentation.frame.fraction == 0.375 }
    let frame = presentation.frame
    #expect(frame == LetterFrame(current: "한", incoming: "사", fraction: 0.375))
    let next = CharacterRoll(previous: frame.current, target: "별", symbols: ["별"],
                             ordinal: 0, animation: .smooth(), interrupted: frame)
    #expect(next.frame(at: next.start.fraction) == frame)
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
    try await waitForLayout(view) {
      presentation.frame.current == "i" && view.fittingSize.width == narrow.fittingSize.width
    }
    #expect(presentation.frame == LetterFrame(current: "i", direction: roll.direction))
    #expect(view.fittingSize.width == narrow.fittingSize.width)
  }
}
#endif
