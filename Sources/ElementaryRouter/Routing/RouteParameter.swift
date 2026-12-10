#if ExperimentalRouter

import _UTF8Internals

/// A value that converts to and from the text of one URL component: a path segment or a query value.
///
/// `LosslessStringConvertible` types, and `RawRepresentable` types whose raw value is a `RouteParameter`, get a
/// conformance for free:
///
/// ```swift
/// extension Double: RouteParameter {}
/// enum PostKind: String, CaseIterable, RouteParameter { case drafts, published }
/// ```
///
/// Make `String` enums `CaseIterable`: their raw values are then matched by UTF-8 bytes. Without it, parsing uses the
/// synthesized `init?(rawValue:)`, whose `String` comparison links the Unicode normalization tables into Embedded
/// builds.
public protocol RouteParameter: QueryValue, Equatable {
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

extension String: RouteParameter {
    @inlinable
    public static func _routeValuesEqual(_ lhs: String, _ rhs: String) -> Bool {
        lhs.utf8Equals(rhs)
    }
}
extension Int: RouteParameter {}
extension Bool: RouteParameter {}

extension RouteParameter where Self: RawRepresentable, RawValue: RouteParameter {
    public init?(routeParameter text: UTF8Span) {
        guard let rawValue = RawValue(routeParameter: text) else { return nil }
        self.init(rawValue: rawValue)
    }

    public var routeParameter: String { rawValue.routeParameter }
}

extension RouteParameter where Self: RawRepresentable & CaseIterable, RawValue == String {
    public init?(routeParameter text: UTF8Span) {
        for value in Self.allCases {
            let rawValue = value.rawValue
            if bytesEqual(rawValue.utf8Span.span, text.span) {
                self = value
                return
            }
        }
        return nil
    }
}

#endif
