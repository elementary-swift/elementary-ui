/// Writes routes into a single UTF-8 byte buffer.
///
/// ``RouteParameter`` implementations use ``append(_:)-(String)`` and ``append(_:)-(Int)`` to write
/// their value; the printer percent-encodes as needed for the current position (segment, rest, or query value).
public struct RoutePrinter {
    @usableFromInline
    enum Mode {
        case segment
        case rest
        case queryValue
    }

    @usableFromInline
    var bytes: [UInt8]
    @usableFromInline
    var mode: Mode

    @inlinable
    init(bytes: [UInt8] = [], mode: Mode = .segment) {
        self.bytes = bytes
        self.mode = mode
    }

    // MARK: for RouteParameter implementations

    /// Appends a string, percent-encoding characters that are not allowed at the current position.
    @inlinable
    public mutating func append(_ string: String) {
        var string = string
        string.withUTF8 { buffer in
            for byte in buffer {
                appendEncoded(byte)
            }
        }
    }

    /// Appends an integer in decimal notation.
    @inlinable
    public mutating func append(_ value: Int) {
        bytes._appendDecimal(value.magnitude, isNegative: value < 0)
    }

    /// Appends an unsigned integer in decimal notation.
    @inlinable
    public mutating func append(_ value: UInt) {
        bytes._appendDecimal(value, isNegative: false)
    }

    @inlinable
    mutating func appendEncoded(_ byte: UInt8) {
        if mode == .rest, byte == ._slash, bytes.last == ._slash {
            return  // collapse duplicate slashes in rest captures
        }
        if _isAllowedUnencoded(byte, mode: mode) {
            bytes.append(byte)
        } else {
            bytes.append(._percent)
            bytes.append(_hexDigit(byte >> 4))
            bytes.append(_hexDigit(byte & 0x0F))
        }
    }

    // MARK: used by generated code

    /// Appends `/` followed by a static path segment.
    @inlinable
    public mutating func _literal(_ segment: StaticString) {
        bytes.append(._slash)
        bytes._append(segment)
    }

    /// Appends `/` followed by a single, encoded path segment.
    @inlinable
    public mutating func _segment<P: RouteParameter>(_ value: P) {
        bytes.append(._slash)
        mode = .segment
        value.printRouteComponent(into: &self)
    }

    /// Appends `/` followed by the rest of a path (slashes are kept).
    @inlinable
    public mutating func _rest<P: RouteParameter>(_ value: P) {
        let slashIndex = bytes.count
        bytes.append(._slash)
        mode = .rest
        value.printRouteComponent(into: &self)
        mode = .segment
        if bytes.count == slashIndex + 1 {
            bytes.removeLast()  // empty rest
        } else if bytes.last == ._slash {
            bytes.removeLast()  // no trailing slashes
        }
    }

    /// The printed path, `/` for an empty path.
    @inlinable
    var pathBytes: [UInt8] {
        bytes.isEmpty ? [._slash] : bytes
    }
}

@inlinable
func _isAllowedUnencoded(_ byte: UInt8, mode: RoutePrinter.Mode) -> Bool {
    switch byte {
    case UInt8(ascii: "a")...UInt8(ascii: "z"),
        UInt8(ascii: "A")...UInt8(ascii: "Z"),
        UInt8(ascii: "0")...UInt8(ascii: "9"),
        UInt8(ascii: "-"), UInt8(ascii: "."), UInt8(ascii: "_"), UInt8(ascii: "~"),
        UInt8(ascii: "!"), UInt8(ascii: "$"), UInt8(ascii: "'"), UInt8(ascii: "("), UInt8(ascii: ")"),
        UInt8(ascii: "*"), UInt8(ascii: ","), UInt8(ascii: ";"), UInt8(ascii: ":"), UInt8(ascii: "@"):
        return true
    case UInt8(ascii: "/"):
        return mode != .segment
    case UInt8(ascii: "="):
        return mode != .queryValue
    case UInt8(ascii: "?"):
        return mode == .queryValue
    case UInt8(ascii: "&"), UInt8(ascii: "+"):
        return mode != .queryValue
    default:
        return false
    }
}
