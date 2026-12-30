final class FLIPLayoutModifier: DOMLayoutModifier {
    var animateContainerSize: Bool

    init(animateContainerSize: Bool) {
        self.animateContainerSize = animateContainerSize
        super.init()
    }

    override func mount(on node: DOM.Node, _ ctx: inout _MountContext) -> DOMLayoutObserver {
        let scheduler = ctx.scheduler.getOrAddExtension(FLIPScheduler.self) {
            FLIPScheduler(dom: ctx.dom)
        }
        let observer = FLIPLayoutObserver(node, modifier: self, scheduler: scheduler)
        ctx.registerUnmount(observer)
        return observer
    }
}

final class FLIPLayoutObserver: DOMLayoutObserver, Unmountable {
    private let container: DOM.Node
    private var activeChildNodes: [DOM.Node] = []
    private var outOfBandLeavingNodes: [DOM.Node] = []
    private let modifier: FLIPLayoutModifier
    private let scheduler: FLIPScheduler

    init(_ container: DOM.Node, modifier: FLIPLayoutModifier, scheduler: FLIPScheduler) {
        self.container = container
        self.modifier = modifier
        self.scheduler = scheduler
        super.init()
    }

    override func willLayoutChildren(context: inout _TransactionContext) {
        guard !context.transaction.shouldSkipFLIP else {
            logTrace("skipping FLIP for children of \(container) because transaction should skip FLIP")
            return
        }

        var scheduledNodes = activeChildNodes
        if !outOfBandLeavingNodes.isEmpty {
            scheduledNodes.reserveCapacity(activeChildNodes.count + outOfBandLeavingNodes.count)
            for leaving in outOfBandLeavingNodes where !activeChildNodes.contains(where: { $0 == leaving }) {
                scheduledNodes.append(leaving)
            }
        }

        scheduler.scheduleAnimationOf(scheduledNodes, inParent: container, context: &context)

        if modifier.animateContainerSize {
            scheduler.scheduleAnimationOf(container, context: &context)
        }
    }

    override func setLeaveStatus(_ node: DOM.Node, isLeaving: Bool, context: inout _TransactionContext) {
        logTrace("setting leave status for node \(node) to \(isLeaving)")
        if isLeaving {
            if !outOfBandLeavingNodes.contains(where: { $0 == node }) {
                outOfBandLeavingNodes.append(node)
            }
            scheduler.markAsLeaving(node, context: &context)
        } else {
            outOfBandLeavingNodes.removeAll { $0 == node }
            scheduler.markAsReentering(node, context: &context)
        }
    }

    override func didLayoutChildren(entries: borrowing Span<LayoutPass.Entry>, context: inout _CommitContext) {
        activeChildNodes.removeAll(keepingCapacity: true)
        activeChildNodes.reserveCapacity(entries.count)

        for index in entries.indices {
            let entry = entries[unchecked: index]
            guard entry.type == .element else { continue }

            switch entry.op {
            case .added, .unchanged, .moved:
                activeChildNodes.append(entry.reference)
                outOfBandLeavingNodes.removeAll { $0 == entry.reference }
            case .removed:
                scheduler.markAsRemoved(entry.reference)
                outOfBandLeavingNodes.removeAll { $0 == entry.reference }
            }
        }
    }

    func unmount(_ context: inout _CommitContext) {
        var seen: Set<DOM.Node> = []
        for node in activeChildNodes where seen.insert(node).inserted {
            scheduler.markAsRemoved(node)
        }
        for node in outOfBandLeavingNodes where seen.insert(node).inserted {
            scheduler.markAsRemoved(node)
        }
        activeChildNodes = []
        outOfBandLeavingNodes = []
    }
}

private extension Transaction {
    var shouldSkipFLIP: Bool {
        // the animation tick and the removal of a finished transition run like this;
        // their siblings already moved when the removal began
        disablesAnimation && animation == nil
    }
}
