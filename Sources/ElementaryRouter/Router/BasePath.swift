#if ExperimentalRouter

/// The path the app is served under; locations are relative to it.
struct BasePath {
    /// `""` for `/`, else a normal-form path like `/app`.
    let prefix: String

    static let root = BasePath("/")

    /// `path` like `/app/` or `/app`.
    init(_ path: String) {
        let path = Location(path).path
        prefix = path.utf8.count == 1 ? "" : path
    }

    /// The document URL of `location`.
    func url(for location: Location) -> String {
        prefix.isEmpty ? location.url : prefix + location.url
    }

    /// The app-relative part of a document URL, or `nil` if `url` is not below the base.
    func strip(_ url: String) -> String? {
        if prefix.isEmpty { return url }
        let prefix = prefix.utf8Span.span
        let bytes = url.utf8Span.span
        guard bytes.count >= prefix.count, bytesEqual(bytes.extracting(..<prefix.count), prefix) else { return nil }
        let rest = bytes.extracting(prefix.count...)
        if rest.isEmpty { return "/" }
        switch rest[0] {
        case UInt8(ascii: "/"): return String(utf8: rest)
        case UInt8(ascii: "?"), UInt8(ascii: "#"): return "/" + String(utf8: rest)
        default: return nil
        }
    }
}

#endif
