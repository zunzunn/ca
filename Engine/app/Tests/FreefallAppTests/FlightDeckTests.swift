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

    @Test func panelDoesNotOpenASecondMic() async throws {
        _ = NSApplication.shared
        let s = onboardingState()
        s.onboarded = true
        s.listening = true
        let deck = FlightDeck(s)
        let before = Set(NSApp.windows.map(ObjectIdentifier.init))
        deck.prepare()
        #expect(!deck.voice.active)
        let started = CACurrentMediaTime()
        deck.toggle()
        print("Friday panel show ms", (CACurrentMediaTime() - started) * 1000)
        defer { deck.close(cancel: false) }
        #expect(!deck.voice.active && !deck.submitted)
        let p = try #require(NSApp.windows.first { !before.contains(ObjectIdentifier($0)) && $0 is NSPanel && $0.frame.width == 450 })
        #expect(!p.isKeyWindow)
        let screen = try #require(p.screen)
        #expect(abs(screen.visibleFrame.midX - p.frame.midX) < 2)
        #expect(abs(screen.visibleFrame.maxY - p.frame.maxY) < 3)
        deck.close(cancel: false)
        #expect(!p.isVisible)
        for _ in 0..<3 {
            try await Task.sleep(nanoseconds: 300_000_000)
            let tick = CACurrentMediaTime()
            deck.toggle()
            print("Friday repeat show ms", (CACurrentMediaTime() - tick) * 1000)
            #expect(p.isVisible)
            deck.close(cancel: false)
        }
    }
}
