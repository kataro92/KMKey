import Foundation

public struct TelexOptions: Sendable, Equatable {
    /// `hoà`, `thuỷ`, `khoẻ` instead of classic `hòa`, `thủy`, `khỏe`.
    public var modernToneStyle: Bool
    /// Show the raw keys when the word cannot be Vietnamese (`windows`, `class`, `text`),
    /// and restore them on commit for leftovers such as `use` → `úe`.
    public var restoreNonVietnamese: Bool
    /// A bare `w` (no u/o/a to modify) types `ư`: `w` → ư, `tw` → tư, `nhw` → như.
    public var bareWAsU: Bool

    public init(
        modernToneStyle: Bool = false,
        restoreNonVietnamese: Bool = true,
        bareWAsU: Bool = true
    ) {
        self.modernToneStyle = modernToneStyle
        self.restoreNonVietnamese = restoreNonVietnamese
        self.bareWAsU = bareWAsU
    }
}

/// Unikey-style Telex for a single word, processed key by key.
///
/// - Marks (`aa`, `aw`, `ee`, `oo`, `ow`, `uw`, `w`, `dd`) and tones (`s f r x j`, `z` clears)
///   can be typed anywhere in the word: `tieengs`, `tiesng`, `vietej`, `nguoiwf`.
/// - Repeating a key undoes it and makes it literal for the rest of the word:
///   `ass` → as, `ooo` → oo, `uww` → uw, `ww` → w, `ddd` → dd.
/// - Words that cannot be Vietnamese fall back to the raw keys.
public struct TelexComposer: Sendable, Equatable {
    public var options: TelexOptions

    /// Letters with vowel marks (â, ư, đ, …) but without the tone; case preserved.
    private(set) var letters: [Character] = []
    private(set) var tone: TelexTone?
    /// Every key typed for this word, case preserved.
    public private(set) var raw: [Character] = []
    /// Keys whose transform was undone; they are plain letters for the rest of the word.
    private var literalKeys: Set<Character> = []
    /// The word stopped being Vietnamese: keys are appended verbatim.
    public private(set) var isRawMode = false
    /// The user undid a transform (explicitly asked for a literal spelling).
    private var usedUndo = false
    /// Position of an `ư` produced by a bare `w` (so `ww` undoes to `w`, not `uw`).
    private var bareWIndex: Int?

    public init(options: TelexOptions = TelexOptions()) {
        self.options = options
    }

    public var isEmpty: Bool { raw.isEmpty }

    public mutating func reset() {
        self = TelexComposer(options: options)
    }

    // MARK: Output

    /// What should be on screen while composing.
    public var display: String {
        var out = letters
        if let tone, let index = VietnameseSpelling.toneIndex(in: letters, modern: options.modernToneStyle) {
            out[index] = TelexRules.applyTone(tone, to: out[index])
        }
        return String(out)
    }

    /// Final text when the word ends (space, punctuation, …).
    /// Words that are not Vietnamese get their raw keys back: `use` → use (not úe),
    /// `pass` → pass (not pas), `error` → error. A key typed three times in a row is the
    /// explicit Unikey-style literal (`asss` → ass, `aaa` → aa) and is kept as shown.
    public var commitText: String {
        guard options.restoreNonVietnamese, !isRawMode,
              letters.contains(where: TelexRules.isVowel),
              !VietnameseSpelling.isValidComplete(letters, tone: tone) else {
            return display
        }
        if usedUndo && Self.undoLooksIntentional(raw) {
            return display
        }
        return String(raw)
    }

    /// After an undo, decide between the shown literal (`tesst` → test, `maxx` → max) and the raw
    /// keys (`loss`, `pass`, `coffee`, `error` are English words with a doubled letter).
    static func undoLooksIntentional(_ keys: [Character]) -> Bool {
        let l = keys.map(TelexRules.lower)
        guard l.count >= 2 else { return false }
        for i in 0..<(l.count - 1) where l[i] == l[i + 1] {
            if i + 2 < l.count, l[i + 2] == l[i] { return true } // triple: asss, aaa, ooo
            let next: Character? = i + 2 < l.count ? l[i + 2] : nil
            let nextIsVowel = next.map(TelexRules.isVowel) ?? false
            switch l[i] {
            case "s", "f":
                // English doubles: -ss/-ff at the end or before a vowel (boss, off, coffee, issue).
                if next != nil && !nextIsVowel { return true }
            case "r":
                if !nextIsVowel { return true } // error, sorry keep raw; arr → ar
            case "x", "j", "w", "z":
                return true
            default:
                break
            }
        }
        return false
    }

    // MARK: Input

    public mutating func type(_ text: String) {
        for key in text { process(key) }
    }

    /// Feed one ASCII letter key (case = what the user typed).
    public mutating func process(_ key: Character) {
        raw.append(key)
        if isRawMode {
            letters.append(key)
            return
        }

        apply(key)
        normalizeHorn()

        if options.restoreNonVietnamese, !usedUndo,
           !VietnameseSpelling.isValidPrefix(letters, tone: tone) {
            isRawMode = true
            letters = raw
            tone = nil
            bareWIndex = nil
        }
    }

    /// Deletes the last visible character (like Unikey), keeping the word editable.
    public mutating func backspace() {
        guard !raw.isEmpty else { return }
        let target = String(display.dropLast())
        guard !target.isEmpty else {
            reset()
            return
        }

        // 1. Same keys minus the last one. In raw mode this also undoes the typo that made
        //    the word non-Vietnamese (`việ` + `y` shows `vieejy`; backspace → `việ`).
        var candidate = TelexComposer(options: options)
        for key in raw.dropLast() { candidate.process(key) }
        if isRawMode || candidate.display == target {
            self = candidate
            return
        }

        // 2. Canonical Telex keys for the remaining text (việ → vieej). The tone may move to
        //    its proper vowel (`hoàn` → backspace → `hòa`).
        candidate = TelexComposer(options: options)
        candidate.type(Self.canonicalKeys(for: target))
        if candidate.display == target
            || (!candidate.isRawMode
                && candidate.display.map(TelexRules.toneless) == target.map(TelexRules.toneless)) {
            self = candidate
            return
        }

        // 3. Literal text.
        candidate = TelexComposer(options: options)
        candidate.raw = Array(target)
        candidate.letters = Array(target)
        candidate.isRawMode = true
        self = candidate
    }

    /// Telex keys that reproduce `text`: `Việt` → `Vieetj`.
    static func canonicalKeys(for text: String) -> String {
        var keys = ""
        var tone: TelexTone?
        var previousPlain: Character?
        for c in text {
            var base = c
            if let found = TelexRules.toneOf(c) {
                tone = tone ?? found
                base = TelexRules.matchCase(TelexRules.toneless(c), like: c)
            }
            let lower = TelexRules.lower(base)
            if "aeo".contains(lower), previousPlain == lower {
                // `oo` as two letters (xoong): the second o undoes ô, the third is literal.
                keys += String(base) + String(base)
                previousPlain = nil
                continue
            }
            previousPlain = "aeo".contains(lower) ? lower : nil
            keys += TelexRules.telexKeys(for: base)
        }
        if let tone { keys.append(tone.rawValue) }
        return keys
    }

    // MARK: Transforms

    private mutating func apply(_ key: Character) {
        let k = TelexRules.lower(key)
        if literalKeys.contains(k) {
            append(key)
            return
        }

        let handled: Bool
        switch k {
        case "s", "f", "r", "x", "j":
            handled = applyTone(TelexTone(key: k)!, key: key)
        case "z":
            handled = removeTone()
        case "a", "e", "o":
            handled = applyCircumflex(k, key: key)
        case "w":
            handled = applyHorn(key: key)
        case "d":
            handled = applyStroke(key: key)
        default:
            handled = false
        }
        if !handled { append(key) }
    }

    private mutating func append(_ key: Character) {
        letters.append(key)
    }

    private mutating func markUndo(_ k: Character, literal key: Character) {
        literalKeys.insert(k)
        usedUndo = true
        letters.append(key)
    }

    private mutating func applyTone(_ newTone: TelexTone, key: Character) -> Bool {
        let parts = VietnameseSpelling.parse(letters)
        guard !parts.nucleus.isEmpty || VietnameseSpelling.isQuGlideOnly(letters) else { return false }
        if tone == newTone {
            tone = nil
            markUndo(TelexRules.lower(key), literal: key)
        } else {
            tone = newTone
        }
        return true
    }

    private mutating func removeTone() -> Bool {
        guard tone != nil else { return false }
        tone = nil
        return true
    }

    /// `aa` → â, `ee` → ê, `oo` → ô — the target may be earlier in the word (`tieng` + `e`).
    private mutating func applyCircumflex(_ k: Character, key: Character) -> Bool {
        let parts = VietnameseSpelling.parse(letters)
        guard let index = parts.nucleus.last(where: { TelexRules.plain(letters[$0]) == k }) else {
            return false
        }
        let current = TelexRules.toneless(letters[index])
        let hat: Character = k == "a" ? "â" : (k == "e" ? "ê" : "ô")

        if current == hat {
            letters[index] = TelexRules.matchCase(k, like: letters[index])
            markUndo(k, literal: key)
            return true
        }

        var candidate = letters
        candidate[index] = TelexRules.matchCase(hat, like: letters[index])
        guard isAcceptable(candidate) else { return false }
        letters = candidate
        return true
    }

    /// `w`: uo → ươ, u → ư, o → ơ, a → ă; bare `w` → ư; repeated → undo.
    private mutating func applyHorn(key: Character) -> Bool {
        let parts = VietnameseSpelling.parse(letters)
        let nucleus = parts.nucleus

        if nucleus.isEmpty {
            guard options.bareWAsU, parts.final.isEmpty, parts.rest.isEmpty else { return false }
            letters.append(TelexRules.matchCase("ư", like: key))
            bareWIndex = letters.count - 1
            return true
        }

        let l = letters.map(TelexRules.toneless)

        // u/ư followed by o/ô → ươ. With nothing after the o it is `uơ` (thuở, huơ) until a
        // final consonant or i/u arrives (normalizeHorn), unless the u was horned explicitly.
        for index in nucleus.dropLast() {
            let first = l[index], second = l[index + 1]
            guard "uư".contains(first), "oôơ".contains(second) else { continue }
            if second == "ơ" { break }
            let open = first == "u" && index + 2 == letters.count
            if !open {
                letters[index] = TelexRules.matchCase("ư", like: letters[index])
            }
            letters[index + 1] = TelexRules.matchCase("ơ", like: letters[index + 1])
            return true
        }

        // Already horned → undo.
        if nucleus.contains(where: { "ăơư".contains(l[$0]) }) {
            if let bare = bareWIndex, nucleus.contains(bare) {
                letters.remove(at: bare)
                bareWIndex = nil
            }
            for index in letters.indices {
                switch TelexRules.toneless(letters[index]) {
                case "ă": letters[index] = TelexRules.matchCase("a", like: letters[index])
                case "ơ": letters[index] = TelexRules.matchCase("o", like: letters[index])
                case "ư": letters[index] = TelexRules.matchCase("u", like: letters[index])
                default: break
                }
            }
            markUndo("w", literal: key)
            return true
        }

        for (from, to) in [("u", "ư"), ("o", "ơ"), ("a", "ă")] as [(Character, Character)] {
            guard let index = nucleus.first(where: { TelexRules.plain(l[$0]) == from }) else { continue }
            var candidate = letters
            candidate[index] = TelexRules.matchCase(to, like: letters[index])
            if isAcceptable(candidate) {
                letters = candidate
                return true
            }
        }
        return false
    }

    /// `dd` → đ (only as the initial consonant).
    private mutating func applyStroke(key: Character) -> Bool {
        guard letters.count == 1 else { return false }
        switch TelexRules.lower(letters[0]) {
        case "d":
            letters[0] = TelexRules.matchCase("đ", like: letters[0])
            return true
        case "đ":
            letters[0] = TelexRules.matchCase("d", like: letters[0])
            markUndo("d", literal: key)
            return true
        default:
            return false
        }
    }

    /// `ưo` / `uơ` + final / i / u → `ươ` (dduwocj → được, nguowif → người).
    private mutating func normalizeHorn() {
        let parts = VietnameseSpelling.parse(letters)
        let nucleus = parts.nucleus
        guard nucleus.count >= 2, nucleus.count == 3 || !parts.final.isEmpty else { return }
        let first = nucleus.lowerBound
        let pair = (TelexRules.toneless(letters[first]), TelexRules.toneless(letters[first + 1]))
        guard pair == ("ư", "o") || pair == ("u", "ơ") else { return }
        letters[first] = TelexRules.matchCase("ư", like: letters[first])
        letters[first + 1] = TelexRules.matchCase("ơ", like: letters[first + 1])
    }

    private func isAcceptable(_ candidate: [Character]) -> Bool {
        !options.restoreNonVietnamese || usedUndo
            || VietnameseSpelling.isValidPrefix(candidate, tone: tone)
    }
}
