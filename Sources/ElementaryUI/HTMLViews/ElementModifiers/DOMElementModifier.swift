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
struct DOMElementModifiers {
    struct Key<Modifier: DOMElementModifier> {
        let typeID: ObjectIdentifier

        init(_: Modifier.Type) {
            typeID = ObjectIdentifier(Modifier.self)
        }
    }

    // Modifier counts are typically small (0-5), so linear search probably outperforms hashing anyway.
    private var keys: [ObjectIdentifier] = []
    private var values: [any DOMElementModifier] = []

    var isEmpty: Bool {
        keys.isEmpty
    }

    /// All modifiers of one type, outermost first.
    subscript<Modifier: DOMElementModifier>(_ key: Key<Modifier>) -> [Modifier] {
        var result: [Modifier] = []
        for index in keys.indices where keys[index] == key.typeID {
            // The key identifies the type, so no dynamic cast is needed.
            result.append(unsafeDowncast(values[index], to: Modifier.self))
        }
        return result
    }

    func contains<Modifier: DOMElementModifier>(_ key: Key<Modifier>) -> Bool {
        keys.contains(key.typeID)
    }

    mutating func append<Modifier: DOMElementModifier>(_ modifier: Modifier) {
        append(modifier, typeID: Modifier.key.typeID)
    }

    // inline(never): one copy instead of one in every modified view (code size)
    @inline(never)
    private mutating func append(_ modifier: any DOMElementModifier, typeID: ObjectIdentifier) {
        keys.append(typeID)
        values.append(modifier)
    }

    mutating func prepend(_ outer: DOMElementModifiers) {
        // appending avoids another array specialization (code size)
        var combined = outer
        for index in keys.indices {
            combined.append(values[index], typeID: keys[index])
        }
        self = combined
    }

    /// Mounts each type once, in reverse order of first appearance.
    func mount(on node: DOM.Node, _ ctx: inout _MountContext) {
        for index in keys.indices.reversed() where keys.firstIndex(of: keys[index]) == index {
            values[keys.lastIndex(of: keys[index])!].mount(node, in: self, &ctx)
        }
    }
}
