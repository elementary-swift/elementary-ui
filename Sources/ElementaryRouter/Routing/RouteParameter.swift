#if ExperimentalRouter

/// A value that converts to and from the text of one URL component: a path segment or a query value.
///
/// `RawRepresentable` types whose raw value is a `RouteParameter` get a conformance for free:
///
/// ```swift
/// enum PostKind: String, RouteParameter { case drafts, published }
/// ```
public protocol RouteParameter: QueryValue {
    /// Creates the value from decoded text. Returns `nil` if the text does not represent a value.
    init?(routeParameter text: UTF8Span)

    /// The value as text. The router percent-encodes it.
    var routeParameter: String { get }
}

extension String: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        self.init(copying: text)
    }

    public var routeParameter: String { self }
}

extension Int: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        guard text.span.isEmpty || text.span[0] != UInt8(ascii: "+"), let value = Int(String(copying: text)) else {
            return nil
        }
        self = value
    }

    public var routeParameter: String { String(self) }
}

extension UInt: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        guard text.span.isEmpty || text.span[0] != UInt8(ascii: "+"), let value = UInt(String(copying: text)) else {
            return nil
        }
        self = value
    }

    public var routeParameter: String { String(self) }
}

extension Bool: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        let bytes = text.span
        if bytesEqual(bytes, "true".utf8Span.span) || bytesEqual(bytes, "1".utf8Span.span) {
            self = true
        } else if bytesEqual(bytes, "false".utf8Span.span) || bytesEqual(bytes, "0".utf8Span.span) {
            self = false
        } else {
            return nil
        }
    }

    public var routeParameter: String { self ? "true" : "false" }
}

extension RouteParameter where Self: RawRepresentable, RawValue: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        guard let rawValue = RawValue(routeParameter: text) else { return nil }
        self.init(rawValue: rawValue)
    }

    public var routeParameter: String { rawValue.routeParameter }
}

#endif
