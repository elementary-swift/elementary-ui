import BasicContainers
import Reactivity

/// A node that re-runs when what it read changes.
class SchedulableNode: DependencyNode {
    let depthInTree: Int
    private let scheduler: Scheduler
    private var listener: ReactiveTracking.Listener?
    /// Queued, or missed an update while leaving.
    fileprivate var hasPendingUpdate = false
    /// Out of the active tree until unmounted or revived, with or without an exit transition.
    fileprivate var isLeaving = false
    /// Renders animation frames while leaving: it is part of a transition body.
    final var animatesWhileLeaving = false

    init(depthInTree: Int, scheduler: Scheduler) {
        self.depthInTree = depthInTree
        self.scheduler = scheduler
        super.init()
        // unretained: the listener is cancelled on unmount
        listener = ReactiveTracking.Listener(
            context: Unmanaged.passUnretained(self).toOpaque(),
            onChange: Self.scheduleNode
        )
    }

    private static let scheduleNode: @convention(c) (UnsafeMutableRawPointer?) -> Void = { context in
        let node = Unmanaged<SchedulableNode>.fromOpaque(context!).takeUnretainedValue()
        node.scheduler.invalidateFunction(node)
    }

    /// Queues the node in the running transaction.
    final override func invalidate(_ context: inout _TransactionContext) {
        context.addFunction(self)
    }

    final func track<T>(_ body: () -> T) -> T {
        listener!.track(body)
    }

    /// Updates the node, whether it was queued or is updated by its parent or an animation.
    final func update(tx: inout _TransactionContext) {
        hasPendingUpdate = false
        render(tx: &tx)
    }

    func render(tx: inout _TransactionContext) {}

    func progressAnimation(tx: inout _TransactionContext) -> AnimationProgressResult {
        .completed
    }

    final func updateForAnimation(tx: inout _TransactionContext) {
        if isLeaving, !animatesWhileLeaving {
            hasPendingUpdate = true
        } else {
            update(tx: &tx)
        }
    }

    final func setLeaveStatus(isLeaving: Bool, tx: inout _TransactionContext) {
        guard self.isLeaving != isLeaving else { return }
        self.isLeaving = isLeaving
        if !isLeaving, hasPendingUpdate {
            hasPendingUpdate = false
            tx.addFunction(self)
        }
    }

    func unmount(_ context: inout _CommitContext) {
        hasPendingUpdate = false
        listener.take()?.cancel()
    }
}

struct PendingFunctionQueue: ~Copyable {
    private struct Entry {
        let function: SchedulableNode
        /// Set only if the function must not run in the transaction the queue is drained in.
        let transaction: Transaction?
    }

    // Sorted by depth in descending order, so the shallowest function is always popped first.
    // Stale and leaving entries are skipped.
    private var functionsToRun = UniqueArray<Entry>()

    var isEmpty: Bool { functionsToRun.isEmpty }

    mutating func enqueue(_ function: SchedulableNode, transaction: Transaction? = nil) {
        guard !function.hasPendingUpdate else { return }
        function.hasPendingUpdate = true
        guard !function.isLeaving else { return }
        logTrace("registering function run \(ObjectIdentifier(function))")
        // Insertion from the back: functions mostly arrive at equal or decreasing depth.
        functionsToRun.append(Entry(function: function, transaction: transaction))
        var index = functionsToRun.count - 1
        while index > 0, functionsToRun[index - 1].function.depthInTree < function.depthInTree {
            functionsToRun.swapAt(index, index - 1)
            index -= 1
        }
    }

    mutating func next() -> (SchedulableNode, Transaction?)? {
        while let entry = functionsToRun.popLast() {
            guard entry.function.hasPendingUpdate, !entry.function.isLeaving else { continue }
            return (entry.function, entry.transaction)
        }
        return nil
    }

    deinit {
        assert(functionsToRun.isEmpty, "pending functions dropped without being run")
    }
}
