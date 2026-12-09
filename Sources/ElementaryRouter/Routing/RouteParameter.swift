#if ExperimentalRouter

/// A value that converts to and from the text of one URL component: a path segment or a query value.
///
/// `LosslessStringConvertible` types, and `RawRepresentable` types whose raw value is a `RouteParameter`, get a
/// conformance for free:
///
/// ```swift
/// extension Double: RouteParameter {}
/// enum PostKind: String, RouteParameter { case drafts, published }
/// ```
public protocol RouteParameter: QueryValue {
    /// Creates the value from decoded text. Returns `nil` if the text does not represent a value.
    init?(routeParameter text: UTF8Span)

    /// The value as text. The router percent-encodes it.
    var routeParameter: String { get }
}

extension RouteParameter where Self: LosslessStringConvertible {
    public init?(routeParameter text: UTF8Span) {
        self.init(String(copying: text))
    }

    public var routeParameter: String { description }
}

extension String: RouteParameter {}
extension Int: RouteParameter {}
extension Bool: RouteParameter {}

extension RouteParameter where Self: RawRepresentable, RawValue: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        guard let rawValue = RawValue(routeParameter: text) else { return nil }
        self.init(rawValue: rawValue)
    }

    public var routeParameter: String { rawValue.routeParameter }
}

#endif
