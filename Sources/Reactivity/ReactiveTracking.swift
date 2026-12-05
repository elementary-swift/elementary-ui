/// Synchronous tracking of reactive dependencies.
package enum ReactiveTracking {
    /// Observes the reactive properties its last ``track(_:)`` read. `onChange` runs
    /// synchronously on the writer's thread, before each change.
    ///
    /// A listener allocates nothing until a tracking pass first reads something.
    package struct Listener: ~Copyable, Sendable {
        private var handler: _ListenerHandler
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

        /// Replaces the context of a listener created with one, before it first observes
        /// anything: for an owner that is its own context, and is not available at creation.
        package mutating func setContext(_ context: UnsafeMutableRawPointer) {
            guard case .function(_, let onChange) = handler, core == nil else {
                preconditionFailure("context set after observing, or on a closure listener")
            }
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

        /// Stops observing until the next ``track(_:)``. Dropping the listener does the same.
        package mutating func cancel() {
            guard let core = core.take() else { return }
            Self.stop(core, observing: dependencies)
            // the next pass subscribes from scratch
            dependencies = AccessedDependencies()
        }

        deinit {
            guard let core else { return }
            Self.stop(core, observing: dependencies)
        }

        private static func stop(_ core: _ListenerCore, observing dependencies: borrowing AccessedDependencies) {
            // Cancel first: a notification in progress may still hold a snapshot with `core`.
            core.cancel()
            dependencies.release(core)
        }
    }
}
