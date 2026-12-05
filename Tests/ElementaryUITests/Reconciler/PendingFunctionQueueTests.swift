import Testing

@testable import ElementaryUI

struct PendingFunctionQueueTests {
    @Test func functionsRunInTheTransactionTheyWereQueuedUnder() {
        let scheduler = Scheduler(dom: TestDOM())
        let plain = TransactionProbe(scheduler: scheduler)
        let animated = TransactionProbe(scheduler: scheduler)

        var queue = PendingFunctionQueue()
        queue.enqueue(plain)

        var context = _TransactionContext(
            scheduler: scheduler,
            currentTime: 0,
            pendingFunctions: consume queue
        )
        context.withModifiedTransaction({ $0.animation = .default }, run: { $0.addFunction(animated) })
        context.drain()

        #expect(plain.didRunAnimated == false)
        #expect(animated.didRunAnimated == true)
    }
}

private final class TransactionProbe: SchedulableNode {
    var didRunAnimated: Bool?

    init(scheduler: Scheduler) {
        super.init(depthInTree: 0, dependencies: nil, scheduler: scheduler)
    }

    override func performUpdate(tx: inout _TransactionContext) {
        didRunAnimated = tx.transaction.animation != nil
    }
}
