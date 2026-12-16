import Foundation

/// FM's words for a member of staff's attributes, in the game's language: its word for each value from 1 to 20, as FM
/// words it for a man and for a woman, since some languages word them apart. The bands and the texts come from FM's own
/// function for the word, and the words from FM's language file, as `StaffAttributeText` reads them, so they're FM's.
public struct StaffAttributeWords: Equatable, Sendable {
    public let men: [String]
    public let women: [String]

    /// The values that share a word, as FM's function for the word bands them.
    public static let valueBands: [ClosedRange<Int>] = [1...3, 4...6, 7...9, 10...11, 12...14, 15...17, 18...19, 20...20]

    /// Nil unless there's a word, not empty, for each of the 20 values in both, and the words keep to FM's bands: one
    /// word all through a band, and another in the next. Anything else isn't FM's words, whatever it is.
    public init?(men: [String], women: [String]) {
        guard men.count == 20, women.count == 20, !(men + women).contains(where: \.isEmpty),
              Self.keepsToBands(men), Self.keepsToBands(women) else { return nil }
        self.men = men
        self.women = women
    }

    static func keepsToBands(_ words: [String]) -> Bool {
        valueBands.indices.allSatisfy { index in
            let band = valueBands[index], word = words[band.lowerBound - 1]
            return band.allSatisfy { words[$0 - 1] == word } && (index == 0 || words[band.lowerBound - 2] != word)
        }
    }

    /// Whether FM words a woman's attributes differently from a man's in the game's language.
    public var differForWomen: Bool { men != women }

    /// FM's word for a value, nil for one outside 1 to 20.
    public func word(_ value: Int, woman: Bool) -> String? {
        guard (1...20).contains(value) else { return nil }
        return (woman ? women : men)[value - 1]
    }

    /// The words with the values each stands for, lowest first, as "1-3 word, 4-6 word, ..., 20 word", with the
    /// woman's word after the man's where they differ, as "1-3 word (for a woman: word)".
    public var bands: String {
        Self.valueBands.map { band in
            let man = men[band.lowerBound - 1], woman = women[band.lowerBound - 1]
            let values = band.count == 1 ? "\(band.lowerBound)" : "\(band.lowerBound)-\(band.upperBound)"
            return values + " " + man + (woman == man ? "" : " (for a woman: \(woman))")
        }.joined(separator: ", ")
    }
}

/// How FM shows a member of staff's attributes. FM27 showed them as words until 27.2.0 added the preference
/// `display_non_player_attributes_as_numbers`, which shows them as numbers instead. FM Starship shows them the same
/// way, while ranking, scores, filters and sorting still go by the numbers.
public enum StaffAttributeStyle: Equatable, Sendable {
    /// FM's setting is numbers.
    case numbers
    /// FM's setting is words, and these are FM's.
    case words(StaffAttributeWords)
    /// FM's setting or its words weren't read, so numbers: why, for Help > Compatibility.
    case notRead(String)

    public static let snapshot = StaffAttributeStyle.notRead("Not read: a snapshot has no game behind it")

    /// Whether FM's setting was read, words or numbers.
    public var isRead: Bool {
        if case .notRead = self { return false }
        return true
    }

    /// What Help > Compatibility and the MCP's `game_status` say about it. With words, FM's words with the values each
    /// stands for, a woman's too where it differs.
    public var note: String {
        switch self {
        case .numbers: return "Numbers, as FM is set to show them"
        case .words(let words): return "FM's words, as FM is set to show them: " + words.bands
        case .notRead(let why): return why + ", so numbers"
        }
    }

    /// A value as FM shows it: its word, or the number.
    public func text(_ value: Int, woman: Bool) -> String {
        if case .words(let words) = self, let word = words.word(value, woman: woman) { return word }
        return "\(value)"
    }

    /// Whether `name` is one FM words: the attributes FM shows for staff. FM shows no hidden ones, which stay numbers.
    public static func worded(_ name: String) -> Bool { Names.staffVisible.contains(name) }

    /// One of a member of staff's attributes as FM shows it.
    public func text(_ staff: Staff, _ name: String) -> String {
        Self.worded(name) ? text(staff.a(name), woman: staff.isWoman) : "\(staff.a(name))"
    }

    /// How FM shows staff attributes, from FM's answers: `asNumbers` is its setting, `word` its word for a value, for a
    /// woman or not, each nil when FM's function didn't answer. `knowsWomen` is whether the read could tell who's a
    /// woman: where it couldn't and FM words a woman's attributes differently, a word would be a guess, so numbers.
    public static func decide(asNumbers: () -> Bool?, word: (_ value: Int, _ woman: Bool) -> String?, knowsWomen: Bool) -> StaffAttributeStyle {
        guard let numbers = asNumbers() else { return .notRead("FM's setting for staff attributes couldn't be read") }
        if numbers { return .numbers }
        var men: [String] = [], women: [String] = []
        for value in 1...20 {
            guard let man = word(value, false), let woman = word(value, true), !man.isEmpty, !woman.isEmpty else {
                return .notRead("FM's words for staff attributes couldn't be read")
            }
            men.append(man)
            women.append(woman)
        }
        guard let words = StaffAttributeWords(men: men, women: women) else {
            return .notRead("FM's words for staff attributes didn't keep to FM's bands")
        }
        guard knowsWomen || !words.differForWomen else {
            return .notRead("FM words a woman's staff attributes differently, and this read couldn't tell who's a woman")
        }
        return .words(words)
    }
}
