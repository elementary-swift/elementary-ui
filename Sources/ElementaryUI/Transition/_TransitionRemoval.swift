import BasicContainers

/// Keeps a removed structural slot alive until its transitions have finished.
final class _TransitionRemoval: _PendingRemoval {
    private let transitionElements: [_TransitionElement]
    private let nestedRemovals: [_PendingRemoval]
    private let leavingDOMNodes: [DOM.Node]
    private let handle: LayoutContainer.Handle?
    private var inertDOMNodes: [DOM.Node] = []

    private var isExiting: Bool
    private var isCancelled = false

    private init(
        targets: _TransitionRemovalTargets,
        nestedRemovals: [_PendingRemoval],
        handle: LayoutContainer.Handle?,
        isExiting: Bool
    ) {
        self.transitionElements = targets.transitionElements
        self.nestedRemovals = nestedRemovals
        self.leavingDOMNodes = targets.leavingDOMNodes
        self.handle = handle
        self.isExiting = isExiting
    }

    override class func begin(
        for slot: borrowing MountContainer.Slot,
        handle: LayoutContainer.Handle?,
        tx: inout _TransactionContext
    ) -> _PendingRemoval? {
        var targets = _TransitionRemovalTargets()
        targets.collect(slot: slot)
        let nestedRemovals = targets.nestedRemovals.filter { !$0.isComplete }

        let exit =
            targets.transitionElements.isEmpty
            ? nil
            : tx.withChildTracker { tx in
                for element in targets.transitionElements {
                    element.patchPhase(.didDisappear, tx: &tx)
                }
            }
        guard exit != nil || !nestedRemovals.isEmpty else { return nil }

        let removal = _TransitionRemoval(
            targets: targets,
            nestedRemovals: nestedRemovals,
            handle: handle,
            isExiting: exit != nil
        )
        exit?.addAnimationCompletion(criteria: .removed) { [removal, scheduler = tx.scheduler] in
            removal.exitCompleted(scheduler: scheduler)
        }
        removal.reportLeavingDOMNodes(tx: &tx)
        removal.makeLeavingDOMNodesInert(tx: &tx)
        return removal
    }

    override var isComplete: Bool {
        isCancelled || (!isExiting && nestedRemovals.allSatisfy { $0.isComplete })
    }

    override func cancel(tx: inout _TransactionContext) {
        guard !isCancelled else { return }
        isCancelled = true

        for removal in nestedRemovals {
            removal.cancel(tx: &tx)
        }
        for element in transitionElements {
            element.patchPhase(.identity, tx: &tx)
        }
        for node in leavingDOMNodes {
            handle?.reportReenteringElement(node, &tx)
        }
        restoreInertness(tx: &tx)
    }

    private func reportLeavingDOMNodes(tx: inout _TransactionContext) {
        for node in leavingDOMNodes {
            handle?.reportLeavingElement(node, &tx)
        }
    }

    private func makeLeavingDOMNodesInert(tx: inout _TransactionContext) {
        guard !leavingDOMNodes.isEmpty else { return }
        tx.scheduler.addCommitAction { [self] context in
            for node in leavingDOMNodes {
                // `inert` has no effect on SVG elements.
                context.dom.setStyleProperty(node, name: "pointer-events", value: "none")
                if !context.dom.hasAttribute(node, name: "inert") {
                    context.dom.setAttribute(node, name: "inert", value: "")
                    inertDOMNodes.append(node)
                }
            }
        }
    }

    /// Removes `inert` where the exit added it, keeping any the content set itself.
    private func restoreInertness(tx: inout _TransactionContext) {
        guard !leavingDOMNodes.isEmpty else { return }
        tx.scheduler.addCommitAction { [self] context in
            for node in leavingDOMNodes {
                context.dom.removeStyleProperty(node, name: "pointer-events")
            }
            for node in inertDOMNodes {
                context.dom.removeAttribute(node, name: "inert")
            }
            inertDOMNodes.removeAll()
        }
    }

    private func exitCompleted(scheduler: Scheduler) {
        guard !isCancelled else { return }
        isExiting = false

        // Completion callbacks run outside reconciliation. Re-enter through the
        // scheduler so the owning container can promote this leaving slot.
        scheduler.scheduleUpdate { [handle] tx in
            tx.withModifiedTransaction({
                $0.animation = nil; $0.disablesAnimation = true
            }) { tx in
                handle?.reportLayoutChange(&tx)
            }
        }
    }
}

private struct _TransitionRemovalTargets {
    var transitionElements: [_TransitionElement] = []
    var nestedRemovals: [_PendingRemoval] = []
    var leavingDOMNodes: [DOM.Node] = []

    mutating func collect(
        slot: borrowing MountContainer.Slot
    ) {
        slot.registrations.collectTransitions(into: &transitionElements)
        slot.layoutNodes.collectTransitionRemovalTargets(into: &self)
    }
}

private extension MountContainer {
    func collectTransitionRemovalTargets(
        into targets: inout _TransitionRemovalTargets
    ) {
        forEachLiveSlot { slot in
            if let removal = slot.pendingRemoval {
                // A nested removal already owns its transition elements. The
                // parent waits for it instead of starting them a second time.
                targets.nestedRemovals.append(removal)
            } else {
                targets.collect(slot: slot)
            }
        }
    }
}

private extension LayoutNode {
    func collectTransitionRemovalTargets(
        into targets: inout _TransitionRemovalTargets
    ) {
        switch self {
        case .elementNode(let node):
            targets.leavingDOMNodes.append(node)
        case .textNode:
            break
        case .container(let container):
            container.collectTransitionRemovalTargets(into: &targets)
        }
    }
}

private extension SlotLayoutNodes {
    borrowing func collectTransitionRemovalTargets(
        into targets: inout _TransitionRemovalTargets
    ) {
        switch self {
        case .one(let node):
            node.collectTransitionRemovalTargets(into: &targets)
        case .many(let nodes):
            nodes.collectTransitionRemovalTargets(into: &targets)
        }
    }
}

private extension RigidArray where Element == LayoutNode {
    borrowing func collectTransitionRemovalTargets(
        into targets: inout _TransitionRemovalTargets
    ) {
        let nodes = span
        for index in nodes.indices {
            nodes[unchecked: index]
                .collectTransitionRemovalTargets(into: &targets)
        }
    }
}
