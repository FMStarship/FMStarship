import CZstd
import Darwin
import Foundation

/// FM's translated text, read from FM's own language archive, `languages.fmf`, read only and at run time, the way FM's
/// string lookup finds it. Nothing of the archive is kept but the texts asked for.
///
/// The archive is one of FM's .fmf files: a 26-byte header, the files, a 9-byte trailer, then a zstd table of contents.
/// Each language is a table in it, `languages/<language>.ltc`, compressed with zstd. Unpacked, a table starts with six
/// bytes of signature and, at byte 8, where its index starts, less 8. Its texts follow its name, each a byte counting its
/// forms and then each form as a 32-bit length and UTF-8. The index is a 32-bit count, then that many pairs of 32-bit key
/// and offset, the text being 8 bytes past its offset. Only the parts asked for are kept: the table is unpacked as it's
/// read, twice, once for the index and once for the texts.
public enum LanguageFile {
    public struct NotRead: Error, CustomStringConvertible, Equatable {
        public let description: String
        init(_ description: String) { self.description = description }
    }

    static let headerSize = 26
    static let trailerSize = 9
    static let tableSignature: [UInt8] = [3, 1] + Array("ctl.".utf8)
    /// More than any of FM's texts here needs, so a damaged table can't make one read run on.
    static let longestText = 16 << 10

    /// The forms of each text `keys` names, in `language`'s table in the archive at `archive`. Every key must be there.
    /// Answers, failures too, are kept for as long as the archive is the same file, so a read of the save doesn't read it again.
    public static func forms(archive: String, language: String, keys: [UInt32]) -> Result<[UInt32: [[UInt8]]], NotRead> {
        var info = stat()
        guard stat(archive, &info) == 0 else { return .failure(NotRead("FM's language file isn't where FM keeps it")) }
        let cacheKey = "\(archive)|\(info.st_size)|\(info.st_mtimespec.tv_sec).\(info.st_mtimespec.tv_nsec)|\(language)|\(keys)"
        if let kept = cache.withLock({ $0[cacheKey] }) { return kept }
        let result = read(archive: archive, language: language, keys: keys)
        cache.withLock { $0[cacheKey] = result }
        return result
    }

    /// Failures too: the same file gives the same answer, so a file that can't be read is read once a build.
    private static let cache = Locked<[String: Result<[UInt32: [[UInt8]]], NotRead>]>([:])

    static func read(archive: String, language: String, keys: [UInt32]) -> Result<[UInt32: [[UInt8]]], NotRead> {
        let file = open(archive, O_RDONLY)
        guard file >= 0 else { return .failure(NotRead("FM's language file couldn't be opened")) }
        defer { close(file) }
        do {
            let table = try locate(file, path: "languages/\(language).ltc")
            return .success(try texts(file, table, keys: keys))
        } catch let error as NotRead {
            return .failure(error)
        } catch {
            return .failure(NotRead("FM's language file couldn't be read: \(error)"))
        }
    }

    /// Where the table at `path` sits in the archive: its first byte and its packed size.
    static func locate(_ file: Int32, path: String) throws -> (start: Int, size: Int) {
        var info = stat()
        guard fstat(file, &info) == 0 else { throw NotRead("FM's language file couldn't be read") }
        let length = Int(info.st_size)
        let header = try bytes(file, at: 0, count: headerSize)
        guard header.count == headerSize, header[2..<6].elementsEqual("fmf.".utf8) else {
            throw NotRead("FM's language file isn't laid out as FM Starship reads it")
        }
        let end = Int(truncatingIfNeeded: header.le(UInt64.self, at: 9) &+ 9)
        guard end > headerSize, end <= length - trailerSize, length - (end + trailerSize) <= 16 << 20,
              try bytes(file, at: end + 2, count: 4).elementsEqual("fmf.".utf8) else {
            throw NotRead("FM's language file isn't laid out as FM Starship reads it")
        }
        var contents = Cursor(try unpack(try bytes(file, at: end + trailerSize, count: length - end - trailerSize), most: 64 << 20))
        var files: [String: (offset: Int, size: Int)] = [:]
        try walk(&contents, path: "", depth: 0, into: &files)
        guard let table = files[path] else { throw NotRead("FM's language file has no table for the game's language") }
        guard table.offset >= 0, table.size > 0, table.offset <= end - headerSize, table.size <= end - headerSize - table.offset else {
            throw NotRead("FM's language file isn't laid out as FM Starship reads it")
        }
        return (headerSize + table.offset, table.size)
    }

    private static func walk(_ contents: inout Cursor, path: String, depth: Int, into files: inout [String: (offset: Int, size: Int)]) throws {
        guard depth < 64 else { throw NotRead("FM's language file isn't laid out as FM Starship reads it") }
        let folder = path + (try contents.text()) + "/"
        for _ in 0..<(try contents.u32()) {
            let name = try contents.text(), ext = try contents.text()
            let offset = try contents.u64(), size = try contents.u64()
            for _ in 0..<3 { _ = try contents.u64() }
            files[folder + name + ext] = (Int(truncatingIfNeeded: offset), Int(truncatingIfNeeded: size))
        }
        for _ in 0..<(try contents.u32()) { try walk(&contents, path: folder, depth: depth + 1, into: &files) }
    }

    /// The forms of each of `keys` in the table at `table`.
    static func texts(_ file: Int32, _ table: (start: Int, size: Int), keys: [UInt32]) throws -> [UInt32: [[UInt8]]] {
        let broken = NotRead("FM's table for the game's language isn't laid out as FM Starship reads it")
        // First the start, for where the index is, then the index, which is near the table's end, then the texts.
        var head = Wanted([0..<16])
        try unpack(file, table, into: &head)
        guard head.done, head.parts[0].starts(with: tableSignature) else { throw broken }
        let index = Int(head.parts[0].le(UInt32.self, at: 8)) + 8
        // The index's count isn't known until it's read, so this keeps all an index can be and what the table has of it.
        let mostEntries = 1 << 22
        var indexed = Wanted([index..<index + 4 + 8 * mostEntries])
        try unpack(file, table, into: &indexed, partial: true)
        let pairs = indexed.parts[0]
        guard pairs.count >= 4 else { throw broken }
        let entries = Int(pairs.le(UInt32.self, at: 0))
        guard entries <= mostEntries, pairs.count >= 4 + 8 * entries else { throw broken }
        let wanted = Set(keys)
        var offsets: [UInt32: Int] = [:]
        for entry in 0..<entries {
            let key = pairs.le(UInt32.self, at: 4 + 8 * entry)
            guard wanted.contains(key) else { continue }
            guard offsets[key] == nil else { throw broken }
            offsets[key] = Int(pairs.le(UInt32.self, at: 4 + 8 * entry + 4)) + 8
        }
        if let missing = keys.first(where: { offsets[$0] == nil }) {
            throw NotRead(String(format: "FM's table for the game's language has no text 0x%08x", missing))
        }
        var texts = Wanted(keys.map { offsets[$0, default: 0]..<offsets[$0, default: 0] + longestText })
        try unpack(file, table, into: &texts, partial: true)
        var forms: [UInt32: [[UInt8]]] = [:]
        for (key, bytes) in zip(keys, texts.parts) {
            guard let parsed = parse(bytes) else { throw broken }
            forms[key] = parsed
        }
        return forms
    }

    /// A text's forms, from the bytes starting at it, nil unless they're whole and UTF-8.
    static func parse(_ bytes: [UInt8]) -> [[UInt8]]? {
        guard let count = bytes.first, (1...32).contains(count) else { return nil }
        var at = 1, forms: [[UInt8]] = []
        for _ in 0..<count {
            guard at + 4 <= bytes.count else { return nil }
            let length = Int(bytes.le(UInt32.self, at: at))
            at += 4
            guard length <= bytes.count - at else { return nil }
            let form = Array(bytes[at..<at + length])
            guard String(bytes: form, encoding: .utf8) != nil else { return nil }
            forms.append(form)
            at += length
        }
        return forms
    }

    /// Byte ranges of an unpacked table to keep as it streams past.
    struct Wanted {
        let ranges: [Range<Int>]
        var parts: [[UInt8]]
        init(_ ranges: [Range<Int>]) {
            self.ranges = ranges
            parts = ranges.map { _ in [] }
        }
        var done: Bool { zip(ranges, parts).allSatisfy { $0.count == $1.count } }
        var last: Int { ranges.map(\.upperBound).max() ?? 0 }

        mutating func take(_ chunk: UnsafeRawBufferPointer, at position: Int) {
            let chunkRange = position..<position + chunk.count
            for (index, range) in ranges.enumerated() {
                let overlap = range.clamped(to: chunkRange)
                guard !overlap.isEmpty, range.lowerBound + parts[index].count == overlap.lowerBound else { continue }
                parts[index] += chunk[(overlap.lowerBound - position)..<(overlap.upperBound - position)]
            }
        }
    }

    /// Unpacks the table as it reads it, keeping `wanted`, and stops once it has all of it. With `partial`, a range the
    /// table ends inside keeps what there was.
    static func unpack(_ file: Int32, _ table: (start: Int, size: Int), into wanted: inout Wanted, partial: Bool = false) throws {
        guard let stream = ZSTD_createDStream() else { throw NotRead("FM's language file couldn't be read: out of memory") }
        defer { ZSTD_freeDStream(stream) }
        ZSTD_initDStream(stream)
        // FM's archive is packed with a window well under this; a damaged one can't ask for more memory than it.
        ZSTD_DCtx_setParameter(stream, ZSTD_d_windowLogMax, 24)
        let inSize = 1 << 20
        var input = [UInt8](repeating: 0, count: inSize)
        var output = [UInt8](repeating: 0, count: ZSTD_DStreamOutSize())
        var read = 0, position = 0
        reading: while read < table.size {
            let count = min(inSize, table.size - read)
            let got = input.withUnsafeMutableBytes { pread(file, $0.baseAddress, count, off_t(table.start + read)) }
            guard got == count else { throw NotRead("FM's language file couldn't be read") }
            read += count
            var inBuffer = ZSTD_inBuffer(src: nil, size: count, pos: 0)
            var filled = 0
            repeat {
                filled = try input.withUnsafeBytes { source in
                    inBuffer.src = source.baseAddress
                    return try output.withUnsafeMutableBytes { target -> Int in
                        var outBuffer = ZSTD_outBuffer(dst: target.baseAddress, size: target.count, pos: 0)
                        let status = ZSTD_decompressStream(stream, &outBuffer, &inBuffer)
                        if ZSTD_isError(status) != 0 { throw NotRead("FM's language file couldn't be unpacked") }
                        wanted.take(UnsafeRawBufferPointer(rebasing: target[..<outBuffer.pos]), at: position)
                        return outBuffer.pos
                    }
                }
                position += filled
                if position >= wanted.last { break reading }
                guard position <= 1 << 30 else { throw NotRead("FM's language file couldn't be unpacked") }
            } while inBuffer.pos < inBuffer.size || filled == output.count
        }
        guard wanted.done || partial && !wanted.parts.contains(where: \.isEmpty) else {
            throw NotRead("FM's table for the game's language isn't laid out as FM Starship reads it")
        }
    }

    /// The whole of one small zstd stream, such as the archive's table of contents, up to `most` bytes.
    static func unpack(_ input: [UInt8], most: Int) throws -> [UInt8] {
        guard let stream = ZSTD_createDStream() else { throw NotRead("FM's language file couldn't be read: out of memory") }
        defer { ZSTD_freeDStream(stream) }
        ZSTD_initDStream(stream)
        // FM's archive is packed with a window well under this; a damaged one can't ask for more memory than it.
        ZSTD_DCtx_setParameter(stream, ZSTD_d_windowLogMax, 24)
        var result: [UInt8] = [], output = [UInt8](repeating: 0, count: ZSTD_DStreamOutSize()), last = 0, filled = 0
        try input.withUnsafeBytes { source in
            var inBuffer = ZSTD_inBuffer(src: source.baseAddress, size: source.count, pos: 0)
            repeat {
                filled = try output.withUnsafeMutableBytes { target -> Int in
                    var outBuffer = ZSTD_outBuffer(dst: target.baseAddress, size: target.count, pos: 0)
                    last = ZSTD_decompressStream(stream, &outBuffer, &inBuffer)
                    if ZSTD_isError(last) != 0 { throw NotRead("FM's language file couldn't be unpacked") }
                    return outBuffer.pos
                }
                result += output[..<filled]
                guard result.count <= most else { throw NotRead("FM's language file couldn't be unpacked") }
            } while inBuffer.pos < inBuffer.size || (last != 0 && filled == output.count)
        }
        guard last == 0 else { throw NotRead("FM's language file couldn't be unpacked") }
        return result
    }

    private static func bytes(_ file: Int32, at offset: Int, count: Int) throws -> [UInt8] {
        guard offset >= 0, count >= 0 else { throw NotRead("FM's language file couldn't be read") }
        var result = [UInt8](repeating: 0, count: count)
        let got = result.withUnsafeMutableBytes { pread(file, $0.baseAddress, count, off_t(offset)) }
        guard got == count else { throw NotRead("FM's language file couldn't be read") }
        return result
    }

    /// Reads the table of contents, which can't run past its end.
    struct Cursor {
        let bytes: [UInt8]
        var at = 0
        init(_ bytes: [UInt8]) { self.bytes = bytes }

        mutating func u32() throws -> UInt32 {
            guard at + 4 <= bytes.count else { throw NotRead("FM's language file isn't laid out as FM Starship reads it") }
            defer { at += 4 }
            return bytes.le(UInt32.self, at: at)
        }

        mutating func u64() throws -> UInt64 {
            guard at + 8 <= bytes.count else { throw NotRead("FM's language file isn't laid out as FM Starship reads it") }
            defer { at += 8 }
            return bytes.le(UInt64.self, at: at)
        }

        mutating func text() throws -> String {
            let length = Int(try u32())
            guard length <= bytes.count - at else { throw NotRead("FM's language file isn't laid out as FM Starship reads it") }
            defer { at += length }
            return String(decoding: bytes[at..<at + length], as: UTF8.self)
        }
    }
}

/// A value behind a lock.
private final class Locked<Value>: @unchecked Sendable {
    private var value: Value
    private let lock = NSLock()
    init(_ value: Value) { self.value = value }
    func withLock<T>(_ body: (inout Value) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }
}

fileprivate extension Array where Element == UInt8 {
    /// A little-endian value at `offset`, which the caller has checked is in range.
    func le<T: FixedWidthInteger>(_: T.Type, at offset: Int) -> T {
        var value: T = 0
        for index in (0..<MemoryLayout<T>.size).reversed() { value = value << 8 | T(self[offset + index]) }
        return value
    }
}
