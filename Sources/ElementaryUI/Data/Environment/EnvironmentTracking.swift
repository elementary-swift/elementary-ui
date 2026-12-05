import BasicContainers
import _ThreadLocal

/// Makes function views depend on the environment values they load.
///
/// Loads run in macro-generated code that only sees the `_ViewContext`, hence the thread-local.
enum EnvironmentTracking {
    /// Call before registering `dependent`, so its slot removes the dependencies first.
    @inline(never)
    static func withTracking(
        of dependent: DependencyNode,
        in context: inout _MountContext,
        _ body: () -> Void
    ) {
        context.withUnsafeRegistrations { registrations in
            var scope = Scope(dependent: dependent, registrations: registrations)
            return withUnsafeMutablePointer(to: &scope) { scope in
                let enclosing = Scope.current.value
                assert(
                    enclosing?.assumingMemoryBound(to: Scope.self).pointee.dependent !== dependent,
                    "environment of a node tracked twice"
                )
                Scope.current.value = UnsafeMutableRawPointer(scope)
                defer { Scope.current.value = enclosing }
                body()
            }
        }
    }

    /// No-op outside of tracking, as in server rendering.
    static func recordLoad(of slot: EnvironmentSlot) {
        guard let scope = Scope.current.value?.assumingMemoryBound(to: Scope.self) else { return }
        scope.pointee.record(slot)
    }
}

private struct Scope: ~Copyable {
    nonisolated(unsafe) static var current = ThreadLocalSlot()

    let dependent: DependencyNode
    let registrations: UnsafeMutablePointer<UniqueArray<SlotRegistration>>

    func record(_ slot: EnvironmentSlot) {
        registrations.pointee.append(.dependency(dependent.addDependency(on: slot)))
    }
}
