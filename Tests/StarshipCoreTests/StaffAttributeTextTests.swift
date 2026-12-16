@testable import StarshipCore
import XCTest

/// `StaffAttributeText` reads a word function's bands from its code and picks the form FM shows only where it's certain.
/// The code is assembled here from made-up text numbers, and the forms are made up.
final class StaffAttributeTextTests: XCTestCase {
    private static func cmp(_ value: Int) -> UInt32 { 0x7100_013F | UInt32(value) << 10 }       // cmp w9, #value
    private static func mov(_ low: UInt32) -> UInt32 { 0x5280_0001 | (low & 0xFFFF) << 5 }       // mov w1, #low
    private static func movk(_ high: UInt32) -> UInt32 { 0x72A0_0001 | (high & 0xFFFF) << 5 }    // movk w1, #high, lsl #16
    private static let other: UInt32 = 0x9100_03E8                                               // mov x8, sp
    private static let ret: UInt32 = 0xD65F_03C0

    private static let bLt: UInt32 = 0x5400_00CB

    /// A word function as `bands` reads them: the value moved from x0 to x9, each band compared with it and branched past
    /// when lower, then its text named, the last with no comparison.
    static func code(_ bands: [(lowest: Int?, text: UInt32)], after: [UInt32] = [ret], value: UInt32 = 0xAA00_03E9,
                     compare: (Int) -> UInt32 = cmp, branch: UInt32 = bLt) -> [UInt8] {
        var instructions: [UInt32] = [value, 0x5280_1FE8]                                         // mov x9, x0; mov w8, #0xff
        for band in bands {
            if let lowest = band.lowest { instructions += [compare(lowest), branch] }
            instructions += [other, mov(band.text), movk(band.text >> 16), 0x9400_0000, 0x1400_0000]
        }
        return (instructions + after).flatMap { withUnsafeBytes(of: $0.littleEndian) { Array($0) } }
    }

    static let madeUp: [(lowest: Int?, text: UInt32)] =
        [(20, 0x5_0101), (18, 0x5_0102), (15, 0x5_0103), (12, 0x5_0104), (10, 0x5_0105), (7, 0x5_0106), (4, 0x5_0107), (nil, 0x5_0108)]

    func testTheBandsAndTextsFromTheCode() throws {
        let bands = try XCTUnwrap(StaffAttributeText.bands(code: Self.code(Self.madeUp)))
        XCTAssertEqual(bands.map(\.lowest), [20, 18, 15, 12, 10, 7, 4, 1])
        XCTAssertEqual(bands.map(\.text), Self.madeUp.map(\.text))
        XCTAssertEqual(bands.map(\.lowest), StaffAttributeWords.valueBands.map(\.lowerBound).reversed(), "FM's bands, as the engine checks")
    }

    func testNoBandsFromCodeLaidOutOtherwise() {
        XCTAssertNil(StaffAttributeText.bands(code: Self.code(Array(Self.madeUp.dropFirst()))), "seven bands")
        XCTAssertNil(StaffAttributeText.bands(code: Self.code(Self.madeUp.dropLast() + [(1, 0x5_0108)])), "no last band without a comparison")
        XCTAssertNil(StaffAttributeText.bands(code: [UInt8](repeating: 0, count: 64)))
        XCTAssertNil(StaffAttributeText.bands(code: []))
    }

    func testNoBandsUnlessEachIsALowerBoundOnTheValue() {
        XCTAssertNotNil(StaffAttributeText.bands(code: Self.code(Self.madeUp, value: 0x2A00_03E9)), "mov w9, w0")
        XCTAssertNotNil(StaffAttributeText.bands(code: Self.code(Self.madeUp, value: 0xD503_201F,
                                                                  compare: { 0x7100_001F | UInt32($0) << 10 })), "w0 itself")
        XCTAssertNil(StaffAttributeText.bands(code: Self.code(Self.madeUp, branch: 0x5400_00CD)), "b.le: a band one higher")
        XCTAssertNil(StaffAttributeText.bands(code: Self.code(Self.madeUp, branch: 0x5400_00CA)), "b.ge: the other way round")
        XCTAssertNil(StaffAttributeText.bands(code: Self.code(Self.madeUp, branch: 0x5400_00C3)), "b.lo: unsigned")
        XCTAssertNil(StaffAttributeText.bands(code: Self.code(Self.madeUp, branch: Self.other)), "no branch after it")
        XCTAssertNil(StaffAttributeText.bands(code: Self.code(Self.madeUp, compare: { 0x7100_015F | UInt32($0) << 10 })),
                     "a comparison on w10, not the value")
        XCTAssertNil(StaffAttributeText.bands(code: Self.code(Self.madeUp, value: 0xD503_201F)), "w9 never given the value")
    }

    func testOneFormOrFormsThatShowTheSame() {
        XCTAssertEqual(StaffAttributeText.shown(["Uno[%male#1-hidden]"], woman: false), "Uno")
        XCTAssertEqual(StaffAttributeText.shown(["Uno[%male#1-hidden]"], woman: true), "Uno", "the one form there is")
        XCTAssertEqual(StaffAttributeText.shown(["Uno[%person#1-hidden]"], woman: true), "Uno")
        XCTAssertEqual(StaffAttributeText.shown(["Uno"], woman: true), "Uno")
        XCTAssertEqual(StaffAttributeText.shown(["Uno[%male#1-hidden]", "Uno"], woman: true), "Uno")
    }

    func testAMansAndAWomansForms() {
        let forms = ["Dós[%female#1-hidden]", "Dos[%male#1-hidden]"]
        XCTAssertEqual(StaffAttributeText.shown(forms, woman: false), "Dos")
        XCTAssertEqual(StaffAttributeText.shown(forms, woman: true), "Dós")
        XCTAssertEqual(StaffAttributeText.shown(forms.reversed(), woman: true), "Dós", "the tags decide, not the order")
    }

    func testNothingThatIsntCertain() {
        XCTAssertNil(StaffAttributeText.shown(["Dos[%male#1-hidden]", "Dós"], woman: true), "a form that's no one's")
        XCTAssertNil(StaffAttributeText.shown(["Dos[%male#1-hidden]", "Dós[%male#1-hidden]"], woman: false), "two of a man's that differ")
        XCTAssertNil(StaffAttributeText.shown(["Dos[%male#1-hidden]", "Dós[%male#1-hidden]"], woman: true), "none of a woman's")
        XCTAssertNil(StaffAttributeText.shown(["Dos[%male#1]"], woman: false), "a tag FM shows")
        XCTAssertNil(StaffAttributeText.shown(["Dos[%male#2-hidden]"], woman: false), "another person's tag")
        XCTAssertNil(StaffAttributeText.shown(["Dos[%club#1-hidden]"], woman: false))
        XCTAssertNil(StaffAttributeText.shown(["{upper}dos"], woman: false))
        XCTAssertNil(StaffAttributeText.shown(["Dos[%male#1-hidden][%female#1-hidden]"], woman: false), "both")
        XCTAssertNil(StaffAttributeText.shown(["Dos[%male#1-hidden"], woman: false), "unclosed")
        XCTAssertNil(StaffAttributeText.shown(["[%male#1-hidden]"], woman: false), "nothing shown")
        XCTAssertNil(StaffAttributeText.shown([], woman: false))
    }
}
