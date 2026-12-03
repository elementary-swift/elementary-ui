/// The raw bytes of one route component: a path segment, a rest-of-path capture, or a query value.
///
/// A borrowed view into the location buffer; the bytes are still percent-encoded.
/// ``string`` decodes percent escapes (and `+` in query values) on demand.
public struct RouteComponent: ~Escapable {
    /// The raw, still percent-encoded bytes.
    public let rawBytes: Span<UInt8>
    @usableFromInline
    let isQueryValue: Bool

    @inlinable
    @_lifetime(copy rawBytes)
    init(_ rawBytes: Span<UInt8>, isQueryValue: Bool = false) {
        self.rawBytes = rawBytes
        self.isQueryValue = isQueryValue
    }

    /// Whether the component holds no bytes.
    @inlinable
    public var isEmpty: Bool { rawBytes.isEmpty }

    /// Whether the raw bytes equal `string`.
    @inlinable
    public func rawEquals(_ string: StaticString) -> Bool {
        rawBytes._equals(string)
    }

    /// The decoded component.
    ///
    /// Only allocates a decoding buffer if the component contains percent escapes (or `+` in query values).
    public var string: String {
        let bytes = rawBytes
        let firstEscape = bytes._firstIndex(from: 0) { $0 == ._percent || (isQueryValue && $0 == ._plus) }
        guard firstEscape < bytes.count else { return bytes._string }

        var decoded: [UInt8] = []
        decoded.reserveCapacity(bytes.count)
        decoded._append(bytes.extracting(0..<firstEscape))
        var i = firstEscape
        while i < bytes.count {
            let byte = bytes[i]
            if byte == ._percent, i + 2 < bytes.count,
                let high = _hexValue(bytes[i + 1]), let low = _hexValue(bytes[i + 2])
            {
                decoded.append(high << 4 | low)
                i += 3
            } else {
                decoded.append(isQueryValue && byte == ._plus ? ._space : byte)
                i += 1
            }
        }
        return String(decoding: decoded, as: UTF8.self)
    }
}
