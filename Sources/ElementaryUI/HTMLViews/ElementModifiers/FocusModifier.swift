final class FocusModifier<FocusValue: Hashable>: DependencyNode, DOMElementModifier {
    private var binding: Binding

    init(value: consuming Binding) {
        self.binding = value
    }

    func updateValue(_ value: consuming Binding, _ tx: inout _TransactionContext) {
        guard value.storage.registry === self.binding.storage.registry else {
            logWarning("Updating FocusState.Binding is not supported")
            return
        }

        self.binding = value
        invalidateDependents(&tx)
    }

    static func mount(_ modifiers: ModifierStack<FocusModifier>, on node: DOM.Node, _ ctx: inout _MountContext) {
        ctx.registerFocusTarget(MountedInstance(on: node, modifier: modifiers.innermost, &ctx))
    }
}

extension FocusModifier {
    struct Binding {
        let storage: FocusStateStorage<FocusValue>
        let value: FocusValue

        init(storage: FocusStateStorage<FocusValue>, value: FocusValue) {
            self.storage = storage
            self.value = value
        }

        init(storage: FocusStateStorage<FocusValue>) where FocusValue == Bool {
            self.storage = storage
            self.value = true
        }
    }
}

extension FocusModifier {
    /// A target of its `FocusState` while its slot is active.
    final class MountedInstance: DependencyNode, FocusTarget {
        private let modifier: FocusModifier
        private(set) var value: FocusValue
        private(set) var isLeaving = false
        let scheduler: Scheduler
        private let storage: FocusStateStorage<FocusValue>
        private let node: DOM.Node
        private var accessor: DOM.FocusAccessor?

        init(on node: DOM.Node, modifier: FocusModifier, _ ctx: inout _MountContext) {
            self.modifier = modifier
            self.value = modifier.binding.value
            self.storage = modifier.binding.storage
            self.node = node
            self.scheduler = ctx.scheduler
            super.init()
            ctx.addDependency(of: self, on: modifier)

            // the cycle through the accessor is broken in unmount
            self.accessor = ctx.dom.makeFocusAccessor(node) { [self] event in
                switch event {
                case .focus: storage.didFocus(self)
                case .blur: storage.didBlur(self)
                }
            }
            becomeTarget()
        }

        func focus() { accessor?.focus() }
        func blur() { accessor?.blur() }

        override func invalidate(_ tx: inout _TransactionContext) {
            let newValue = modifier.binding.value
            guard value != newValue else { return }
            storage.removeTarget(self)
            value = newValue
            if !isLeaving { becomeTarget() }
        }

        func setLeaveStatus(isLeaving: Bool) {
            guard self.isLeaving != isLeaving else { return }
            self.isLeaving = isLeaving
            if isLeaving {
                storage.removeTarget(self)
            } else {
                becomeTarget()
            }
        }

        /// Waits for the commit: the element it replaces is dropped after it mounts.
        private func becomeTarget() {
            scheduler.addCommitAction { [self] _ in
                if !isLeaving { storage.addTarget(self) }
            }
        }

        func unmount(_ context: inout _CommitContext) {
            setLeaveStatus(isLeaving: true)
            storage.didBlur(self)
            accessor.take()?.unmount(node, dom: context.dom)
        }
    }
}
