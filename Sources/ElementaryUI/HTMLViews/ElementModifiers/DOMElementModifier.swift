protocol DOMElementModifier: AnyObject {
    associatedtype Value

    static var key: DOMElementModifiers.Key<Self> { get }

    init(value: consuming Value)
    func updateValue(_ value: consuming Value, _ tx: inout _TransactionContext)

    /// Mounts on `node`, registering any unmount work on `ctx`.
    ///
    /// Called once per type, on the innermost modifier. It finds the others of its type in `modifiers`
    /// and either combines with them or, like bindings and focus, replaces them.
    func mount(_ node: DOM.Node, in modifiers: borrowing DOMElementModifiers, _ ctx: inout _MountContext)

    /// The attributes this modifier adds to its element when rendered on the server.
    /// TODO: this will ideally be replaced once we have an upstream Elementary element modifier API.
    static func serverAttributes(for value: Value) -> _AttributeStorage
}

extension DOMElementModifier {
    static func serverAttributes(for value: Value) -> _AttributeStorage { .none }
}

extension DOMElementModifier {
    static var key: DOMElementModifiers.Key<Self> {
        DOMElementModifiers.Key(Self.self)
    }
}

/// The modifiers of an element, outermost first.
///
/// Every context copies this list, so it holds a single reference. Most hold no more than one
/// modifier, which needs no allocation.
enum DOMElementModifiers {
    case none
    case one(Entry)
    case many([Entry])

    struct Entry {
        let typeID: ObjectIdentifier
        let modifier: any DOMElementModifier
    }

    struct Key<Modifier: DOMElementModifier> {
        let typeID: ObjectIdentifier

        init(_: Modifier.Type) {
            typeID = ObjectIdentifier(Modifier.self)
        }
    }

    var isEmpty: Bool {
        switch self {
        case .none: true
        default: false
        }
    }

    func contains<Modifier: DOMElementModifier>(_ key: Key<Modifier>) -> Bool {
        withEntries { $0.firstIndex(of: key.typeID) != nil }
    }

    /// Visits the modifiers of one type, outermost first.
    @inline(__always)
    func forEach<Modifier: DOMElementModifier>(_ key: Key<Modifier>, _ body: (Modifier) -> Void) {
        // The key identifies the type, so no dynamic cast is needed.
        forEach(key.typeID, reversed: false) { body(unsafeDowncast($0, to: Modifier.self)) }
    }

    /// Visits the modifiers of one type, innermost first.
    @inline(__always)
    func forEachReversed<Modifier: DOMElementModifier>(_ key: Key<Modifier>, _ body: (Modifier) -> Void) {
        forEach(key.typeID, reversed: true) { body(unsafeDowncast($0, to: Modifier.self)) }
    }

    // inline(never): one copy for all modifier types (code size)
    @inline(never)
    private func forEach(_ typeID: ObjectIdentifier, reversed: Bool, _ body: (any DOMElementModifier) -> Void) {
        withEntries { entries in
            for offset in entries.indices {
                let index = reversed ? entries.count - 1 - offset : offset
                if entries[unchecked: index].typeID == typeID {
                    body(entries[unchecked: index].modifier)
                }
            }
        }
    }

    mutating func append<Modifier: DOMElementModifier>(_ modifier: Modifier) {
        append(Entry(typeID: Modifier.key.typeID, modifier: modifier))
    }

    // inline(never): one copy instead of one in every modified view (code size)
    @inline(never)
    private mutating func append(_ entry: Entry) {
        switch self {
        case .none:
            self = .one(entry)
        case .one(let outer):
            self = .many([outer, entry])
        case .many(var entries):
            self = .none
            entries.append(entry)
            self = .many(entries)
        }
    }

    mutating func prepend(_ outer: DOMElementModifiers) {
        var combined = outer
        withEntries { entries in
            for index in entries.indices {
                combined.append(entries[unchecked: index])
            }
        }
        self = combined
    }

    /// Mounts each type once, in reverse order of first appearance.
    ///
    /// `attributes` is the element's own modifier, which mounts in place of the ones it combines with.
    func mount(on node: DOM.Node, attributes: AttributeModifier?, _ ctx: inout _MountContext) {
        withEntries { entries in
            for index in entries.indices.reversed() {
                let typeID = entries[unchecked: index].typeID
                guard entries.firstIndex(of: typeID) == index else { continue }

                if let attributes, typeID == AttributeModifier.key.typeID {
                    attributes.mount(node, in: self, &ctx)
                } else {
                    entries.last(of: typeID).mount(node, in: self, &ctx)
                }
            }
        }
    }

    // inline(never): inlined, `body` is repeated for every case (code size)
    @inline(never)
    private func withEntries<Result>(_ body: (Span<Entry>) -> Result) -> Result {
        switch self {
        case .none: body(Span())
        case .one(let entry): body(CollectionOfOne(entry).span)
        case .many(let entries): body(entries.span)
        }
    }
}

private extension Span<DOMElementModifiers.Entry> {
    func firstIndex(of typeID: ObjectIdentifier) -> Int? {
        for index in indices where self[unchecked: index].typeID == typeID {
            return index
        }
        return nil
    }

    /// The innermost modifier of a type that is in the list.
    func last(of typeID: ObjectIdentifier) -> any DOMElementModifier {
        var index = count - 1
        while self[index].typeID != typeID {
            index -= 1
        }
        return self[index].modifier
    }
}
