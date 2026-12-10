#if ExperimentalRouter

import BasicContainers

/// The parts of a URL the router reads and writes, with their percent-encoding rules.
///
/// All text enters and leaves the router through here: decoding hands out `UTF8Span`s, encoding appends bytes.
enum URLComponent {
    /// One path segment: `/` is encoded.
    case segment
    /// A query key or value: `&`, `=`, and `+` are encoded, and `+` decodes as a space.
    case query

    /// Appends `text`, percent-encoding every byte this component does not allow as is.
    func encode(_ text: String, into bytes: inout UniqueArray<UInt8>) {
        let text = text.utf8Span.span
        for i in text.indices {
            encode(text[i], into: &bytes)
        }
    }

    @inline(never)
    func encode(_ byte: UInt8, into bytes: inout UniqueArray<UInt8>) {
        if allowsUnencoded(byte) {
            bytes.append(byte)
        } else {
            bytes.append(UInt8(ascii: "%"))
            bytes.append(Self.hexDigit(byte >> 4))
            bytes.append(Self.hexDigit(byte & 0x0F))
        }
    }

    /// Calls `body` with the decoded text, or with `nil` if it is not valid UTF-8. Copies only if there are escapes.
    func decode<Result>(_ raw: Span<UInt8>, _ body: (UTF8Span?) -> Result) -> Result {
        guard hasEscapes(raw) else { return body(try? UTF8Span(validating: raw)) }
        var decoded = UniqueArray<UInt8>(minimumCapacity: raw.count)
        unescape(raw, into: &decoded)
        return body(try? UTF8Span(validating: decoded.span))
    }

    /// Whether `raw` decodes to `text`.
    func decodes(_ raw: Span<UInt8>, to text: Span<UInt8>) -> Bool {
        decode(raw) { decoded in
            guard let decoded else { return false }
            return bytesEqual(decoded.span, text)
        }
    }

    private func hasEscapes(_ raw: Span<UInt8>) -> Bool {
        for i in raw.indices where raw[i] == UInt8(ascii: "%") || (self == .query && raw[i] == UInt8(ascii: "+")) {
            return true
        }
        return false
    }

    private func unescape(_ raw: Span<UInt8>, into decoded: inout UniqueArray<UInt8>) {
        var i = 0
        while i < raw.count {
            if raw[i] == UInt8(ascii: "%"), i + 2 < raw.count,
                let high = Self.hexValue(raw[i + 1]), let low = Self.hexValue(raw[i + 2])
            {
                decoded.append(high << 4 | low)
                i += 3
            } else {
                decoded.append(self == .query && raw[i] == UInt8(ascii: "+") ? UInt8(ascii: " ") : raw[i])
                i += 1
            }
        }
    }

    /// The decoded text; the raw text if it does not decode to valid UTF-8.
    func decodedString(_ raw: Span<UInt8>) -> String {
        let decoded: String? = decode(raw) { text in
            guard let text else { return nil }
            return String(copying: text)
        }
        return decoded ?? String(utf8: raw)
    }

    private func allowsUnencoded(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"), UInt8(ascii: "0")...UInt8(ascii: "9"),
            UInt8(ascii: "-"), UInt8(ascii: "."), UInt8(ascii: "_"), UInt8(ascii: "~"),
            UInt8(ascii: "!"), UInt8(ascii: "$"), UInt8(ascii: "'"), UInt8(ascii: "("), UInt8(ascii: ")"),
            UInt8(ascii: "*"), UInt8(ascii: ","), UInt8(ascii: ";"), UInt8(ascii: ":"), UInt8(ascii: "@"):
            true
        case UInt8(ascii: "?"):
            self == .query
        case UInt8(ascii: "="), UInt8(ascii: "&"), UInt8(ascii: "+"):
            self != .query
        default:
            false
        }
    }

    private static func hexDigit(_ value: UInt8) -> UInt8 {
        value < 10 ? UInt8(ascii: "0") + value : UInt8(ascii: "A") + value - 10
    }

    private static func hexValue(_ byte: UInt8) -> UInt8? {
        switch byte {
        case UInt8(ascii: "0")...UInt8(ascii: "9"): byte - UInt8(ascii: "0")
        case UInt8(ascii: "a")...UInt8(ascii: "f"): byte - UInt8(ascii: "a") + 10
        case UInt8(ascii: "A")...UInt8(ascii: "F"): byte - UInt8(ascii: "A") + 10
        default: nil
        }
    }
}

extension String {
    /// Copies UTF-8 bytes that are known to be valid, such as a slice of a string at ASCII boundaries.
    init(utf8 bytes: Span<UInt8>) {
        if let text = try? UTF8Span(validating: bytes) {
            self.init(copying: text)
        } else {
            self = ""
        }
    }

    /// The first UTF-8 byte.
    var firstByte: UInt8? {
        let bytes = utf8Span.span
        return bytes.isEmpty ? nil : bytes[0]
    }
}

func bytesEqual(_ lhs: Span<UInt8>, _ rhs: Span<UInt8>) -> Bool {
    guard lhs.count == rhs.count else { return false }
    for i in lhs.indices where lhs[i] != rhs[i] {
        return false
    }
    return true
}

#endif
