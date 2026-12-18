import _Concurrency

public extension View {
    /// Adds an asynchronous task to run when this view appears.
    ///
    /// Use this modifier to run async operations when a view is added to the view hierarchy. The task
    /// is automatically cancelled when the view is removed.
    ///
    /// ## Usage
    ///
    /// ```swift
    /// @View
    /// struct UserProfile {
    ///     @State var user: User?
    ///
    ///     var body: some View {
    ///         div {
    ///             if let user {
    ///                 p { user.name }
    ///             } else {
    ///                 p { "Loading..." }
    ///             }
    ///         }
    ///         .task {
    ///             user = await fetchUser()
    ///         }
    ///     }
    /// }
    /// ```
    ///
    /// - Parameter task: An async closure to execute when the view appears.
    ///   The task is cancelled when the view disappears.
    /// - Returns: A view that performs the task on mount and cancels it on unmount.
    func task(_ task: @escaping () async -> Void) -> some View<Tag> {
        modifier(_TaskModifier<_ConstantTaskID, Tag>(id: _ConstantTaskID(), task: task))
    }

    /// Adds an asynchronous task to run when this view appears, restarting it whenever the given value changes.
    ///
    /// The task starts when the view appears. When `value` changes, the running task is cancelled
    /// and a new one is started with the current closure. The task is cancelled when the view is removed.
    ///
    /// ## Usage
    ///
    /// ```swift
    /// @View
    /// struct UserProfile {
    ///     let userID: Int
    ///     @State var user: User?
    ///
    ///     var body: some View {
    ///         div {
    ///             if let user {
    ///                 p { user.name }
    ///             } else {
    ///                 p { "Loading..." }
    ///             }
    ///         }
    ///         .task(id: userID) {
    ///             user = await fetchUser(id: userID)
    ///         }
    ///     }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - value: The value to observe for changes. A change cancels the running task and starts a new one.
    ///   - task: An async closure to execute when the view appears and whenever `value` changes.
    /// - Returns: A view that runs the task on mount, restarts it when `value` changes, and cancels it on unmount.
    func task<ID: Equatable>(id value: ID, _ task: @escaping () async -> Void) -> some View<Tag> {
        modifier(_TaskModifier<ID, Tag>(id: value, task: task))
    }
}

struct _ConstantTaskID: Equatable {}

final class _TaskState<ID: Equatable>: Unmountable {
    var id: ID
    private var running: Task<Void, Never>?

    init(id: ID) {
        self.id = id
    }

    func start(_ task: @escaping () async -> Void) {
        running?.cancel()
        running = Task { await task() }
    }

    func unmount(_ context: inout _CommitContext) {
        context.scheduler.addEffect {
            self.running?.cancel()
            self.running = nil
        }
    }
}

struct _TaskModifier<ID: Equatable, Tag: HTMLTagDefinition>: ViewModifier {
    typealias _ResultTag = Tag
    typealias _MountedState = _TaskState<ID>

    let id: ID
    let task: () async -> Void

    static func _makeNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _StatefulNode<_TaskState<ID>, Content._MountedNode> {
        let state = _TaskState(id: modifier.id)
        let task = modifier.task
        ctx.scheduler.addEffect { state.start(task) }
        let child = Content._makeNode(content, context: context, ctx: &ctx)

        return _StatefulNode(registering: state, child: child, ctx: &ctx)
    }

    static func _patchNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        node: inout _StatefulNode<_TaskState<ID>, Content._MountedNode>,
        tx: inout _TransactionContext
    ) {
        if node.state.id != modifier.id {
            node.state.id = modifier.id
            let state = node.state
            let task = modifier.task
            tx.scheduler.addEffect { state.start(task) }
        }

        Content._patchNode(content, node: &node.child, tx: &tx)
    }
}
