#if ExperimentalRouter

/// A value that can be captured from, and printed into, a URL: path captures (`:id`, `*path`) and query values.
///
/// `RawRepresentable` types whose raw value is a `RouteParameter` get a conformance for free:
///
/// ```swift
/// enum PostKind: String, RouteParameter { case drafts, published }
/// ```
public protocol RouteParameter: QueryValue {
    /// Parses the value from decoded text. Returns `nil` if the text does not match.
    init?(routeParameter text: UTF8Span)

    /// The value as text; the router percent-encodes it.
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
        guard !startsWithPlus(text), let value = Int(String(copying: text)) else { return nil }
        self = value
    }

    public var routeParameter: String { String(self) }
}

extension UInt: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        guard !startsWithPlus(text), let value = UInt(String(copying: text)) else { return nil }
        self = value
    }

    public var routeParameter: String { String(self) }
}

extension Bool: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        if utf8Equal(text.span, "true".utf8Span.span) || utf8Equal(text.span, "1".utf8Span.span) {
            self = true
        } else if utf8Equal(text.span, "false".utf8Span.span) || utf8Equal(text.span, "0".utf8Span.span) {
            self = false
        } else {
            return nil
        }
    }

    public var routeParameter: String { self ? "true" : "false" }
}

/// `Int("+1")` parses, but a URL has one spelling per number.
private func startsWithPlus(_ text: UTF8Span) -> Bool {
    !text.isEmpty && text.span[0] == ASCII.plus
}

extension RouteParameter where Self: RawRepresentable, RawValue: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        guard let raw = RawValue(routeParameter: text) else { return nil }
        self.init(rawValue: raw)
    }

    public var routeParameter: String { rawValue.routeParameter }
}

#endif
