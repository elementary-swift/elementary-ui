public struct _TransactionContext: ~Copyable {
    let scheduler: Scheduler
    let currentFrameTime: Double
    private(set) var transaction: Transaction

    private(set) var pendingFunctions: PendingFunctionQueue

    init(
        scheduler: Scheduler,
        currentTime: Double,
        transaction: Transaction? = nil,
        pendingFunctions: consuming PendingFunctionQueue = .init()
    ) {
        self.pendingFunctions = pendingFunctions
        self.scheduler = scheduler
        self.currentFrameTime = currentTime
        self.transaction = transaction ?? .init()
    }

    mutating func addFunction(_ function: SchedulableNode) {
        pendingFunctions.enqueue(function, transaction: transaction)
    }

    // TODO: review this whole ordeal
    mutating func withModifiedTransaction(_ modifier: (inout Transaction) -> Void, run operation: (inout _TransactionContext) -> Void) {
        let previous = self.transaction
        modifier(&self.transaction)
        operation(&self)
        self.transaction = previous
    }

    /// Runs `operation` under a child of the current animation tracker and
    /// returns the child if `operation` started an animation.
    mutating func withChildTracker(
        _ operation: (inout _TransactionContext) -> Void
    ) -> AnimationTracker? {
        let tracker = AnimationTracker(parent: transaction._animationTracker)
        withModifiedTransaction({ $0._animationTracker = tracker }, run: operation)
        return tracker.hasOpenAnimations ? tracker : nil
    }

    consuming func drain() {
        while let (node, transaction) = pendingFunctions.next() {
            if let transaction {
                withModifiedTransaction({ $0 = transaction }, run: node.update(tx:))
            } else {
                node.update(tx: &self)
            }
        }
    }
}
