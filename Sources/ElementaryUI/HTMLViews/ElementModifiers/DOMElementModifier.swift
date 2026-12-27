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

    var indices: Range<Int> {
        switch self {
        case .none: 0..<0
        case .one: 0..<1
        case .many(let entries): entries.indices
        }
    }

    private subscript(index: Int) -> Entry {
        switch self {
        case .none: preconditionFailure("no modifiers")
        case .one(let entry): entry
        case .many(let entries): entries[index]
        }
    }

    /// The modifier at `index` if it is of the key's type.
    subscript<Modifier: DOMElementModifier>(index: Int, as key: Key<Modifier>) -> Modifier? {
        let entry = self[index]
        guard entry.typeID == key.typeID else { return nil }
        // The key identifies the type, so no dynamic cast is needed.
        return unsafeDowncast(entry.modifier, to: Modifier.self)
    }

    func contains<Modifier: DOMElementModifier>(_ key: Key<Modifier>) -> Bool {
        firstIndex(of: key.typeID) != nil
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
        for index in indices {
            combined.append(self[index])
        }
        self = combined
    }

    /// Mounts each type once, in reverse order of first appearance.
    ///
    /// `attributes` is the element's own modifier, which mounts in place of the ones it combines with.
    func mount(on node: DOM.Node, attributes: AttributeModifier?, _ ctx: inout _MountContext) {
        for index in indices.reversed() {
            let typeID = self[index].typeID
            guard firstIndex(of: typeID) == index else { continue }

            if let attributes, typeID == AttributeModifier.key.typeID {
                attributes.mount(node, in: self, &ctx)
            } else {
                self[lastIndex(of: typeID)].modifier.mount(node, in: self, &ctx)
            }
        }
    }

    private func firstIndex(of typeID: ObjectIdentifier) -> Int? {
        for index in indices where self[index].typeID == typeID {
            return index
        }
        return nil
    }

    /// The index of the innermost modifier of a type that is in the list.
    private func lastIndex(of typeID: ObjectIdentifier) -> Int {
        var index = indices.upperBound - 1
        while self[index].typeID != typeID {
            index -= 1
        }
        return index
    }
}
