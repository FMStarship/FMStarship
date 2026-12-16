import Foundation

/// One of FM's yes/no preferences, read from FM's memory the way FM's own getter looks it up, without running FM's code.
/// Where FM's getter goes to FM's preferences folder, this reads the one file FM would, read only, from the folder FM
/// holds in memory.
public enum PreferenceReader {
    /// Where FM keeps what the lookup needs: absolute addresses of FM's globals.
    public struct Globals {
        /// Holds FM's preferences object.
        public let preferences: Int64
        /// Holds the preference's key.
        public let key: Int64
        /// The category FM's getter asks in.
        public let category: Int64
        /// Holds FM's preference scope, whose category says whether the layers in memory apply.
        public let scope: Int64
        /// Holds the class FM's yes/no values share; their vtable is `MacLayout.Preferences.boolVtable` into it.
        public let bool: Int64
        /// The vtable of FM's store for its preferences folder.
        public let store: Int64

        public init(preferences: Int64, key: Int64, category: Int64, scope: Int64, bool: Int64, store: Int64) {
            self.preferences = preferences
            self.key = key
            self.category = category
            self.scope = scope
            self.bool = bool
            self.store = store
        }
    }

    public struct NotRead: Error, CustomStringConvertible, Equatable {
        public let description: String
        init(_ description: String) { self.description = description }
    }

    /// `otherwise` is the getter's own default, for when FM has the preference nowhere.
    /// `allowedFolder` is the only folder FM's preferences folder may be in for it to be read.
    public static func yesNo(in game: GameProcess, _ globals: Globals, otherwise: Bool,
                             allowedFolder: String = allowedFolder) -> Result<Bool, NotRead> {
        typealias P = MacLayout.Preferences
        let preferences = game.readPointer(globals.preferences), key = game.readPointer(globals.key)
        let category = game.readPointer(globals.category)
        guard preferences != 0, key != 0, category != 0 else { return .failure(NotRead("FM's preferences aren't set up")) }
        guard var code = u32(game, key &+ Int64(P.keyCode)) else { return .failure(NotRead("the preference's key couldn't be read")) }
        if code == P.null, let fallback = u32(game, key &+ Int64(P.keyCodeIfNull)) { code = fallback }

        let changing = (game.readPointer(preferences &+ Int64(P.changing)), game.readPointer(preferences &+ Int64(P.changing) &+ 8))
        guard plausible(changing.0, changing.1, most: 0x8000) else { return .failure(NotRead("FM's preferences couldn't be read")) }
        if stride(from: changing.0, to: changing.1, by: 8).contains(where: { game.readPointer($0) == key }) {
            return .failure(NotRead("FM was changing the preference"))
        }

        // FM's order: the category's own entries, then while its scope is this category, three layers in turn.
        var places: [(begin: Int64, end: Int64)] = []
        if let node = node(game, root: game.readPointer(preferences &+ Int64(P.categories)), category: category) {
            places.append((game.readPointer(node &+ Int64(P.nodeEntries)), game.readPointer(node &+ Int64(P.nodeEntries) &+ 8)))
        }
        let scope = game.readPointer(globals.scope)
        let scoped = scope != 0 && game.readPointer(scope &+ Int64(P.scopeCategory)) == category
        if scoped {
            places += P.layers.map { (game.readPointer(preferences &+ Int64($0)), game.readPointer(preferences &+ Int64($0) &+ 8)) }
        }
        let boolVtable = game.readPointer(globals.bool) &+ Int64(P.boolVtable)
        func look(_ places: [(begin: Int64, end: Int64)]) -> Result<Bool, NotRead>? {
            for place in places {
                guard plausible(place.begin, place.end, most: 0x10000) else { return .failure(NotRead("FM's preferences couldn't be read")) }
                for entry in stride(from: place.begin, to: place.end, by: P.entrySize) where u32(game, entry) == code {
                    let value = game.readPointer(entry &+ Int64(P.entryValue))
                    // FM stops at the first entry with the code, and with no value there goes on to the next place.
                    guard value != 0 else { break }
                    guard game.readPointer(value) == boolVtable, let byte = game.read(value &+ Int64(P.boolValue), count: 1)?.first, byte <= 1 else {
                        return .failure(NotRead("the preference's value isn't a yes or no"))
                    }
                    return .success(byte == 1)
                }
            }
            return nil
        }
        if let found = look(places) { return found }
        // Next FM reads its preferences folder, when it's set to.
        guard let flags = game.read(preferences &+ Int64(P.flags), count: 1)?.first else { return .failure(NotRead("FM's preferences couldn't be read")) }
        if flags & 1 != 0, let found = fromFolder(game, globals, preferences: preferences, key: key, category: category,
                                                  allowedFolder: allowedFolder) { return found }
        let defaults = scoped ? look([(game.readPointer(preferences &+ Int64(P.defaults)), game.readPointer(preferences &+ Int64(P.defaults) &+ 8))]) : nil
        return defaults ?? .success(otherwise)
    }

    /// The preference from the file FM would read in its preferences folder, nil when there's no such file. FM keeps the
    /// value as a record holding one `boolean` with the id `value`. Anything else, such as a file FM might read in its
    /// place, means the answer isn't certain.
    static func fromFolder(_ game: GameProcess, _ globals: Globals, preferences: Int64, key: Int64, category: Int64,
                           allowedFolder: String) -> Result<Bool, NotRead>? {
        typealias P = MacLayout.Preferences
        let unsure = NotRead("FM would read the preference from its preferences folder, which FM Starship couldn't find for certain")
        let store = game.readPointer(preferences &+ Int64(P.store))
        guard store != 0, game.readPointer(store) == globals.store,
              let folder = text(game, game.readPointer(game.readPointer(store &+ Int64(P.storeFolder)) &+ Int64(P.folderPath))),
              let name = text(game, game.readPointer(key)), !name.isEmpty, !name.contains("/"), !name.hasPrefix(".") else {
            return .failure(unsure)
        }
        // A category with a name would be a folder of its own, which this doesn't follow.
        let categoryName = game.readPointer(category)
        guard categoryName == 0 || text(game, categoryName) == "" else { return .failure(unsure) }
        guard folder.hasPrefix("/"), folder.hasSuffix("/") else { return .failure(unsure) }
        // Only in Sports Interactive's own folder: anywhere else may be one macOS asks about before FM may look in it. By
        // its path first, so nothing outside is looked at, then where links in it lead.
        let url = URL(fileURLWithPath: folder)
        guard (url.standardizedFileURL.path + "/").hasPrefix(allowedFolder),
              (url.resolvingSymlinksInPath().path + "/").hasPrefix(URL(fileURLWithPath: allowedFolder).resolvingSymlinksInPath().path + "/") else {
            return .failure(NotRead("FM would read the preference from a folder outside Sports Interactive's, which FM Starship doesn't look in"))
        }
        if FileManager.default.fileExists(atPath: folder + name + ".json") { return .failure(unsure) }
        let path = folder + name + ".xml"
        var info = stat()
        guard stat(path, &info) == 0 else { return nil }
        guard info.st_size <= 1 << 16, let data = FileManager.default.contents(atPath: path) else {
            return .failure(NotRead("the preference's file couldn't be read"))
        }
        guard let value = YesNoFile.value(data) else { return .failure(NotRead("the preference's file isn't a yes or no")) }
        return .success(value)
    }

    /// Sports Interactive's folder in Application Support, the only one a preference is read in, as
    /// `ShortlistFile.fmFolderRoots` keeps to for shortlists inside FM.
    public static var allowedFolder: String {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Sports Interactive").standardizedFileURL.path + "/"
    }

    /// FM's text at `pointer`: a 32-bit length, then UTF-8. Nil when it can't be read or is longer than `most`.
    package static func text(_ game: GameProcess, _ pointer: Int64, most: Int = 4096) -> String? {
        guard pointer != 0 else { return nil }
        var length: UInt32 = 0
        guard game.read(pointer, into: &length, count: 4), Int(length) <= most else { return nil }
        guard length > 0 else { return "" }
        guard let bytes = game.read(pointer &+ 4, count: Int(length)) else { return nil }
        return String(bytes: bytes, encoding: .utf8)
    }

    /// The node of FM's category map for `category`: a binary tree ordered by the category's address.
    private static func node(_ game: GameProcess, root: Int64, category: Int64) -> Int64? {
        typealias P = MacLayout.Preferences
        var node = root
        for _ in 0..<64 where node != 0 {
            let key = game.readPointer(node &+ Int64(P.nodeKey))
            if key == category { return node }
            node = game.readPointer(node &+ Int64(category < key ? P.nodeLeft : P.nodeRight))
        }
        return nil
    }

    /// A (begin, end) of user-space addresses, so stepping through it can't overflow, and no longer than `most` bytes.
    private static func plausible(_ begin: Int64, _ end: Int64, most: Int64) -> Bool {
        begin >= 0 && end >= begin && end < 1 << 47 && end - begin <= most
    }

    private static func u32(_ game: GameProcess, _ address: Int64) -> UInt32? {
        var value: UInt32 = 0
        return game.read(address, into: &value, count: 4) ? value : nil
    }
}

/// FM's file for one preference: `<record><boolean id="value" value="true"/></record>`.
enum YesNoFile {
    static func value(_ data: Data) -> Bool? {
        let parser = XMLParser(data: data)
        let reading = Reading()
        parser.delegate = reading
        guard parser.parse(), reading.depth == 0, reading.elements == ["record", "boolean"] else { return nil }
        return reading.value
    }

    private final class Reading: NSObject, XMLParserDelegate {
        var elements: [String] = [], depth = 0, value: Bool?

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                    attributes: [String: String] = [:]) {
            elements.append(name)
            depth += 1
            if name == "boolean", depth == 2, attributes["id"] == "value" {
                value = ["true": true, "false": false][attributes["value"] ?? ""]
            } else if name != "record" || depth != 1 {
                parser.abortParsing()
            }
        }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            depth -= 1
        }
    }
}
