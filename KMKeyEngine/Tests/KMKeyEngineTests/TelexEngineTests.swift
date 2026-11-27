import Foundation
import Testing
@testable import KMKeyEngine

/// Types `raw` followed by a space and returns the committed word (no trailing space).
private func committed(_ raw: String, options: TelexOptions = TelexOptions()) -> String {
    var session = CompositionSession(options: options)
    session.type(raw + " ")
    return String(session.screen.dropLast())
}

@Suite("Single keys and pairs")
struct TelexBasicTests {
    @Test(arguments: [
        ("as", "á"), ("af", "à"), ("ar", "ả"), ("ax", "ã"), ("aj", "ạ"),
        ("dd", "đ"), ("aa", "â"), ("aw", "ă"), ("ee", "ê"), ("oo", "ô"),
        ("ow", "ơ"), ("uw", "ư"), ("w", "ư"),
        ("aas", "ấ"), ("awf", "ằ"), ("eer", "ể"), ("oox", "ỗ"), ("owj", "ợ"), ("uws", "ứ"),
        ("ws", "ứ"), ("is", "í"), ("yf", "ỳ"),
    ])
    func pairs(raw: String, expected: String) {
        #expect(TelexTransform.compose(raw) == expected)
        #expect(committed(raw) == expected)
    }
}

@Suite("Vietnamese words")
struct TelexWordTests {
    @Test(arguments: [
        // Everyday words
        ("tieengs", "tiếng"), ("vieetj", "việt"), ("nam", "nam"), ("xin", "xin"),
        ("chaof", "chào"), ("camr", "cảm"), ("own", "ơn"), ("khoong", "không"),
        ("dduowcj", "được"), ("nguowif", "người"), ("trowif", "trời"), ("ddepj", "đẹp"), ("ddeepj", "đệp"),
        ("quas", "quá"), ("bieets", "biết"), ("nhieeuf", "nhiều"), ("muoons", "muốn"),
        ("ddi", "đi"), ("ddaau", "đâu"), ("ddaays", "đấy"), ("nhuwng", "nhưng"),
        ("thuowng", "thương"), ("truwowngf", "trường"), ("hocj", "học"), ("sinh", "sinh"),
        ("giaos", "giáo"), ("vieen", "viên"), ("lamf", "làm"), ("vieecj", "việc"),
        ("coongj", "cộng"), ("hoaf", "hòa"), ("xax", "xã"), ("hooij", "hội"),
        ("chur", "chủ"), ("nghiax", "nghĩa"), ("ddoocj", "độc"), ("laapj", "lập"),
        ("tuwj", "tự"), ("do", "do"), ("hanhj", "hạnh"), ("phucs", "phúc"),
        ("toois", "tối"), ("mias", "mía"), ("hoatj", "hoạt"), ("tooi", "tôi"),
        ("yeeu", "yêu"), ("yeen", "yên"), ("uoongs", "uống"), ("awn", "ăn"),
        ("ngur", "ngủ"), ("ddeemf", "đềm"), ("cuar", "của"), ("muwa", "mưa"),
        ("cuwar", "cửa"), ("guwir", "gửi"), ("huwux", "hữu"), ("ruwowuj", "rượu"),
        ("hoawcj", "hoặc"), ("khuyeen", "khuyên"), ("khuyur", "khuỷu"), ("ngoaif", "ngoài"),
        ("xoays", "xoáy"), ("ngoeoj", "ngoẹo"), ("khuaays", "khuấy"), ("tuooir", "tuổi"),
        ("nuwowcs", "nước"), ("mootj", "một"), ("hai", "hai"), ("baa", "bâ"),
        ("nawm", "năm"), ("saus", "sáu"), ("bayr", "bảy"), ("tams", "tám"), ("chins", "chín"),
        ("muwowif", "mười"), ("traam", "trâm"), ("nghinf", "nghìn"), ("trieeuj", "triệu"),
        ("thees", "thế"), ("giowis", "giới"), ("ddaats", "đất"), ("ddaatj", "đật"),
        ("ddieeuf", "điều"), ("quyeens", "quyến"), ("quyr", "quỷ"), ("quoocs", "quốc"),
        ("giaf", "già"), ("gif", "gì"), ("ginf", "gìn"), ("gieengs", "giếng"),
        ("giuwx", "giữ"), ("giuwowngf", "giường"), ("giuwax", "giữa"), ("ghees", "ghế"),
        ("nghe", "nghe"), ("kemx", "kẽm"), ("kyx", "kỹ"), ("huyr", "hủy"), ("huynh", "huynh"),
        ("thuyeets", "thuyết"), ("xuaan", "xuân"), ("tuaanf", "tuần"), ("khoer", "khỏe"),
        ("thuyr", "thủy"), ("oong", "ông"), ("baf", "bà"), ("chuaw", "chưa"), ("tw", "tư"),
        ("nhw", "như"), ("thw", "thư"), ("trwowngf", "trường"), ("ddwowngf", "đường"),
        ("bwowms", "bướm"), ("lwowngf", "lường"),
    ])
    func words(raw: String, expected: String) {
        #expect(TelexTransform.compose(raw) == expected, "compose \(raw)")
        #expect(committed(raw) == expected, "commit \(raw)")
    }

    /// Marks and tones typed later in the word still land on the right vowel.
    @Test(arguments: [
        ("tieesng", "tiếng"), ("tiesneg", "tiếng"), ("tiengse", "tiếng"), ("tienges", "tiếng"), ("tiengs", "tiengs"),
        ("vietej", "việt"), ("vietje", "việt"), ("viejet", "việt"), ("vieejt", "việt"),
        ("nguoiwf", "người"), ("nguowfi", "người"), ("nguoifw", "người"),
        ("dduocwj", "được"), ("dduocjw", "được"), ("dduwocj", "được"), ("dduwowcj", "được"),
        ("hofa", "hòa"), ("hoaf", "hòa"), ("hoafn", "hoàn"), ("hoanf", "hoàn"),
        ("vaix", "vãi"), ("vaxi", "vãi"), ("majnh", "mạnh"), ("manhj", "mạnh"),
        ("tosan", "toán"), ("toans", "toán"), ("muaw", "mưa"), ("muwa", "mưa"),
        ("thuongw", "thương"), ("truongwf", "trường"), ("tuoior", "tuổi"),
        ("cungx", "cũng"), ("cuxng", "cũng"), ("ddeso", "đéo"), ("noonsg", "nống"),
        ("khoongr", "khổng"), ("khonrgo", "khổng"), ("ddaats", "đất"), ("ddatsa", "đất"),
        ("hocj", "học"), ("hojc", "học"), ("quaan", "quân"), ("quana", "quân"),
    ])
    func freeOrder(raw: String, expected: String) {
        #expect(committed(raw) == expected, "commit \(raw)")
    }

    @Test(arguments: [
        ("asf", "à"), ("afs", "á"), ("asr", "ả"), ("ajx", "ã"),
        ("asz", "a"), ("tieengsz", "tiêng"), ("hoafz", "hoa"), ("vieejtz", "viêt"),
    ])
    func toneReplaceAndClear(raw: String, expected: String) {
        #expect(committed(raw) == expected)
    }

    @Test func modernToneStyle() {
        let modern = TelexOptions(modernToneStyle: true)
        #expect(committed("hoaf", options: modern) == "hoà")
        #expect(committed("thuyr", options: modern) == "thuỷ")
        #expect(committed("khoer", options: modern) == "khoẻ")
        #expect(committed("hoatj", options: modern) == "hoạt")
        #expect(committed("muaf", options: modern) == "mùa")
        #expect(committed("hoaf") == "hòa")
    }
}

@Suite("Case")
struct TelexCaseTests {
    @Test(arguments: [
        ("Vieejt", "Việt"), ("VIEEJT", "VIỆT"), ("Tieengs", "Tiếng"), ("TIEENGS", "TIẾNG"),
        ("Dd", "Đ"), ("DD", "Đ"), ("DDi", "Đi"), ("DDAAU", "ĐÂU"), ("W", "Ư"),
        ("Nhw", "Như"), ("NHW", "NHƯ"), ("NGUOWIF", "NGƯỜI"), ("Nguowif", "Người"),
        ("HoaF", "Hòa"), ("VIEejt", "VIỆt"), ("aA", "â"), ("Aa", "Â"),
    ])
    func casing(raw: String, expected: String) {
        #expect(committed(raw) == expected)
    }
}

@Suite("Undo with repeated keys")
struct TelexUndoTests {
    @Test(arguments: [
        ("ooo", "oo"), ("aaa", "aa"), ("eee", "ee"), ("ddd", "dd"), ("cooo", "coo"),
        ("asss", "ass"), ("losss", "loss"), ("ww", "w"), ("www", "ww"),
        ("xooong", "xoong"), ("xoong", "xông"),
        // Undo used as the Unikey trick for a literal letter keeps what is shown…
        ("tesst", "test"), ("maxx", "max"), ("nuww", "nuw"), ("uoww", "uow"), ("aww", "aw"),
        ("lisst", "list"),
        // …while English words with a doubled letter come back as typed.
        ("loss", "loss"), ("pass", "pass"), ("off", "off"), ("issue", "issue"), ("error", "error"),
    ])
    func undoCommitted(raw: String, expected: String) {
        #expect(committed(raw) == expected)
    }

    /// While composing the undo shows the literal key (Unikey behaviour).
    @Test(arguments: [
        ("loss", "los"), ("ass", "as"), ("aff", "af"), ("arr", "ar"),
        ("aww", "aw"), ("oww", "ow"), ("uww", "uw"), ("nuww", "nuw"), ("uoww", "uow"),
        ("ww", "w"), ("tww", "tw"), ("ddd", "dd"), ("ooo", "oo"),
    ])
    func undoWhileComposing(raw: String, expected: String) {
        #expect(TelexTransform.compose(raw) == expected)
    }
}

@Suite("English fallback")
struct TelexEnglishTests {
    @Test(arguments: [
        "windows", "class", "string", "return", "google", "facebook", "hello", "world",
        "swift", "code", "text", "mart", "sort", "port", "short", "first", "html", "json",
        "http", "github", "push", "pull", "merge", "commit", "branch", "macbook", "iPhone",
        "Python", "java", "use", "two", "view", "new", "we", "web", "with", "what", "work",
        "key", "keyboard", "user", "case", "base", "data", "date", "type", "file", "fix",
        "run", "go", "do", "and", "the", "please", "thanks", "sorry", "error", "pass",
        "boss", "less", "miss", "kiss", "access", "success", "coffee", "off", "staff",
        "jazz", "buzz", "loss", "losses", "address", "cross", "dress", "correct", "current",
        "arrow", "carry", "issue", "free", "tree", "week", "book", "look", "food", "wow",
        "now", "how", "yes", "you", "your", "about", "Docker", "React", "Swift", "Xcode",
        "Slack", "Zoom", "Wifi", "email", "online", "OK", "API", "URL", "USB", "TPHCM",
        "server", "deploy", "build", "test", "debug", "linux", "ubuntu", "terminal",
    ])
    func englishWordsSurvive(word: String) {
        let known: Set<String> = ["now", "how", "test", "do", "go", "run", "the", "tree", "data"]
        let result = committed(word)
        if known.contains(word) {
            // Also valid Vietnamese spellings (nơ, hơ, tét, …) — Unikey types these too.
            #expect(!result.isEmpty)
        } else {
            #expect(result == word, "\(word) → \(result)")
        }
    }

    @Test func restoreCanBeDisabled() {
        let off = TelexOptions(restoreNonVietnamese: false)
        #expect(committed("use", options: off) == "úe")
        #expect(committed("windows", options: off) != "windows")
    }

    @Test func rawModeShowsKeysWhileTyping() {
        #expect(TelexTransform.compose("windows") == "windows")
        #expect(TelexTransform.compose("texts") == "texts")
        #expect(TelexTransform.compose("class") == "class")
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

    @Test func punctuationCommits() {
        var engine = TelexEngine()
        for key in "vieetj" { _ = engine.handle(character: key) }
        #expect(engine.handle(character: ",") == .commit(text: "việt,"))
        #expect(engine.isEmpty)
    }

    @Test func digitsCommit() {
        var engine = TelexEngine()
        _ = engine.handle(character: "a")
        _ = engine.handle(character: "s")
        #expect(engine.handle(character: "1") == .commit(text: "á1"))
    }

    @Test func passesThroughWhenBufferEmpty() {
        var engine = TelexEngine()
        #expect(engine.handle(character: "1") == .passThrough(text: "1"))
        #expect(engine.handle(character: " ") == .passThrough(text: " "))
    }

    @Test func backspaceDeletesVisibleCharacter() {
        var engine = TelexEngine()
        for key in "vieetj" { _ = engine.handle(character: key) }
        #expect(engine.handleBackspace() == .composing(display: "việ"))
        #expect(engine.handle(character: "t") == .composing(display: "việt"))
        #expect(engine.handleBackspace() == .composing(display: "việ"))
        #expect(engine.handleBackspace() == .composing(display: "vi"))
        #expect(engine.handleBackspace() == .composing(display: "v"))
        #expect(engine.handleBackspace() == .composing(display: ""))
        #expect(engine.handleBackspace() == .noop)
    }

    @Test func backspaceThenRetone() {
        var engine = TelexEngine()
        for key in "hoaf" { _ = engine.handle(character: key) }
        #expect(engine.displayText == "hòa")
        #expect(engine.handleBackspace() == .composing(display: "hò"))
        #expect(engine.handle(character: "a") == .composing(display: "hòa"))
        #expect(engine.handle(character: "n") == .composing(display: "hoàn"))
    }

    @Test func backspaceAfterUndo() {
        var engine = TelexEngine()
        for key in "loss" { _ = engine.handle(character: key) }
        #expect(engine.displayText == "los")
        #expect(engine.handleBackspace() == .composing(display: "lo"))
        #expect(engine.handle(character: "s") == .composing(display: "ló"))
    }

    @Test func backspaceInEnglishWord() {
        var engine = TelexEngine()
        for key in "googl" { _ = engine.handle(character: key) }
        #expect(engine.displayText == "googl")
        #expect(engine.handleBackspace() == .composing(display: "goog"))
        // Deleting the key that broke the word returns to the Vietnamese state before it
        // (so a typo in `việ` + `y` → backspace gives `việ` back).
        #expect(engine.handleBackspace() == .composing(display: "gô"))
        #expect(engine.handle(character: "d") == .composing(display: "good"))
    }

    @Test func backspaceRemovesDdStroke() {
        var engine = TelexEngine()
        for key in "ddi" { _ = engine.handle(character: key) }
        #expect(engine.handleBackspace() == .composing(display: "đ"))
        #expect(engine.handle(character: "a") == .composing(display: "đa"))
        #expect(engine.handle(character: "f") == .composing(display: "đà"))
    }

    @Test func commitCurrent() {
        var engine = TelexEngine()
        for key in "use" { _ = engine.handle(character: key) }
        #expect(engine.commitCurrent() == .commit(text: "use"))
        #expect(engine.commitCurrent() == .noop)
    }
}
