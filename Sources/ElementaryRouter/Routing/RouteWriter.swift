#if ExperimentalRouter

import BasicContainers

/// Writes the segments of a path for ``Route/write(to:)``. Values are percent-encoded as needed.
public struct RouteWriter: ~Copyable {
    var bytes = UniqueArray<UInt8>()

    init() {}

    /// The written path in normal form: `/segment…`, or `""` if nothing was written.
    var segments: String {
        String(utf8: bytes.span)
    }

    /// The written path as a location.
    var location: Location {
        let url = bytes.isEmpty ? "/" : String(utf8: bytes.span)
        let count = url.utf8Span.count
        return Location(url: url, pathEnd: count, queryEnd: count)
    }

    /// Appends one segment. An empty value writes nothing, as paths have no empty segments.
    public mutating func segment(_ value: some RouteParameter) {
        let text = value.routeParameter
        guard !text.isEmpty else { return }
        bytes.append(UInt8(ascii: "/"))
        URLComponent.segment.encode(text, into: &bytes)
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
