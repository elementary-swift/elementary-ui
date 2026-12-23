import Reactivity

/// A property wrapper that tracks and controls focus for one or more views.
///
/// Use ``FocusState`` to:
/// - observe which view is currently focused, and
/// - move focus programmatically by assigning a new value.
/// - bind focusable views with ``View/focused(_:)`` or ``View/focused(_:equals:)``
///
/// This wrapper supports two common shapes:
/// - `Bool` for a single focused/not-focused target
/// - optional hashable values (for example an enum) to identify which view is focused
@propertyWrapper
public struct FocusState<Value: Hashable> {
    internal typealias Storage = FocusStateStorage<Value>

    private let noneValue: Value
    private var storage: Storage?

    /// Creates a boolean focus state.
    ///
    /// Use this when you only need to track whether one target is focused.
    /// Assign `true` to request focus, or `false` to clear focus.
    public init() where Value == Bool {
        self.noneValue = false
    }

    /// Creates an optional keyed focus state.
    ///
    /// Use this when a single optional value identifies the
    /// currently focused target. Assign a matching value to request focus,
    /// or `nil` to clear focus.
    public init<T: Hashable>() where Value == T? {
        self.noneValue = nil
    }

    /// The current focus value.
    ///
    /// Reading returns the currently focused value.
    /// Writing moves focus to the view with the matching value. If there is none, it takes
    /// focus when it is added, unless this state's focus is moved or cleared before that.
    public var wrappedValue: Value {
        get {
            guard let storage else {
                logWarning("FocusState not initialized")
                return noneValue
            }
            return storage.value
        }
        nonmutating set {
            guard let storage else {
                logWarning("FocusState not initialized")
                return
            }
            storage.tryFocus(value: newValue)
        }
    }

    /// A binding projection used by `.focused(...)` modifiers.
    ///
    /// Access this value with the `$` prefix.
    /// Example: `input(...).focused($focusedField, equals: .username)`
    public var projectedValue: Binding {
        get {
            guard let storage else {
                assertionFailure("FocusState not initialized")
                logWarning("FocusState not initialized")
                return Binding(storage: Storage(detachedWith: noneValue))
            }
            return Binding(storage: storage)
        }
    }
}

public extension FocusState {
    mutating func __restoreState(storage: _ViewStateStorage, index: Int) {
        self.storage = Storage(StateAccessor(storage: storage, index: index))
    }

    func __initializeState(into values: inout OutputSpan<_ViewStateValue>) {
        values.append(_ViewStateValue(FocusStateSlot(noneValue: noneValue)))
    }
}

public extension FocusState {
    /// A projected focus binding type used by `.focused(...)`.
    ///
    /// Instances are created by ``FocusState/projectedValue`` (`$` syntax).
    struct Binding {
        internal let storage: Storage

        fileprivate init(storage: Storage) {
            self.storage = storage
        }
    }
}

/// What one `@FocusState` keeps in its view's state: the focused value, tracked like
/// `@State`, and the elements that can take focus.
struct FocusStateSlot<Value: Hashable> {
    var value: Value
    let registry: FocusRegistry<Value>

    init(noneValue: Value) {
        value = noneValue
        registry = FocusRegistry(noneValue: noneValue)
    }
}

final class FocusRegistry<Value: Hashable> {
    let noneValue: Value
    /// The elements that can take focus, by focus value. Leaving ones can't.
    var targets: [Value: FocusModifier<Value>.MountedInstance] = [:]
    /// Follows the browser's focus and blur events.
    var focused: FocusModifier<Value>.MountedInstance?
    /// Assigned, but not settled yet.
    var request: Value?

    init(noneValue: Value) {
        self.noneValue = noneValue
    }

    func target(for value: Value) -> FocusModifier<Value>.MountedInstance? {
        if let focused, !focused.isLeaving, focused.value == value { return focused }
        return targets[value]
    }
}

/// One `@FocusState` in its view's state.
///
/// The registry doesn't reference the view's state, so the two don't form a cycle.
struct FocusStateStorage<Value: Hashable> {
    private let accessor: StateAccessor<FocusStateSlot<Value>>
    let registry: FocusRegistry<Value>

    init(_ accessor: StateAccessor<FocusStateSlot<Value>>) {
        self.accessor = accessor
        self.registry = accessor.storage[untracked: accessor.index, as: FocusStateSlot<Value>.self].registry
    }

    /// A storage of its own, for a `FocusState` used outside a view.
    init(detachedWith noneValue: Value) {
        self.init(StateAccessor(storage: _ViewStateStorage(FocusStateSlot(noneValue: noneValue)), index: 0))
    }

    var value: Value {
        accessor.storage[accessor.index, as: FocusStateSlot<Value>.self].value
    }

    func tryFocus(value: Value) {
        guard value != registry.noneValue else {
            registry.request = nil
            registry.focused?.blur()
            return
        }

        let target = registry.target(for: value)
        // right away, as browsers can require a user event for it
        target?.focus()
        // only now, as focusing any element ends the previous request
        registry.request = value
        if let target { settleRequest(target.scheduler) }
    }

    /// Focuses the element that has the requested value once the pending update is committed.
    private func settleRequest(_ scheduler: Scheduler) {
        scheduler.addEffect { [registry] in
            guard let value = registry.request, let target = registry.target(for: value) else { return }
            registry.request = nil
            target.focus()
        }
    }

    func addTarget(_ instance: FocusModifier<Value>.MountedInstance) {
        let value = instance.value
        assert(value != registry.noneValue, "Cannot register instance for none value")

        if let other = registry.targets[value], other !== instance {
            logWarning("Multiple views registered for focus value \(value)")
        } else {
            registry.targets[value] = instance
        }

        if registry.focused === instance { publishFocus() }
        if registry.request == value { settleRequest(instance.scheduler) }
    }

    func removeTarget(_ instance: FocusModifier<Value>.MountedInstance) {
        guard registry.targets[instance.value] === instance else { return }
        registry.targets[instance.value] = nil
    }

    func didFocus(_ instance: FocusModifier<Value>.MountedInstance) {
        registry.request = nil
        registry.focused = instance
        publishFocus()
    }

    func didBlur(_ instance: FocusModifier<Value>.MountedInstance) {
        guard registry.focused === instance else { return }
        registry.focused = nil
        publishFocus()
    }

    private func publishFocus() {
        let newValue = registry.focused?.value ?? registry.noneValue
        guard accessor.storage[untracked: accessor.index, as: FocusStateSlot<Value>.self].value != newValue else { return }
        accessor.storage[accessor.index, as: FocusStateSlot<Value>.self].value = newValue
    }
}
