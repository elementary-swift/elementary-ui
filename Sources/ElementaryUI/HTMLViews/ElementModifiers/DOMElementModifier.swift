protocol DOMElementModifier: AnyObject {
    associatedtype Value

    init(value: consuming Value)
    func updateValue(_ value: consuming Value, _ tx: inout _TransactionContext)

    /// Mounts all modifiers of this type on `node`, registering any unmount work on `ctx`.
    static func mount(_ modifiers: ModifierStack<Self>, on node: DOM.Node, _ ctx: inout _MountContext)

    /// Calls the static `mount`, which the type-erased list cannot do itself.
    func mountStack(from modifiers: DOMElementModifiers, on node: DOM.Node, _ ctx: inout _MountContext)

    /// The attributes this modifier adds to its element when rendered on the server.
    /// TODO: this will ideally be replaced once we have an upstream Elementary element modifier API.
    static func serverAttributes(for value: Value) -> _AttributeStorage
}

extension DOMElementModifier {
    static func serverAttributes(for value: Value) -> _AttributeStorage { .none }
}

extension DOMElementModifier {
    func mountStack(from modifiers: DOMElementModifiers, on node: DOM.Node, _ ctx: inout _MountContext) {
        Self.mount(ModifierStack(modifiers), on: node, &ctx)
    }
}

/// The modifiers of one type on an element. Has at least one.
struct ModifierStack<Modifier: DOMElementModifier> {
    enum Direction { case fromInnermost, fromOutermost }

    private let modifiers: DOMElementModifiers

    fileprivate init(_ modifiers: DOMElementModifiers) {
        self.modifiers = modifiers
    }

    var innermost: Modifier {
        unsafeDowncast(modifiers.innermost(of: ObjectIdentifier(Modifier.self)), to: Modifier.self)
    }

    @inline(__always)
    func forEach(_ direction: Direction, _ body: (Modifier) -> Void) {
        modifiers.forEach(ObjectIdentifier(Modifier.self), reversed: direction == .fromInnermost) {
            body(unsafeDowncast($0, to: Modifier.self))
        }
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

    var isEmpty: Bool {
        switch self {
        case .none: true
        default: false
        }
    }

    /// The modifiers of one type, or nil if there are none.
    func stack<Modifier: DOMElementModifier>(of type: Modifier.Type) -> ModifierStack<Modifier>? {
        contains(ObjectIdentifier(type)) ? ModifierStack(self) : nil
    }

    private func contains(_ typeID: ObjectIdentifier) -> Bool {
        withEntries { $0.firstIndex(of: typeID) != nil }
    }

    fileprivate func innermost(of typeID: ObjectIdentifier) -> any DOMElementModifier {
        withEntries { $0.innermost(of: typeID) }
    }

    // inline(never): one copy for all modifier types (code size)
    @inline(never)
    fileprivate func forEach(_ typeID: ObjectIdentifier, reversed: Bool, _ body: (any DOMElementModifier) -> Void) {
        withEntries { entries in
            for offset in entries.indices {
                let index = reversed ? entries.count - 1 - offset : offset
                if entries[unchecked: index].typeID == typeID {
                    body(entries[unchecked: index].modifier)
                }
            }
        }
    }

    mutating func addInnermost<Modifier: DOMElementModifier>(_ modifier: Modifier) {
        addInnermost(Entry(typeID: ObjectIdentifier(Modifier.self), modifier: modifier))
    }

    // inline(never): one copy instead of one in every modified view (code size)
    @inline(never)
    private mutating func addInnermost(_ entry: Entry) {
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

    mutating func addOutermost(contentsOf outer: DOMElementModifiers) {
        var combined = outer
        withEntries { entries in
            for index in entries.indices {
                combined.addInnermost(entries[unchecked: index])
            }
        }
        self = combined
    }

    /// Mounts each type once, in reverse order of first appearance.
    func mount(on node: DOM.Node, _ ctx: inout _MountContext) {
        withEntries { entries in
            for index in entries.indices.reversed() {
                let typeID = entries[unchecked: index].typeID
                guard entries.firstIndex(of: typeID) == index else { continue }

                entries[unchecked: index].modifier.mountStack(from: self, on: node, &ctx)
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
    func innermost(of typeID: ObjectIdentifier) -> any DOMElementModifier {
        var index = count - 1
        while self[index].typeID != typeID {
            index -= 1
        }
        return self[index].modifier
    }
}
