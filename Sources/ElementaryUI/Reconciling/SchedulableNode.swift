import BasicContainers
import Reactivity

/// A node that re-runs when what it read changes. It registers with the slot it
/// mounts in, which pauses it while the slot is dropped and unmounts it.
class SchedulableNode: DependencyNode {
    let depthInTree: Int
    private let scheduler: Scheduler
    /// Set after `super.init`, with the node as its context; taken on unmount.
    private var listener: ReactiveTracking.Listener?
    /// Whether the node is queued, or missed an update while paused, and hasn't updated since.
    fileprivate var hasPendingUpdate = false
    /// Set while the node's slot is dropped: the node does not run its updates.
    fileprivate var isPaused = false

    init(depthInTree: Int, scheduler: Scheduler) {
        self.depthInTree = depthInTree
        self.scheduler = scheduler
        super.init()
        // Unretained: the node owns the listener and cancels it on unmount.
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

    /// Runs `body`, and schedules the node whenever anything it read changes.
    final func track<T>(_ body: () -> T) -> T {
        listener!.track(body)
    }

    /// Updates the node, whether it was queued or is updated by its parent or an animation.
    final func update(tx: inout _TransactionContext) {
        hasPendingUpdate = false
        render(tx: &tx)
    }

    /// Renders the node's body again; only called by ``update(tx:)``.
    func render(tx: inout _TransactionContext) {}

    func progressAnimation(tx: inout _TransactionContext) -> AnimationProgressResult {
        .completed
    }

    /// Updates the node for an animation frame; a paused node catches up when resumed.
    final func updateForAnimation(tx: inout _TransactionContext) {
        if isPaused {
            hasPendingUpdate = true
        } else {
            update(tx: &tx)
        }
    }

    final func pauseScheduling() {
        isPaused = true
    }

    /// Queues the node if it missed an update while paused.
    final func resumeScheduling(_ tx: inout _TransactionContext) {
        guard isPaused else { return }
        isPaused = false
        if hasPendingUpdate {
            hasPendingUpdate = false
            tx.addFunction(self)
        }
    }

    /// Stops the node for good: its slot was dropped and is being unmounted.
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
    // Entries of nodes that updated since they were queued, or were paused, are skipped.
    private var functionsToRun = UniqueArray<Entry>()

    var isEmpty: Bool { functionsToRun.isEmpty }

    mutating func enqueue(_ function: SchedulableNode, transaction: Transaction? = nil) {
        guard !function.hasPendingUpdate else { return }
        function.hasPendingUpdate = true
        // a paused node keeps the update pending, and is queued when resumed
        guard !function.isPaused else { return }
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
            guard entry.function.hasPendingUpdate, !entry.function.isPaused else { continue }
            return (entry.function, entry.transaction)
        }
        return nil
    }

    deinit {
        assert(functionsToRun.isEmpty, "pending functions dropped without being run")
    }
}
