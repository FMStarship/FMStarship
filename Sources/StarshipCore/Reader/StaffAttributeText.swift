import Foundation

/// FM's words for staff attributes, found the way FM's own function for the word finds them, without running it. The
/// function's bands and the texts it asks FM's string lookup for are read from its code in FM's memory. The texts come
/// from FM's language file, and the form FM shows is taken only where it's certain.
public enum StaffAttributeText {
    /// The function's bands, highest first: the lowest value of each and the text FM asks for. The function takes the
    /// value in w0, maybe moving it to another register first. It compares that register with each band's lowest in turn
    /// and branches past the band when the value is lower (`b.lt`). Then it names the text in two moves into w1: its low
    /// half, then its high half. The last band has no comparison and starts at 1. Nil unless that's all there is to it,
    /// ending in eight bands: a comparison on another register, or followed by any other branch, would band differently.
    public static func bands(code: [UInt8]) -> [(lowest: Int, text: UInt32)]? {
        var instructions: [UInt32] = []
        for at in stride(from: 0, to: code.count - 3, by: 4) {
            instructions.append(UInt32(code[at]) | UInt32(code[at + 1]) << 8 | UInt32(code[at + 2]) << 16 | UInt32(code[at + 3]) << 24)
        }
        var bands: [(lowest: Int, text: UInt32)] = []
        var value: UInt32 = 0, lowest: Int?, low: UInt32?
        for (index, instruction) in instructions.enumerated() {
            if instruction == 0xD65F_03C0 { break }                                        // ret
            if instruction & 0x7FFF_FFE0 == 0x2A00_03E0 {                                  // mov xN, x0 / mov wN, w0
                value = instruction & 0x1F
            } else if instruction & 0xFFC0_001F == 0x7100_001F {                           // cmp wN, #value
                guard instruction >> 5 & 0x1F == value, index + 1 < instructions.count,
                      instructions[index + 1] & 0xFF00_001F == 0x5400_000B else { return nil }    // b.lt
                lowest = Int(instruction >> 10 & 0xFFF)
            } else if instruction & 0xFFE0_001F == 0x5280_0001 {                           // mov w1, #low
                low = instruction >> 5 & 0xFFFF
            } else if instruction & 0xFFE0_001F == 0x72A0_0001, let half = low {           // movk w1, #high, lsl #16
                bands.append((lowest ?? 0, half | (instruction >> 5 & 0xFFFF) << 16))
                low = nil
                if lowest == nil { break }
                lowest = nil
            }
        }
        guard bands.count == 8, bands.last?.lowest == 0, bands.dropLast().allSatisfy({ $0.lowest > 0 }) else { return nil }
        bands[7].lowest = 1
        return bands
    }

    /// FM's language file, `languages.fmf`, in FM's bundle next to the code FM runs: from `…/Contents/MacOS/game_plugin`
    /// to `…/Contents/Resources/data/game_simulation/languages.fmf`. Nil when the code isn't in a bundle's Contents.
    public static func archive(pluginPath: String) -> String? {
        let contents = URL(fileURLWithPath: pluginPath).deletingLastPathComponent().deletingLastPathComponent()
        guard contents.lastPathComponent == "Contents" else { return nil }
        return contents.appendingPathComponent("Resources/data/game_simulation/languages.fmf").path
    }

    /// A text's key in FM's language file: the set of texts FM's Mac build asks for, in the top four bits, then the text.
    public static func key(_ text: UInt32) -> UInt32 { MacLayout.Translations.ourPlatform << 28 | text }

    /// The game's language from what FM's string lookup holds: the name of its table in FM's language file (nil when it
    /// couldn't be read) and which set of texts it asks for. A name is lowercase letters, spaces, `()` and `_`, so it
    /// can't name another path. Only the set FM's Mac build asks for is read.
    public static func language(name: String?, platform: UInt32?) -> Result<String, LanguageFile.NotRead> {
        guard let name, !name.isEmpty, name.count <= 64,
              name.unicodeScalars.allSatisfy({ ("a"..."z").contains($0) || " ()_".unicodeScalars.contains($0) }) else {
            return .failure(LanguageFile.NotRead("the game's language couldn't be read"))
        }
        guard platform == MacLayout.Translations.ourPlatform else {
            return .failure(LanguageFile.NotRead("FM's string lookup uses texts FM Starship doesn't read"))
        }
        return .success(name)
    }

    /// FM's word for each value from 1 to 20, for men and women: the bands and texts from the word function's `code`,
    /// each text's forms from `language`'s table in `archive`, and the form FM shows where it's certain. A failure says
    /// which part wasn't read.
    ///
    /// FM mounts `languages.fmf` in place of the folder `languages` beside it, and it also takes language files a player
    /// adds to `languages` in its user folder, `userFolder`. Which of them wins when one has the game language's name
    /// isn't known, so then it's numbers: a folder beside the archive, or a file with the language's name in the player's.
    public static func words(code: [UInt8], language: String, archive: String,
                             userFolder: String?) -> Result<(men: [String], women: [String]), LanguageFile.NotRead> {
        guard let bands = bands(code: code), bands.map(\.lowest) == StaffAttributeWords.valueBands.map(\.lowerBound).reversed() else {
            return .failure(LanguageFile.NotRead("FM's function for the word isn't laid out as FM Starship reads it"))
        }
        let loose = URL(fileURLWithPath: archive).deletingPathExtension().path
        guard !FileManager.default.fileExists(atPath: loose) else {
            return .failure(LanguageFile.NotRead("there's a languages folder beside FM's language file, and FM might read that instead"))
        }
        if let userFolder {
            let added = URL(fileURLWithPath: userFolder).appendingPathComponent("languages")
            for kind in ["ltf", "ltc"] where FileManager.default.fileExists(atPath: added.appendingPathComponent("\(language).\(kind)").path) {
                return .failure(LanguageFile.NotRead("there's a language file of your own named \(language), and FM might read that instead"))
            }
        }
        let keys = bands.map { key($0.text) }
        let forms: [UInt32: [[UInt8]]]
        switch LanguageFile.forms(archive: archive, language: language, keys: keys) {
        case .success(let read): forms = read
        case .failure(let error): return .failure(error)
        }
        var men: [String] = [], women: [String] = []
        for value in 1...20 {
            guard let band = bands.firstIndex(where: { value >= $0.lowest }) else { break }
            let texts = (forms[keys[band]] ?? []).map { String(decoding: $0, as: UTF8.self) }
            guard let man = shown(texts, woman: false), let woman = shown(texts, woman: true) else {
                return .failure(LanguageFile.NotRead("FM's word for \(value) in \(language) isn't certain for a man and a woman"))
            }
            men.append(man)
            women.append(woman)
        }
        guard men.count == 20 else { return .failure(LanguageFile.NotRead("FM's function for the word isn't laid out as FM Starship reads it")) }
        return .success((men, women))
    }

    /// How FM shows staff attributes, from its setting and, when that's words, its words, through
    /// `StaffAttributeStyle.decide`. `words` is asked at most once, whatever it answers, so a file that can't be read
    /// costs one try a read. `failed` hears each failure, and `failure` is the last, for the log.
    public static func style(knowsWomen: Bool, asNumbers: () -> Result<Bool, PreferenceReader.NotRead>,
                             words: () -> Result<(men: [String], women: [String]), LanguageFile.NotRead>,
                             failed: (Error) -> Void) -> (style: StaffAttributeStyle, failure: String?) {
        var why: String?
        var read: Result<(men: [String], women: [String]), LanguageFile.NotRead>?
        let style = StaffAttributeStyle.decide(asNumbers: {
            switch asNumbers() {
            case .success(let numbers): return numbers
            case .failure(let error): why = error.description; failed(error); return nil
            }
        }, word: { value, woman in
            if read == nil {
                read = words()
                if case .failure(let error) = read { why = error.description; failed(error) }
            }
            guard case .success(let words) = read, words.men.indices.contains(value - 1), words.women.indices.contains(value - 1) else {
                return nil
            }
            return (woman ? words.women : words.men)[value - 1]
        }, knowsWomen: knowsWomen)
        return (style, why)
    }

    /// What FM shows of a text with these forms, for a woman or not, or nil when that isn't certain. FM marks a form with
    /// hidden tags, `[%male#1-hidden]`, `[%female#1-hidden]` or `[%person#1-hidden]`, saying whose it is and showing
    /// nothing. Certain means one of two things. Either every form shows the same, as it does when there's one, or
    /// each form is a man's or a woman's, and this person's forms all show the same. Anything else, such as a form that
    /// shows a tag or none for either, isn't certain.
    public static func shown(_ forms: [String], woman: Bool) -> String? {
        var shown: [String] = [], whose: [Bool?] = []
        for form in forms {
            guard let (text, kinds) = untagged(form), !text.isEmpty else { return nil }
            let man = kinds.contains("male"), isWoman = kinds.contains("female")
            guard !(man && isWoman) else { return nil }
            shown.append(text)
            whose.append(man ? false : isWoman ? true : nil)
        }
        guard let first = shown.first else { return nil }
        if shown.allSatisfy({ $0 == first }) { return first }
        guard whose.allSatisfy({ $0 != nil }) else { return nil }
        let theirs = zip(shown, whose).filter { $0.1 == woman }.map(\.0)
        guard let text = theirs.first, theirs.allSatisfy({ $0 == text }) else { return nil }
        return text
    }

    /// A form without its hidden tags for the first person, and the kinds they name, or nil when it has any other tag.
    static func untagged(_ form: String) -> (text: String, kinds: Set<String>)? {
        var text = "", kinds = Set<String>(), rest = Substring(form)
        while let open = rest.range(of: "[%") {
            text += rest[..<open.lowerBound]
            guard let close = rest[open.upperBound...].firstIndex(of: "]") else { return nil }
            let tag = rest[open.upperBound..<close]
            guard tag.hasSuffix("#1-hidden") else { return nil }
            let kind = String(tag.dropLast("#1-hidden".count))
            guard ["male", "female", "person"].contains(kind) else { return nil }
            kinds.insert(kind)
            rest = rest[rest.index(after: close)...]
        }
        text += rest
        guard !text.contains("[%"), !text.contains("{") else { return nil }
        return (text, kinds)
    }
}
