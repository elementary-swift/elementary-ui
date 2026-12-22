protocol DOMElementModifier: AnyObject {
    associatedtype Value

    static var key: DOMElementModifiers.Key<Self> { get }

    init(value: consuming Value, upstream: borrowing DOMElementModifiers, ctx: inout _MountContext)
    func updateValue(_ value: consuming Value, _ tx: inout _TransactionContext)

    /// Mounts on `node`, registering any unmount work on `ctx`.
    func mount(_ node: DOM.Node, _ ctx: inout _MountContext)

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

struct DOMElementModifiers {
    struct Key<Modifier: DOMElementModifier> {
        let typeID: ObjectIdentifier

        init(_: Modifier.Type) {
            typeID = ObjectIdentifier(Modifier.self)
        }
    }

    // Using arrays for stable ordering.
    // Modifier counts are typically small (0-5), so linear search probably outperforms hashing anyway.
    private var keys: [ObjectIdentifier] = []
    private var values: [any DOMElementModifier] = []

    var isEmpty: Bool {
        keys.isEmpty
    }

    subscript<Modifier: DOMElementModifier>(_ key: Key<Modifier>) -> Modifier? {
        get {
            guard let i = keys.firstIndex(of: key.typeID) else { return nil }
            // The key identifies the type, so no dynamic cast is needed.
            return unsafeDowncast(values[i], to: Modifier.self)
        }
        set {
            if let i = keys.firstIndex(of: key.typeID) {
                if let newValue = newValue {
                    values[i] = newValue
                } else {
                    keys.remove(at: i)
                    values.remove(at: i)
                }
            } else if let newValue = newValue {
                keys.append(key.typeID)
                values.append(newValue)
            }
        }
    }

    mutating func take() -> [any DOMElementModifier] {
        let result = values
        keys.removeAll(keepingCapacity: true)
        values.removeAll(keepingCapacity: true)
        return result
    }
}
