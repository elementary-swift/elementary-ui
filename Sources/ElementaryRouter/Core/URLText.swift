#if ExperimentalRouter

import BasicContainers

enum ASCII {
    static let slash = UInt8(ascii: "/")
    static let question = UInt8(ascii: "?")
    static let hash = UInt8(ascii: "#")
    static let ampersand = UInt8(ascii: "&")
    static let equals = UInt8(ascii: "=")
    static let percent = UInt8(ascii: "%")
    static let plus = UInt8(ascii: "+")
    static let space = UInt8(ascii: " ")
    static let colon = UInt8(ascii: ":")
}

func utf8Equal(_ lhs: Span<UInt8>, _ rhs: Span<UInt8>) -> Bool {
    guard lhs.count == rhs.count else { return false }
    for i in lhs.indices where lhs[i] != rhs[i] {
        return false
    }
    return true
}

/// Calls `body` with the percent-decoded text (and `+` as space in query values), or `nil` if the result is not
/// valid UTF-8. Only copies if there is something to decode.
func withDecodedText<Result>(_ raw: Span<UInt8>, plusAsSpace: Bool, _ body: (UTF8Span?) -> Result) -> Result {
    var needsDecoding = false
    for i in raw.indices where raw[i] == ASCII.percent || (plusAsSpace && raw[i] == ASCII.plus) {
        needsDecoding = true
        break
    }
    guard needsDecoding else { return body(try? UTF8Span(validating: raw)) }

    var decoded = UniqueArray<UInt8>(minimumCapacity: raw.count)
    var i = 0
    while i < raw.count {
        let byte = raw[i]
        if byte == ASCII.percent, i + 2 < raw.count, let high = hexValue(raw[i + 1]), let low = hexValue(raw[i + 2]) {
            decoded.append(high << 4 | low)
            i += 3
        } else {
            decoded.append(plusAsSpace && byte == ASCII.plus ? ASCII.space : byte)
            i += 1
        }
    }
    return body(try? UTF8Span(validating: decoded.span))
}

/// The decoded text, or the raw text if decoding does not produce valid UTF-8.
func decodedString(_ raw: Span<UInt8>, plusAsSpace: Bool) -> String {
    let decoded: String? = withDecodedText(raw, plusAsSpace: plusAsSpace) { text in
        guard let text else { return nil }
        return String(copying: text)
    }
    return decoded ?? string(raw)
}

func firstByte(_ text: String) -> UInt8? {
    let span = text.utf8Span.span
    return span.isEmpty ? nil : span[0]
}

func string(_ bytes: Span<UInt8>) -> String {
    guard let text = try? UTF8Span(validating: bytes) else { return "" }
    return String(copying: text)
}

private func hexValue(_ byte: UInt8) -> UInt8? {
    switch byte {
    case UInt8(ascii: "0")...UInt8(ascii: "9"): byte &- UInt8(ascii: "0")
    case UInt8(ascii: "a")...UInt8(ascii: "f"): byte &- UInt8(ascii: "a") &+ 10
    case UInt8(ascii: "A")...UInt8(ascii: "F"): byte &- UInt8(ascii: "A") &+ 10
    default: nil
    }
}

/// A position in a path; segments are separated by one or more slashes.
struct PathCursor: ~Escapable {
    let bytes: Span<UInt8>
    var position: Int

    @_lifetime(copy bytes)
    init(_ bytes: Span<UInt8>, position: Int = 0) {
        self.bytes = bytes
        self.position = position
    }

    /// Whether only slashes (or nothing) remain.
    var isAtEnd: Bool {
        afterSlashes(position) == bytes.count
    }

    /// Consumes `text` as a whole segment.
    mutating func literal(_ text: Span<UInt8>) -> Bool {
        let start = afterSlashes(position)
        let end = segmentEnd(start)
        guard end > start, utf8Equal(bytes.extracting(start..<end), text) else { return false }
        position = end
        return true
    }

    /// Consumes one non-empty segment.
    mutating func segment() -> Range<Int>? {
        let start = afterSlashes(position)
        guard start < bytes.count else { return nil }
        position = segmentEnd(start)
        return start..<position
    }

    /// Consumes everything that is left, without leading or trailing slashes.
    mutating func rest() -> Range<Int> {
        let start = afterSlashes(position)
        var end = bytes.count
        while end > start, bytes[end - 1] == ASCII.slash {
            end -= 1
        }
        position = bytes.count
        return start..<end
    }

    private func afterSlashes(_ index: Int) -> Int {
        var i = index
        while i < bytes.count, bytes[i] == ASCII.slash {
            i += 1
        }
        return i
    }

    private func segmentEnd(_ index: Int) -> Int {
        var i = index
        while i < bytes.count, bytes[i] != ASCII.slash {
            i += 1
        }
        return i
    }
}

#endif
