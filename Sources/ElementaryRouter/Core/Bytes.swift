extension UInt8 {
    @usableFromInline static let _slash = UInt8(ascii: "/")
    @usableFromInline static let _question = UInt8(ascii: "?")
    @usableFromInline static let _hash = UInt8(ascii: "#")
    @usableFromInline static let _ampersand = UInt8(ascii: "&")
    @usableFromInline static let _equals = UInt8(ascii: "=")
    @usableFromInline static let _percent = UInt8(ascii: "%")
    @usableFromInline static let _plus = UInt8(ascii: "+")
    @usableFromInline static let _space = UInt8(ascii: " ")
    @usableFromInline static let _minus = UInt8(ascii: "-")
    @usableFromInline static let _zero = UInt8(ascii: "0")
    @usableFromInline static let _nine = UInt8(ascii: "9")
}

extension Span<UInt8> {
    @inlinable
    func _equals(_ other: Span<UInt8>) -> Bool {
        guard count == other.count else { return false }
        for i in indices where self[unchecked: i] != other[unchecked: i] {
            return false
        }
        return true
    }

    @inlinable
    func _equals(_ string: StaticString) -> Bool {
        string.withUTF8Buffer { _equals($0.span) }
    }

    /// The end index without trailing slashes.
    @inlinable
    var _trimmedSlashEnd: Int {
        var end = count
        while end > 0, self[unchecked: end - 1] == ._slash {
            end -= 1
        }
        return end
    }

    @inlinable
    func _firstIndex(from start: Int, where predicate: (UInt8) -> Bool) -> Int {
        var i = start
        while i < count, !predicate(self[unchecked: i]) {
            i += 1
        }
        return i
    }

    @inlinable
    var _array: [UInt8] {
        withUnsafeBufferPointer { Array($0) }
    }

    @inlinable
    var _string: String {
        withUnsafeBufferPointer { String(decoding: $0, as: UTF8.self) }
    }

    /// Parses an optional `-` followed by decimal digits.
    @inlinable
    var _decimal: (magnitude: UInt, isNegative: Bool)? {
        let isNegative = !isEmpty && self[unchecked: 0] == ._minus
        let start = isNegative ? 1 : 0
        guard start < count else { return nil }
        var magnitude: UInt = 0
        for i in start..<count {
            let byte = self[unchecked: i]
            guard byte >= ._zero, byte <= ._nine else { return nil }
            let (multiplied, o1) = magnitude.multipliedReportingOverflow(by: 10)
            let (added, o2) = multiplied.addingReportingOverflow(UInt(byte &- ._zero))
            guard !o1, !o2 else { return nil }
            magnitude = added
        }
        return (magnitude, isNegative)
    }
}

extension [UInt8] {
    @inlinable
    mutating func _append(_ bytes: Span<UInt8>) {
        bytes.withUnsafeBufferPointer { append(contentsOf: $0) }
    }

    @inlinable
    mutating func _append(_ string: StaticString) {
        string.withUTF8Buffer { append(contentsOf: $0) }
    }

    @inlinable
    mutating func _appendDecimal(_ magnitude: UInt, isNegative: Bool) {
        if isNegative { append(._minus) }
        let start = count
        var magnitude = magnitude
        repeat {
            append(._zero &+ UInt8(truncatingIfNeeded: magnitude % 10))
            magnitude /= 10
        } while magnitude > 0
        self[start...].reverse()
    }
}

@inlinable
func _hexValue(_ byte: UInt8) -> UInt8? {
    switch byte {
    case UInt8(ascii: "0")...UInt8(ascii: "9"): byte &- UInt8(ascii: "0")
    case UInt8(ascii: "a")...UInt8(ascii: "f"): byte &- UInt8(ascii: "a") &+ 10
    case UInt8(ascii: "A")...UInt8(ascii: "F"): byte &- UInt8(ascii: "A") &+ 10
    default: nil
    }
}

@inlinable
func _hexDigit(_ value: UInt8) -> UInt8 {
    value < 10 ? UInt8(ascii: "0") &+ value : UInt8(ascii: "A") &+ (value &- 10)
}
