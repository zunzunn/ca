import AppKit
import FreefallCore
import Testing
@testable import FreefallApp

@Suite @MainActor struct FlightDeckTests {
    @Test func setupComesBeforeSpeech() {
        _ = NSApplication.shared
        let s = onboardingState()
        s.onboarded = false
        var asked = false
        s.runOnboarding = { asked = true }
        let deck = FlightDeck(s)
        deck.toggle()
        #expect(asked && !deck.voice.active)
    }

    @Test func panelDoesNotOpenASecondMic() throws {
        _ = NSApplication.shared
        let s = onboardingState()
        s.onboarded = true
        s.listening = true
        let deck = FlightDeck(s)
        let before = Set(NSApp.windows.map(ObjectIdentifier.init))
        deck.toggle()
        defer { deck.close(cancel: false) }
        #expect(!deck.voice.active && !deck.submitted)
        let p = try #require(NSApp.windows.first { !before.contains(ObjectIdentifier($0)) && $0 is NSPanel && $0.frame.width == 450 })
        #expect(!p.isKeyWindow)
        let screen = try #require(p.screen)
        #expect(abs(screen.visibleFrame.midX - p.frame.midX) < 2)
        #expect(abs(screen.visibleFrame.maxY - p.frame.maxY) < 3)
        deck.close(cancel: false)
        #expect(!p.isVisible)
    }
}
