/// Synchronous tracking of reactive dependencies.
package enum ReactiveTracking {
    /// Observes what its last ``track(_:)`` read. `onChange` runs synchronously on the
    /// writer's thread, before each change.
    package struct Listener: ~Copyable, Sendable {
        private let handler: _ListenerHandler
        /// Created by the first pass that reads anything.
        @usableFromInline
        var core: _ListenerCore?
        @usableFromInline
        var dependencies = AccessedDependencies()

        package init(onChange: @escaping @Sendable () -> Void) {
            handler = .closure(onChange)
        }

        /// `context` must stay valid until the listener is cancelled or dropped.
        package init(
            context: UnsafeMutableRawPointer?,
            onChange: @convention(c) (UnsafeMutableRawPointer?) -> Void
        ) {
            handler = .function(context: context, onChange: onChange)
        }

        /// Observes what `apply` reads, in place of the previous pass. Reads also count for
        /// enclosing tracking scopes.
        @inlinable
        package mutating func track<T>(_ apply: () -> T) -> T {
            let value = dependencies.collect(apply)
            observeLastPass()
            return value
        }

        @usableFromInline
        mutating func observeLastPass() {
            if core == nil {
                guard !dependencies.isEmpty else { return }
                core = _ListenerCore(handler: handler)
            }
            dependencies.observe(by: core!)
        }

        package consuming func cancel() {}

        deinit {
            guard let core else { return }
            // Cancel first: a notification in progress may still hold a snapshot with `core`.
            core.cancel()
            dependencies.release(core)
        }
    }
}
