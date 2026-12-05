/// Synchronous tracking of reactive dependencies.
package enum ReactiveTracking {
    /// Observes the reactive properties its last ``track(_:)`` read. `onChange` runs
    /// synchronously on the writer's thread, before each change.
    ///
    /// A listener allocates nothing until a tracking pass first reads something.
    package struct Listener: ~Copyable, Sendable {
        private let handler: _ListenerHandler
        /// What trackers notify; created by the first pass that reads anything.
        @usableFromInline
        var core: _ListenerCore?
        @usableFromInline
        var dependencies = AccessedDependencies()

        package init(onChange: @escaping @Sendable () -> Void) {
            handler = .closure(onChange)
        }

        /// Calls `onChange` with `context`. `context` must stay valid until the listener is
        /// cancelled or dropped.
        package init(
            context: UnsafeMutableRawPointer?,
            onChange: @convention(c) (UnsafeMutableRawPointer?) -> Void
        ) {
            handler = .function(context: context, onChange: onChange)
        }

        /// Runs `apply` and observes exactly the properties it reads, replacing those of the
        /// previous pass. The reads are also reported to enclosing tracking scopes.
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

        /// Stops the listener; it is not notified again. Dropping the listener does the same.
        package consuming func cancel() {}

        deinit {
            guard let core else { return }
            // Cancel first: a notification in progress may still hold a snapshot with `core`.
            core.cancel()
            dependencies.release(core)
        }
    }
}
