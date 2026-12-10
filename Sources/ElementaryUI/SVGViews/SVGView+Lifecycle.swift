import _Concurrency

// Disfavored so that `<svg>`, which is both a View and an SVGView, keeps using View's.
public extension SVGView {
    /// Adds an action to perform when this content appears.
    @_disfavoredOverload
    func onAppear(_ action: @escaping () -> Void) -> some SVGView<Tag> {
        _LifecycleEventView(wrapped: self, listener: .onAppear(action))
    }

    /// Adds an action to perform when this content disappears.
    @_disfavoredOverload
    func onDisappear(_ action: @escaping () -> Void) -> some SVGView<Tag> {
        _LifecycleEventView(wrapped: self, listener: .onDisappear(action))
    }

    /// Adds an action to perform when the given value changes.
    ///
    /// - Parameters:
    ///   - value: The value to monitor for changes.
    ///   - initial: Whether to also perform the action when this content appears.
    ///   - action: A closure to execute when the value changes.
    @_disfavoredOverload
    func onChange<V: Equatable>(
        of value: V,
        initial: Bool = false,
        _ action: @escaping () -> Void
    ) -> some SVGView<Tag> {
        _OnChangeView(wrapped: self, value: value, initial: initial) { _, _ in action() }
    }

    /// Adds an action to perform with the old and new value when the given value changes.
    ///
    /// - Parameters:
    ///   - value: The value to monitor for changes.
    ///   - initial: Whether to also perform the action when this content appears.
    ///   - action: A closure that receives the old and the new value.
    @_disfavoredOverload
    func onChange<V: Equatable>(
        of value: V,
        initial: Bool = false,
        _ action: @escaping (V, V) -> Void
    ) -> some SVGView<Tag> {
        _OnChangeView(wrapped: self, value: value, initial: initial, action: action)
    }

    /// Starts an asynchronous task when this content appears and cancels it when it disappears.
    @_disfavoredOverload
    func task(_ task: @escaping () async -> Void) -> some SVGView<Tag> {
        _TaskView(wrapped: self, id: _ConstantTaskID(), task: task)
    }

    /// Starts an asynchronous task when this content appears, and restarts it when the given value changes.
    @_disfavoredOverload
    func task<ID: Equatable>(id value: ID, _ task: @escaping () async -> Void) -> some SVGView<Tag> {
        _TaskView(wrapped: self, id: value, task: task)
    }
}
