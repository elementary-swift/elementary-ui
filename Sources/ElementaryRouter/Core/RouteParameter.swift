/// A value that can be captured from, and printed into, a URL component.
///
/// Used for path captures (`:id`, `*path`) and query values.
///
/// `RawRepresentable` types whose raw value is a `RouteParameter` get a conformance for free:
///
/// ```swift
/// enum PostKind: String, RouteParameter { case drafts, published }
/// ```
public protocol RouteParameter {
    /// Parses the value from a raw (still percent-encoded) component. Returns `nil` if the component does not match.
    init?(routeComponent component: RouteComponent)

    /// Prints the value. Use the printer's `append` methods; they take care of percent-encoding.
    func printRouteComponent(into printer: inout RoutePrinter)
}

extension String: RouteParameter {
    @inlinable
    public init?(routeComponent component: RouteComponent) {
        self = component.string
    }

    @inlinable
    public func printRouteComponent(into printer: inout RoutePrinter) {
        printer.append(self)
    }
}

extension Int: RouteParameter {
    @inlinable
    public init?(routeComponent component: RouteComponent) {
        guard let (magnitude, isNegative) = component.rawBytes._decimal else { return nil }
        if isNegative {
            guard magnitude <= Int.min.magnitude else { return nil }
            self = Int(truncatingIfNeeded: 0 &- magnitude)
        } else {
            guard let value = Int(exactly: magnitude) else { return nil }
            self = value
        }
    }

    @inlinable
    public func printRouteComponent(into printer: inout RoutePrinter) {
        printer.append(self)
    }
}

extension UInt: RouteParameter {
    @inlinable
    public init?(routeComponent component: RouteComponent) {
        guard let (magnitude, isNegative) = component.rawBytes._decimal, !isNegative else { return nil }
        self = magnitude
    }

    @inlinable
    public func printRouteComponent(into printer: inout RoutePrinter) {
        printer.append(self)
    }
}

extension Bool: RouteParameter {
    @inlinable
    public init?(routeComponent component: RouteComponent) {
        if component.rawEquals("true") || component.rawEquals("1") {
            self = true
        } else if component.rawEquals("false") || component.rawEquals("0") {
            self = false
        } else {
            return nil
        }
    }

    @inlinable
    public func printRouteComponent(into printer: inout RoutePrinter) {
        printer.append(self ? "true" : "false")
    }
}

extension RouteParameter where Self: RawRepresentable, RawValue: RouteParameter {
    @inlinable
    public init?(routeComponent component: RouteComponent) {
        guard let raw = RawValue(routeComponent: component) else { return nil }
        self.init(rawValue: raw)
    }

    @inlinable
    public func printRouteComponent(into printer: inout RoutePrinter) {
        rawValue.printRouteComponent(into: &printer)
    }
}
