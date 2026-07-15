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

    @Test func hoaHuyen() {
        #expect(TelexTransform.compose("hoaf") == "hòa")
    }

    @Test func nghiaNga() {
        #expect(TelexTransform.compose("nghiaz") == "nghia")
        #expect(TelexTransform.compose("nghiax") == "nghĩa")
    }

    @Test func xaNga() {
        #expect(TelexTransform.compose("xax") == "xã")
    }

    @Test func chuNang() {
        #expect(TelexTransform.compose("chuj") == "chụ")
        #expect(TelexTransform.compose("chur") == "chủ")
    }

    @Test func congHoaXaHoi() {
        #expect(TelexTransform.compose("coongj") == "cộng")
        #expect(TelexTransform.compose("hoaf") == "hòa")
        #expect(TelexTransform.compose("xax") == "xã")
        #expect(TelexTransform.compose("hooij") == "hội")
        #expect(TelexTransform.compose("chur") == "chủ")
        #expect(TelexTransform.compose("nghiax") == "nghĩa")
        #expect(TelexTransform.compose("vieejt") == "việt")
        #expect(TelexTransform.compose("nam") == "nam")
    }

    @Test func tripleLetterUndo() {
        #expect(TelexTransform.compose("oo") == "ô")
        #expect(TelexTransform.compose("ooo") == "oo")
        #expect(TelexTransform.compose("aa") == "â")
        #expect(TelexTransform.compose("aaa") == "aa")
        #expect(TelexTransform.compose("ee") == "ê")
        #expect(TelexTransform.compose("eee") == "ee")
        #expect(TelexTransform.compose("dd") == "đ")
        #expect(TelexTransform.compose("ddd") == "dd")
        #expect(TelexTransform.compose("cooo") == "coo")
    }

    @Test func toneOnMainVowelNotLast() {
        #expect(TelexTransform.compose("vaix") == "vãi")
        #expect(TelexTransform.compose("bais") == "bái")
        #expect(TelexTransform.compose("baif") == "bài")
        #expect(TelexTransform.compose("aos") == "áo")
        #expect(TelexTransform.compose("toir") == "tỏi")
        #expect(TelexTransform.compose("toois") == "tối")
        #expect(TelexTransform.compose("hoaf") == "hòa")
        #expect(TelexTransform.compose("hoatj") == "hoạt")
        #expect(TelexTransform.compose("khoer") == "khỏe")
        #expect(TelexTransform.compose("thuyr") == "thủy")
        #expect(TelexTransform.compose("mias") == "mía")
        #expect(TelexTransform.compose("nguowif") == "người")
    }

    @Test func freeToneMarking() {
        #expect(TelexTransform.compose("vaxi") == "vãi")
        #expect(TelexTransform.compose("vaix") == "vãi")
        #expect(TelexTransform.compose("hofa") == "hòa")
        #expect(TelexTransform.compose("hoaf") == "hòa")
        #expect(TelexTransform.compose("majnh") == "mạnh")
        #expect(TelexTransform.compose("manhj") == "mạnh")
        #expect(TelexTransform.compose("viejet") == "việt")
    }

    @Test func wTransformUndo() {
        #expect(TelexTransform.compose("uw") == "ư")
        #expect(TelexTransform.compose("uww") == "uw")
        #expect(TelexTransform.compose("nuww") == "nuw")
        #expect(TelexTransform.compose("aw") == "ă")
        #expect(TelexTransform.compose("aww") == "aw")
        #expect(TelexTransform.compose("ow") == "ơ")
        #expect(TelexTransform.compose("oww") == "ow")
        #expect(TelexTransform.compose("uow") == "ươ")
        #expect(TelexTransform.compose("uoww") == "uow")
    }

    @Test func toneKeyUndo() {
        #expect(TelexTransform.compose("los") == "ló")
        #expect(TelexTransform.compose("loss") == "los")
        #expect(TelexTransform.compose("losss") == "ló")
        #expect(TelexTransform.compose("as") == "á")
        #expect(TelexTransform.compose("ass") == "as")
        #expect(TelexTransform.compose("asss") == "á")
        #expect(TelexTransform.compose("aff") == "af")
        #expect(TelexTransform.compose("ar") == "ả")
        #expect(TelexTransform.compose("arr") == "ar")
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
