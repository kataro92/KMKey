import Foundation
import Testing
@testable import KMKeyEngine

@Suite("Telex vowel transforms")
struct TelexVowelTests {
    @Test(arguments: [
        ("as", "á"),
        ("af", "à"),
        ("ar", "ả"),
        ("ax", "ã"),
        ("aj", "ạ"),
        ("dd", "đ"),
        ("aa", "â"),
        ("aw", "ă"),
        ("ee", "ê"),
        ("oo", "ô"),
        ("ow", "ơ"),
        ("uw", "ư"),
    ])
    func vowelAndTonePairs(raw: String, expected: String) {
        #expect(TelexTransform.compose(raw) == expected)
    }
}

@Suite("Telex words")
struct TelexWordTests {
    @Test func tieengs() {
        #expect(TelexTransform.compose("tieengs") == "tiếng")
    }

    @Test func uowis() {
        #expect(TelexTransform.compose("uowis") == "ưới")
    }

    @Test func vietnamese() {
        #expect(TelexTransform.compose("vieetj") == "việt")
    }

    @Test func removeToneWithZ() {
        #expect(TelexTransform.compose("as") == "á")
        #expect(TelexTransform.compose("asz") == "a")
    }
}

@Suite("TelexEngine flow")
struct TelexEngineFlowTests {
    @Test func composesThenCommitsOnSpace() {
        var engine = TelexEngine()
        #expect(engine.handle(character: "t") == .composing(display: "t"))
        #expect(engine.handle(character: "i") == .composing(display: "ti"))
        #expect(engine.handle(character: "e") == .composing(display: "tie"))
        #expect(engine.handle(character: "e") == .composing(display: "tiê"))
        #expect(engine.handle(character: "n") == .composing(display: "tiên"))
        #expect(engine.handle(character: "g") == .composing(display: "tiêng"))
        #expect(engine.handle(character: "s") == .composing(display: "tiếng"))
        #expect(engine.handle(character: " ") == .commit(text: "tiếng "))
    }

    @Test func backspaceUpdatesDisplay() {
        var engine = TelexEngine()
        _ = engine.handle(character: "d")
        _ = engine.handle(character: "d")
        #expect(engine.displayText == "đ")
        #expect(engine.handleBackspace() == .composing(display: "d"))
    }

    @Test func passesThroughWhenBufferEmpty() {
        var engine = TelexEngine()
        #expect(engine.handle(character: "1") == .passThrough(text: "1"))
    }
}
