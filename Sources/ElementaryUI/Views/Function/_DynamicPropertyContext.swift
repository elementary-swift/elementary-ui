import BasicContainers

/// What a function view's dynamic properties initialize from.
///
/// While mounting, environment loads make the view depend on the loaded values.
public struct _DynamicPropertyContext: ~Copyable, ~Escapable {
    // FIXME: borrow through `Ref` once the minimum toolchain emits debug info for `Builtin.Borrow` in Embedded (crashes in 6.4.2).
    let environment: EnvironmentValues
    private let dependent: DependencyNode?
    private var registrations: _MutableRef<UniqueArray<SlotRegistration>>

    @_lifetime(&registrations)
    init(
        environment: EnvironmentValues,
        dependent: DependencyNode?,
        registrations: inout UniqueArray<SlotRegistration>
    ) {
        self.environment = environment
        self.dependent = dependent
        self.registrations = _MutableRef(&registrations)
    }

    /// Makes the view depend on `slot` until the enclosing slot is dropped.
    mutating func addDependency(on slot: EnvironmentSlot) {
        guard let dependent else { return }
        registrations.value.append(.dependency(dependent.addDependency(on: slot)))
    }

    /// A context that records no dependencies, as in server rendering.
    static func withUntracked<R>(
        _ environment: borrowing EnvironmentValues,
        _ body: (inout _DynamicPropertyContext) -> R
    ) -> R {
        var buffer = UniqueArray<SlotRegistration>()
        var dynamicContext = _DynamicPropertyContext(
            environment: copy environment,
            dependent: nil,
            registrations: &buffer
        )
        return body(&dynamicContext)
    }
}
