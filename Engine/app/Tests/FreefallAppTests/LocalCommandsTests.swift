import Foundation
import Testing
@testable import FreefallApp

@Suite struct LocalCommandsTests {
    @Test func wakeWord() {
        #expect(LocalCommands.command("Friday, open Safari") == "open Safari")
        #expect(LocalCommands.command("FRI DAY open Safari") == "open Safari")
        for ignored in ["Friday", "Fri day!", "open Safari", "Try Friday, open Safari", "Fridays off"] {
            #expect(LocalCommands.command(ignored) == nil)
        }
    }

    @Test func pausesAndLimits() {
        let speech = Data(repeating: 10, count: 1920)
        let silence = Data(repeating: 0, count: 1920)
        for duration in [0, 2, 20, 501] {
            var input = LocalCommands()
            for _ in 0..<duration { #expect(input.push(speech) == nil) }
            for _ in 0..<17 { #expect(input.push(silence) == nil) }
            #expect((input.push(silence) != nil) == (duration == 20))
            #expect(input.push(silence) == nil)
        }
    }
}
