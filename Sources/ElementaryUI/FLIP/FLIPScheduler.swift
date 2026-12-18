// TODO: currently this mixed ticking along animations with creating / committing initial FLIP animations
// this should be split into two separate runs

final class FLIPScheduler {
    private var dom: DOMInteractor

    // NOTE: extend this to support css properties as well - for now it is always the bounding rect stuff
    private var scheduledAnimations: [DOM.Node: ScheduledNode] = [:]
    private var runningAnimations: [DOM.Node: GeometryAnimation] = [:]
    private var pinnedNodes: Set<DOM.Node> = []
    private var firstWindowScrollOffset: (x: Double, y: Double)? = nil
    private var isLayoutEffectScheduled = false

    init(dom: DOMInteractor) {
        self.dom = dom
    }

    func scheduleLayoutEffect(on scheduler: Scheduler) {
        guard !isLayoutEffectScheduled else { return }
        isLayoutEffectScheduled = true

        scheduler.addLayoutEffect { [self] context in
            isLayoutEffectScheduled = false
            if !scheduledAnimations.isEmpty {
                commitScheduledAnimations(context: &context)
            }
            commitDirtyAnimations(context: &context)
        }
    }

    func scheduleAnimationOf(_ nodes: [DOM.Node], inParent parentNode: DOM.Node, context: inout _TransactionContext) {
        if firstWindowScrollOffset == nil {
            storeWindowScrollOffset()
        }

        let parentRect = dom.getBoundingClientRect(parentNode)
        for node in nodes {
            guard !scheduledAnimations.keys.contains(node) else {
                logTrace("node \(node) already scheduled for animation")
                continue
            }
            // TODO: we should probably merge stuff or do something better than just ignoring repeated calls
            scheduledAnimations[node] = ScheduledNode(
                transaction: context.transaction,
                geometry: getNodeGeometry(node, scopedTo: parentRect),
                containerNode: parentNode
            )
        }
        scheduleLayoutEffect(on: context.scheduler)
    }

    func scheduleAnimationOf(_ node: DOM.Node, context: inout _TransactionContext) {
        if firstWindowScrollOffset == nil {
            storeWindowScrollOffset()
        }

        scheduledAnimations[node] = ScheduledNode(
            transaction: context.transaction,
            geometry: getNodeGeometry(node),
            containerNode: nil
        )
        scheduleLayoutEffect(on: context.scheduler)
    }

    func markAsRemoved(_ node: DOM.Node) {
        scheduledAnimations.removeValue(forKey: node)
        if scheduledAnimations.isEmpty {
            firstWindowScrollOffset = nil
        }
        pinnedNodes.remove(node)
        let running = runningAnimations.removeValue(forKey: node)
        running?.cancelAll()
    }

    func markAsLeaving(_ node: DOM.Node, context: inout _TransactionContext) {
        if scheduledAnimations[node] == nil {
            scheduleAnimationOf(node, context: &context)
        }

        if case .undoMoveAbsolute = scheduledAnimations[node]?.layoutAction {
            // the unpin is not committed yet, so the node is still pinned in the DOM
            scheduledAnimations[node]?.layoutAction = .none
            pinnedNodes.insert(node)
        } else if let rect = dom.getAbsolutePositionRect(node) {
            scheduledAnimations[node]?.layoutAction = .moveAbsolute(rect: rect)
        }
    }

    func markAsReentering(_ node: DOM.Node, context: inout _TransactionContext) {
        if scheduledAnimations[node] == nil {
            scheduleAnimationOf(node, context: &context)
        }

        if case .moveAbsolute = scheduledAnimations[node]?.layoutAction {
            scheduledAnimations[node]?.layoutAction = .none
        } else if pinnedNodes.remove(node) != nil {
            scheduledAnimations[node]?.layoutAction = .undoMoveAbsolute
        }
    }

    func commitScheduledAnimations(context: inout _CommitContext) {
        let scroll = dom.getScrollOffset()
        let firstWindowScroll = firstWindowScrollOffset ?? (x: Double(scroll.x), y: Double(scroll.y))
        self.firstWindowScrollOffset = nil

        commitPreMeasurementChanges(context: &context)

        let lastScroll = dom.getScrollOffset()
        let lastWindowScroll = (x: Double(lastScroll.x), y: Double(lastScroll.y))
        let windowScrollDelta = (x: lastWindowScroll.x - firstWindowScroll.x, y: lastWindowScroll.y - firstWindowScroll.y)

        measureLastAndCreateAnimations(windowScrollDelta: windowScrollDelta, context: &context)
    }

    private func storeWindowScrollOffset() {
        let scroll = dom.getScrollOffset()
        self.firstWindowScrollOffset = (x: Double(scroll.x), y: Double(scroll.y))
    }

    private func commitPreMeasurementChanges(context: inout _CommitContext) {

        for (node, animation) in scheduledAnimations {
            switch animation.layoutAction {
            case .none:
                // Clear DOM animations so we can measure true layout position,
                // but keep the AnimatedValue state in case we want to restore
                runningAnimations[node]?.clearDOMAnimations()
            case .moveAbsolute(let rect):
                // Moving to absolute positioning requires fully cancelling
                runningAnimations[node]?.cancelAll()
                dom.pinAbsolutePosition(node, to: rect)
                pinnedNodes.insert(node)
            case .undoMoveAbsolute:
                // Re-entering layout requires fully cancelling
                runningAnimations[node]?.cancelAll()
                dom.unpinAbsolutePosition(node)
            }
        }
    }

    private func measureLastAndCreateAnimations(windowScrollDelta: (x: Double, y: Double), context: inout _CommitContext) {
        // measures all last states and calculates all new animations

        // parent rect cache
        let parentRects: [DOM.Node: DOM.Rect] = Dictionary(
            uniqueKeysWithValues: Set(scheduledAnimations.values.compactMap { $0.containerNode })
                .compactMap { node -> (DOM.Node, DOM.Rect)? in
                    (node, dom.getBoundingClientRect(node))
                }
        )

        var pinCorrections: [(node: DOM.Node, x: Double, y: Double)] = []

        // measure all LAST states and update/create animations
        for (node, scheduled) in scheduledAnimations {
            var lastGeometry: NodeGeometry
            if let parent = scheduled.containerNode, let parentRect = parentRects[parent] {
                lastGeometry = getNodeGeometry(node, scopedTo: parentRect)
            } else {
                lastGeometry = getNodeGeometry(node)
            }

            // the pin rect is measured against offsetParent, which is not always the containing block
            if case .moveAbsolute(let rect) = scheduled.layoutAction {
                let (dx, dy, _, _) = scheduled.geometry.difference(from: lastGeometry, scrollDelta: windowScrollDelta)
                if shouldCorrectPin(dx, dy) {
                    lastGeometry.boundingClientRect.x += dx
                    lastGeometry.boundingClientRect.y += dy
                    pinCorrections.append((node, rect.x + dx, rect.y + dy))
                }
            }

            if let existingAnimation = runningAnimations[node] {
                existingAnimation.updateAnimations(
                    scheduler: self,
                    node: node,
                    first: scheduled.geometry,
                    last: lastGeometry,
                    windowScrollDelta: windowScrollDelta,
                    animation: scheduled.transaction.animation,
                    transaction: scheduled.transaction,
                    frameTime: context.currentFrameTime
                )
            } else if let animation = scheduled.transaction.animation {
                // No existing animation and we have a new animation - create
                runningAnimations[node] = GeometryAnimation(
                    scheduler: self,
                    node: node,
                    first: scheduled.geometry,
                    last: lastGeometry,
                    windowScrollDelta: windowScrollDelta,
                    animation: animation,
                    transaction: scheduled.transaction,
                    frameTime: context.currentFrameTime
                )
            }
            // else: no existing animation and no new animation requested - nothing to do
        }

        // written after all measuring so the corrections cause no extra layout
        for (node, x, y) in pinCorrections {
            dom.setStyleProperty(node, name: "left", value: "\(x)px")
            dom.setStyleProperty(node, name: "top", value: "\(y)px")
        }

        scheduledAnimations.removeAll()
    }

    private func commitDirtyAnimations(context: inout _CommitContext) {
        var removedNodes: [DOM.Node] = []
        for (node, animation) in runningAnimations {
            if animation.hasPendingCommit {
                animation.applyChanges(context: &context)
            }
            if animation.isCompleted {
                removedNodes.append(node)
            }
        }

        for node in removedNodes {
            runningAnimations.removeValue(forKey: node)
        }

        logTrace("running animations: \(runningAnimations.count)")
    }
}

private extension FLIPScheduler {

    enum NodeLayoutAction {
        case none
        case moveAbsolute(rect: DOM.Rect)
        case undoMoveAbsolute
    }

    struct ScheduledNode {
        var transaction: Transaction
        var geometry: NodeGeometry
        var containerNode: DOM.Node?
        var layoutAction: NodeLayoutAction = .none
    }

    struct NodeGeometry {
        var boundingClientRect: DOM.Rect
        var parentRect: DOM.Rect?

        var width: Double
        var height: Double

        func difference(
            from other: NodeGeometry,
            scrollDelta: (x: Double, y: Double)
        ) -> (x: Double, y: Double, width: Double, height: Double) {
            if let parentRect = parentRect, let otherParentRect = other.parentRect {
                return (
                    x: self.boundingClientRect.x - other.boundingClientRect.x - parentRect.x + otherParentRect.x,
                    y: self.boundingClientRect.y - other.boundingClientRect.y - parentRect.y + otherParentRect.y,
                    width: width - other.width,
                    height: height - other.height
                )
            } else {
                return (
                    x: self.boundingClientRect.x - other.boundingClientRect.x - scrollDelta.x,
                    y: self.boundingClientRect.y - other.boundingClientRect.y - scrollDelta.y,
                    width: width - other.width,
                    height: height - other.height
                )
            }
        }
        // NOTE: extend with transform/rotate or other stuff
    }

    final class GeometryAnimation {
        var translation: FLIPAnimation<CSSTransform.Translation>?
        var width: FLIPAnimation<CSSWidth>?
        var height: FLIPAnimation<CSSHeight>?
        /// The target geometry this animation is animating towards
        private var targetGeometry: NodeGeometry

        var isCompleted: Bool {
            translation == nil && width == nil && height == nil
        }

        var hasPendingCommit: Bool {
            translation?.hasPendingCommit == true
                || width?.hasPendingCommit == true
                || height?.hasPendingCommit == true
        }

        /// Check if this animation's target position matches (for translation)
        func targetPositionMatches(_ other: NodeGeometry) -> Bool {
            abs(targetGeometry.boundingClientRect.x - other.boundingClientRect.x) < positionEpsilon
                && abs(targetGeometry.boundingClientRect.y - other.boundingClientRect.y) < positionEpsilon
        }

        /// Check if this animation's target size matches (for width/height)
        func targetSizeMatches(_ other: NodeGeometry) -> Bool {
            abs(targetGeometry.width - other.width) < sizeEpsilon && abs(targetGeometry.height - other.height) < sizeEpsilon
        }

        init(
            scheduler: FLIPScheduler,
            node: DOM.Node,
            first: NodeGeometry,
            last: NodeGeometry,
            windowScrollDelta: (x: Double, y: Double),
            animation: Animation,
            transaction: Transaction,
            frameTime: Double
        ) {
            self.targetGeometry = first
            self.translation = nil
            self.width = nil
            self.height = nil

            updateAnimations(
                scheduler: scheduler,
                node: node,
                first: first,
                last: last,
                windowScrollDelta: windowScrollDelta,
                animation: animation,
                transaction: transaction,
                frameTime: frameTime
            )
        }

        /// Updates animations based on new geometry.
        /// - If target matches: preserves existing animation
        /// - If target changed and animation provided: creates/retargets animation
        /// - If target changed and no animation: cancels existing animation
        func updateAnimations(
            scheduler: FLIPScheduler,
            node: DOM.Node,
            first: NodeGeometry,
            last: NodeGeometry,
            windowScrollDelta: (x: Double, y: Double),
            animation: Animation?,
            transaction: Transaction,
            frameTime: Double
        ) {
            let (dx, dy, dw, dh) = first.difference(from: last, scrollDelta: windowScrollDelta)

            // Handle translation
            if !targetPositionMatches(last) {
                if animation != nil && shouldAnimateTranslation(dx, dy) {
                    if let existing = translation {
                        existing.redirect(
                            from: CSSTransform.Translation(x: dx, y: dy),
                            to: CSSTransform.Translation(x: 0, y: 0),
                            transaction: transaction,
                            frameTime: frameTime
                        )
                    } else {
                        self.translation = FLIPAnimation(
                            scheduler: scheduler,
                            node: node,
                            first: CSSTransform.Translation(x: dx, y: dy),
                            last: CSSTransform.Translation(x: 0, y: 0),
                            transaction: transaction,
                            frameTime: frameTime
                        )
                    }
                } else {
                    translation?.cancel()
                    self.translation = nil
                }
            }

            // Handle width
            if !targetSizeMatches(last) {
                if animation != nil && shouldAnimateSizeDelta(dw) {
                    if let existing = width {
                        existing.redirect(
                            to: CSSWidth(value: last.width),
                            transaction: transaction,
                            frameTime: frameTime
                        )
                    } else {
                        self.width = FLIPAnimation(
                            scheduler: scheduler,
                            node: node,
                            first: CSSWidth(value: first.width),
                            last: CSSWidth(value: last.width),
                            transaction: transaction,
                            frameTime: frameTime
                        )
                    }
                } else {
                    width?.cancel()
                    self.width = nil
                }

                if animation != nil && shouldAnimateSizeDelta(dh) {
                    if let existing = height {
                        existing.redirect(
                            to: CSSHeight(value: last.height),
                            transaction: transaction,
                            frameTime: frameTime
                        )
                    } else {
                        self.height = FLIPAnimation(
                            scheduler: scheduler,
                            node: node,
                            first: CSSHeight(value: first.height),
                            last: CSSHeight(value: last.height),
                            transaction: transaction,
                            frameTime: frameTime
                        )
                    }
                } else {
                    height?.cancel()
                    self.height = nil
                }
            }

            self.targetGeometry = last
        }

        func cancelAll() {
            logTrace("cancelling all animations for node")
            self.translation?.cancel()
            self.width?.cancel()
            self.height?.cancel()

            self.translation = nil
            self.width = nil
            self.height = nil
        }

        /// Clears DOM animations for measurement, but keeps AnimatedValue state
        func clearDOMAnimations() {
            translation?.clearForMeasurement()
            width?.clearForMeasurement()
            height?.clearForMeasurement()
        }

        func applyChanges(context: inout _CommitContext) {
            translation?.commit(context: &context)
            width?.commit(context: &context)
            height?.commit(context: &context)

            if translation?.isCompleted == true {
                self.translation = nil
            }
            if width?.isCompleted == true {
                self.width = nil
            }
            if height?.isCompleted == true {
                self.height = nil
            }
        }
    }

}

fileprivate extension FLIPScheduler {
    func getNodeGeometry(_ node: DOM.Node, scopedTo parentRect: DOM.Rect? = nil) -> NodeGeometry {
        let rect = dom.getBoundingClientRect(node)

        let width = rect.width
        let height = rect.height

        return NodeGeometry(
            boundingClientRect: rect,
            parentRect: parentRect,
            width: width,
            height: height
        )
    }
}

/// Epsilon for comparing position equality (in pixels)
private let positionEpsilon: Double = 2

/// Epsilon for comparing size equality (in pixels)
private let sizeEpsilon: Double = 2

private func shouldAnimateSizeDelta(_ ds: Double) -> Bool {
    ds > 1 || ds < -1
}

// below the 1px animation threshold, so a skipped correction would stay visible
private func shouldCorrectPin(_ dx: Double, _ dy: Double) -> Bool {
    dx > 0.5 || dx < -0.5 || dy > 0.5 || dy < -0.5
}

private func shouldAnimateTranslation(_ dx: Double, _ dy: Double) -> Bool {
    dx > 1 || dx < -1 || dy > 1 || dy < -1
}
