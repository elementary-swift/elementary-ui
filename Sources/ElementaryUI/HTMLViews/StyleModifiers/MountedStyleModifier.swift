import ContainersPreview

// The conformance lives on a non-generic base: the witness table of a generic
// conformer is specialized as serialized in Embedded, which duplicates what
// its `unmount` reaches (code size).
class MountedStyleModifierBase: DependencyNode, Unmountable {
    func unmount(_ context: inout _CommitContext) {}
}

final class MountedStyleModifier<Instance: CSSAnimatedValueInstance>: MountedStyleModifierBase {
    let accessor: DOM.StyleAccessor
    var values: [Instance]

    let node: DOM.Node
    var animations: [DOM.Animation]

    var isDirty: Bool = false

    init(_ node: DOM.Node, _ layers: [Instance], _ context: inout _MountContext) {
        self.node = node
        self.accessor = context.dom.makeStyleAccessor(node, cssName: Instance.CSSValue.styleKey)
        self.values = layers
        self.animations = []
        super.init()

        for value in values {
            context.addDependency(of: self, on: value.dependencySource)
        }

        if let combined = reduceCombinedSingleValue() {
            accessor.set(combined.cssString)
        } else {
            startOrUpdateAnimations(dom: context.dom, scheduler: context.scheduler, frameTime: context.currentFrameTime)
        }
    }

    override func invalidate(_ context: inout _TransactionContext) {
        guard !isDirty else { return }
        isDirty = true
        context.scheduler.addCommitAction(updateDOMNode(_:))
    }

    func updateDOMNode(_ context: inout _CommitContext) {
        guard !values.isEmpty else { return }
        if let combined = reduceCombinedSingleValue() {
            clearAllAnimations()
            accessor.set(combined.cssString)
        } else {
            startOrUpdateAnimations(dom: context.dom, scheduler: context.scheduler, frameTime: context.currentFrameTime)
        }

        isDirty = false
        for value in values {
            value.isDirty = false
        }
    }

    override func unmount(_ context: inout _CommitContext) {
        for value in values {
            value.unmount(&context)
        }
        values.removeAll()
    }

    private func clearAllAnimations() {
        guard !animations.isEmpty else { return }
        for animation in animations {
            animation.cancel()
        }
        animations.removeAll(keepingCapacity: true)
    }

    private func startOrUpdateAnimations(dom: DOMInteractor, scheduler: Scheduler, frameTime: Double) {
        if !Instance.CSSValue.stacksByAdding {
            let layers = values
            let effect = Instance.CSSValue.combinedEffect(layers.span, at: frameTime)
            if let animation = animations.first {
                animation.update(effect)
            } else {
                animations.append(
                    dom.animateElement(node, effect) { [scheduler, values] in
                        scheduler.scheduleUpdate { context in
                            for value in values {
                                value.progressAnimation(&context)
                            }
                        }
                    }
                )
            }
            return
        }

        if animations.isEmpty {
            logTrace("starting animations")
            animations.reserveCapacity(values.count)

            for (index, value) in values.enumerated() {
                let progressAnimation = value.progressAnimation(_:)
                animations.append(
                    dom.animateElement(
                        node,
                        DOM.Animation.KeyframeEffect(value.value, isFirst: index == 0)
                    ) { [scheduler, progressAnimation] in
                        logTrace("animation finished")
                        scheduler.scheduleUpdate(progressAnimation)
                    }
                )
            }
        } else {
            assert(animations.count == values.count, "animations and values must have the same count")
            for (index, (animation, value)) in zip(animations, values).enumerated() {
                guard value.isDirty else { continue }
                logTrace("updating animation index \(index)")
                animation.update(DOM.Animation.KeyframeEffect(value.value, isFirst: index == 0))
            }
        }
    }

    private func reduceCombinedSingleValue() -> Instance.CSSValue? {
        precondition(!values.isEmpty, "values must not be empty")
        guard let first = values[0].value.singleValue else { return nil }
        var combined = first
        for layer in values.dropFirst() {
            guard let next = layer.value.singleValue else { return nil }
            combined.combineWith(next)
        }
        return combined
    }
}
