#if ExperimentalRouter

import BasicContainers

/// Writes the segments of a path for ``Route/write(to:)``. Values are percent-encoded as needed.
public struct RouteWriter: ~Copyable {
    var bytes = UniqueArray<UInt8>()

    init() {}

    /// The written path, `/` if nothing was written.
    var path: String {
        bytes.isEmpty ? "/" : String(utf8: bytes.span)
    }

    /// The written segments without the leading `/`, empty if nothing was written.
    var relativePath: String {
        bytes.isEmpty ? "" : String(utf8: bytes.span.extracting(1...))
    }

    /// Appends one segment.
    public mutating func segment(_ value: some RouteParameter) {
        bytes.append(UInt8(ascii: "/"))
        URLComponent.segment.encode(value.routeParameter, into: &bytes)
    }

    /// Appends a value that can span several segments. Empty segments are dropped.
    public mutating func rest(_ value: some RouteParameter) {
        let text = value.routeParameter
        var scanner = PathScanner(text.utf8Span.span)
        while let range = scanner.nextSegment() {
            bytes.append(UInt8(ascii: "/"))
            let segment = scanner.bytes.extracting(range)
            for i in segment.indices {
                URLComponent.segment.encode(segment[i], into: &bytes)
            }
        }
    }

    /// Appends a nested route.
    public mutating func route(_ route: some Route) {
        route.write(to: &self)
    }
}

#endif
