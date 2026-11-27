import Foundation
import Testing
@testable import KMKeyEngine

/// Common Vietnamese syllables covering every nucleus, final and tone.
let vietnameseCorpus: [String] = """
a á à ả ã ạ ă ắ ằ ẳ ẵ ặ â ấ ầ ẩ ẫ ậ e é è ẻ ẽ ẹ ê ế ề ể ễ ệ i í ì ỉ ĩ ị o ó ò ỏ õ ọ ô ố ồ ổ ỗ ộ
ơ ớ ờ ở ỡ ợ u ú ù ủ ũ ụ ư ứ ừ ử ữ ự y ý ỳ ỷ ỹ ỵ đ
tôi bạn anh chị em ông bà cha mẹ con cháu người nước việt nam hà nội sài gòn đà nẵng huế
tiếng nói viết đọc học hành trường lớp thầy cô giáo sinh viên bài tập kiểm tra điểm số
không có được với những này đó kia đây đấy rồi chưa đã sẽ đang vẫn còn cũng nữa lắm quá
một hai ba bốn năm sáu bảy tám chín mười trăm nghìn triệu tỷ
ăn uống ngủ nghỉ chơi làm việc đi đứng ngồi nằm chạy nhảy bơi xem nghe nhìn thấy biết hiểu
yêu ghét thương nhớ mong muốn cần phải nên hãy đừng chớ xin cảm ơn lỗi vui buồn giận sợ
trời đất mây mưa nắng gió bão sấm chớp sông núi biển rừng cây hoa lá cỏ quả trái
nhà cửa phòng bếp giường tủ bàn ghế đèn quạt điện thoại máy tính bàn phím chuột màn hình
xe đạp ô tô tàu thuyền máy bay đường phố ngõ hẻm cầu chợ siêu thị
gà vịt chó mèo lợn bò trâu ngựa chim cá tôm cua ốc rắn chuột khỉ hổ báo voi gấu
cơm phở bún bánh mì xôi chè cà phê sữa trà nước mắm muối đường tiêu ớt tỏi hành gừng
khuya khuỷu khuấy ngoài ngoẹo xoáy hoặc huỳnh quyết quyển quốc quý quả quen quẹo
giường giữa giữ gìn giếng già gì giỏi giấy giờ giới giúp giận
khỏe thủy hòa họa tòa xòe lòe thuở huơ quờ khoan khoảng hoàng xoong boong
nguyễn trần lê phạm hoàng phan vũ võ đặng bùi đỗ hồ ngô dương lý
được rượu bướu hươu cứu lưu mưu hưu ngửi gửi cửi khuây ngoáy loay hoay
thuyền chuyện truyện khuyên tuyết nguyệt duyên huyện uyên yên yêu yếu yểu
nghiêng nghiệp nghĩa nghe nghề nghìn kẻ kê kế kỳ kịp kiếm kiên kiệt ghi ghê ghế
oai oái ngoái toại khoái uể thuế huệ khuê tuệ quê quệ
khoắc hoắc loắt choắt ngoằn ngoèo
""".split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)

/// Type `keys`, then a space; return what is on screen without the space.
private func commit(_ keys: String) -> String {
    var session = CompositionSession()
    session.type(keys + " ")
    return String(session.screen.dropLast())
}

@Suite("Vietnamese corpus")
struct VietnameseCorpusTests {
    @Test(arguments: vietnameseCorpus)
    func canonicalKeys(word: String) {
        let keys = TelexComposer.canonicalKeys(for: word)
        #expect(commit(keys) == word, "\(keys) → \(commit(keys)), want \(word)")
    }

    /// The tone key may be typed right after any letter from the first vowel on.
    @Test(arguments: vietnameseCorpus)
    func toneAnywhere(word: String) {
        let keys = Array(TelexComposer.canonicalKeys(for: word))
        guard let last = keys.last, TelexTone(key: last) != nil, keys.count > 2 else { return }
        let body = Array(keys.dropLast())
        guard let firstVowel = body.firstIndex(where: { "aeiouy".contains($0) }) else { return }
        for position in (firstVowel + 1)...body.count {
            var variant = body
            variant.insert(last, at: position)
            let typed = String(variant)
            // `qu`/`gi` glides: a tone right after the glide sits on it until the real vowel arrives,
            // and that is still fine because tone placement is recomputed on every key.
            #expect(commit(typed) == word, "\(typed) → \(commit(typed)), want \(word)")
        }
    }

    @Test(arguments: vietnameseCorpus)
    func capitalized(word: String) {
        let title = word.prefix(1).uppercased() + word.dropFirst()
        let keys = TelexComposer.canonicalKeys(for: title)
        #expect(commit(keys) == title, "\(keys) → \(commit(keys))")

        let upper = word.uppercased()
        let upperKeys = TelexComposer.canonicalKeys(for: upper)
        #expect(commit(upperKeys) == upper, "\(upperKeys) → \(commit(upperKeys))")
    }

    /// Backspacing every character leaves nothing; backspace + retype the last letter restores the word.
    @Test(arguments: vietnameseCorpus)
    func backspace(word: String) {
        let keys = TelexComposer.canonicalKeys(for: word)
        var session = CompositionSession()
        session.type(keys)
        #expect(session.screen == word)
        for _ in 0..<word.count { session.backspace() }
        #expect(session.screen == "")

        guard word.count > 1, let lastLetter = word.last else { return }
        session = CompositionSession()
        session.type(keys)
        session.backspace()
        // The tone may hop to its proper vowel (thoại → thọa), letters stay the same.
        #expect(session.screen.map(TelexRules.toneless) == word.dropLast().map(TelexRules.toneless))
        session.type(TelexComposer.canonicalKeys(for: String(lastLetter)))
        session.type(" ")
        #expect(session.screen == word + " ", "\(word): backspace + retype → \(session.screen)")
    }
}

@Suite("CompositionSession screen sync")
struct CompositionSessionTests {
    @Test func losBecomesLoNotLlo() {
        var session = CompositionSession()
        session.type("los")
        #expect(session.screen == "ló")
    }

    @Test func lossShowsLiteralThenRestoresEnglish() {
        var session = CompositionSession()
        session.type("loss")
        #expect(session.screen == "los")
        session.type(" ")
        #expect(session.screen == "loss ")
    }

    @Test func sentence() {
        var session = CompositionSession()
        session.type("Tooi yeeu tieengs Vieejt Nam.")
        #expect(session.screen == "Tôi yêu tiếng Việt Nam.")
    }

    @Test func sentenceWithFreeMarking() {
        var session = CompositionSession()
        session.type("Nguoiwf Vietej ddi hojc tuwf sasng ddeens toois")
        #expect(session.screen == "Người Việt đi học từ sáng đến tối")
    }

    @Test func mixedVietnameseAndEnglish() {
        var session = CompositionSession()
        session.type("Mai tooi push code leen github, nhows review pull request nhes!")
        #expect(session.screen == "Mai tôi push code lên github, nhớ review pull request nhé!")
    }

    @Test func englishSentence() {
        var session = CompositionSession()
        session.type("Please check the windows server error log, thanks.")
        #expect(session.screen == "Please check the windows server error log, thanks.")
    }

    @Test func punctuationAndNumbers() {
        var session = CompositionSession()
        session.type("GiaS: 100k (ddax goomf VAT); ddiaj chir: 12 Hangf Bacj")
        #expect(session.screen == "Giá: 100k (đã gồm VAT); địa chỉ: 12 Hàng Bạc")
    }

    @Test func wStandalone() {
        var session = CompositionSession()
        session.type("w tw nhw nhwng thw")
        #expect(session.screen == "ư tư như nhưng thư")
    }

    @Test func typoFixWithBackspace() {
        var session = CompositionSession()
        session.type("vieejy⌫t")
        #expect(session.screen == "việt")
        session.type(" naa⌫am")
        #expect(session.screen == "việt nam")
    }

    @Test func backspaceToneRetype() {
        var session = CompositionSession()
        session.type("hoafn⌫⌫")
        #expect(session.screen == "hò")
        session.type("ang")
        #expect(session.screen == "hoàng")
    }

    @Test func backspaceAfterCommittedWordDeletesScreenText() {
        var session = CompositionSession()
        session.type("ddi ⌫⌫⌫")
        #expect(session.screen == "")
    }

    @Test func returnCommitsAndRestores() {
        var session = CompositionSession()
        session.type("xin\nchaof\nuse\n")
        #expect(session.screen == "xin\nchào\nuse\n")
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
        for (input, expected) in [
            ("c", "c"),
            ("co", "co"),
            ("coo", "cô"),
            ("coon", "côn"),
            ("coong", "công"),
            ("coongj", "cộng"),
        ] as [(String, String)] {
            var session = CompositionSession()
            session.type(input)
            #expect(session.screen == expected, "typed \(input)")
        }
    }

    @Test func toneMovesWhenFinalTyped() {
        var session = CompositionSession()
        session.type("hoaf")
        #expect(session.screen == "hòa")
        session.type("n")
        #expect(session.screen == "hoàn")
        session.type("g")
        #expect(session.screen == "hoàng")
    }

    @Test func englishRestoreShowsWhileTyping() {
        var session = CompositionSession()
        session.type("text")
        #expect(session.screen == "text")
        session.type("s")
        #expect(session.screen == "texts")
    }
}
