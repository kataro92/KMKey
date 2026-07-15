import Foundation
import Testing
@testable import KMKeyEngine

@Suite("CompositionSession screen sync")
struct CompositionSessionTests {
    @Test func losBecomesLoNotLlo() {
        var session = CompositionSession()
        session.type("los")
        #expect(session.screen == "ló")
    }

    @Test func lossUndo() {
        var session = CompositionSession()
        session.type("loss")
        #expect(session.screen == "los")
    }

    @Test func congHoa() {
        var session = CompositionSession()
        session.type("coongj hoaf")
        #expect(session.screen == "cộng hòa")
    }

    @Test func vaxiFreeMarking() {
        var session = CompositionSession()
        session.type("vaxi")
        #expect(session.screen == "vãi")
    }

    @Test func oooUndo() {
        var session = CompositionSession()
        session.type("ooo")
        #expect(session.screen == "oo")
    }

    @Test func nuwwUndo() {
        var session = CompositionSession()
        session.type("nuww")
        #expect(session.screen == "nuw")
    }

    @Test func ooTransform() {
        var session = CompositionSession()
        session.type("oo")
        #expect(session.screen == "ô")
    }

    @Test func stepwiseLosNoDuplicate() {
        var session = CompositionSession()
        session.handle("l")
        #expect(session.screen == "l")
        session.handle("o")
        #expect(session.screen == "lo")
        session.handle("s")
        #expect(session.screen == "ló")
        #expect(!session.screen.contains("ll"))
    }

    @Test func stepwiseCoongj() {
        var session = CompositionSession()
        for (input, expected) in [
            ("c", "c"),
            ("co", "co"),
            ("coo", "cô"),
            ("coon", "côn"),
            ("coong", "công"),
            ("coongj", "cộng"),
        ] as [(String, String)] {
            session = CompositionSession()
            session.type(input)
            #expect(session.screen == expected, "typed \(input)")
        }
    }
}

@Suite("Telex scenario matrix")
struct TelexScenarioMatrixTests {
    @Test(arguments: [
        ("los", "ló"),
        ("loss", "los"),
        ("vaix", "vãi"),
        ("vaxi", "vãi"),
        ("hoaf", "hòa"),
        ("hofa", "hòa"),
        ("coongj", "cộng"),
        ("ooo", "oo"),
        ("nuww", "nuw"),
        ("aww", "aw"),
        ("ass", "as"),
        ("tieengs", "tiếng"),
        ("vieejt", "việt"),
        ("viejet", "việt"),
        ("nguowif", "người"),
        ("hoatj", "hoạt"),
        ("toois", "tối"),
        ("mias", "mía"),
        ("dd", "đ"),
        ("ddd", "dd"),
    ])
    func composeMatrix(raw: String, expected: String) {
        #expect(TelexTransform.compose(raw) == expected)
        var session = CompositionSession()
        session.type(raw)
        #expect(session.screen == expected)
    }
}
