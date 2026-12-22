import Testing
@testable import FreefallApp

@Test func spokenNavigationStartsBeforeRelease() {
    var c = SpokenClauses()
    #expect(c.take("Can you open a new tab in").isEmpty)
    #expect(c.take("Can you open a new tab in Safari and open") == ["open safari"])
    #expect(c.take("Can you open a new tab in Safari and open YouTube").isEmpty)
    #expect(c.take("Can you open a new tab in Safari and open YouTube", settled: true) == ["open youtube in safari in a new tab"])
    #expect(c.take("Can you open a new tab in Safari and open YouTube.", final: true).isEmpty)
}

@Test func spokenNavigationWaitsForCompleteClauses() {
    var c = SpokenClauses()
    #expect(c.take("Open Safari", settled: true) == ["open safari"])
    #expect(c.take("Open Safari and then open YouTube and scroll down") == ["open youtube in safari"])
    #expect(c.take("Open Safari and then open YouTube and scroll down", final: true) == ["scroll down"])
    var direct = SpokenClauses()
    #expect(direct.take("Open YouTube", settled: true) == ["open https://youtube.com"])
}

@Test func spokenNavigationKeepsDictationAndCorrectionsSafe() {
    var c = SpokenClauses()
    let text = "Type open Safari and open YouTube"
    #expect(c.take(text, settled: true).isEmpty)
    #expect(c.take(text, final: true) == [text])
    var revision = SpokenClauses()
    #expect(revision.take("Open Safari", settled: true) == ["open safari"])
    #expect(revision.take("Open Chrome and open YouTube", final: true).isEmpty)
    #expect(revision.revised)
    var mixed = SpokenClauses()
    #expect(mixed.take("Open Safari and search for red shoes", final: true) == ["open safari", "search for red shoes"])
}
