import BasicContainers
import ContainersPreview
import SpanPreview

final class LayoutContainer {
    let domNode: DOM.Node
    private let layoutNodes: RigidArray<LayoutNode>
    private let layoutObserver: DOMLayoutObserver?
    private let ownsAllChildren: Bool
    private var isDirty: Bool = false

    init(
        domNode: DOM.Node,
        scheduler: Scheduler,
        layoutNodes: consuming RigidArray<LayoutNode>,
        layoutObserver: DOMLayoutObserver?,
        ownsAllChildren: Bool
    ) {
        self.domNode = domNode
        self.layoutNodes = consume layoutNodes
        self.layoutObserver = layoutObserver
        self.ownsAllChildren = ownsAllChildren
    }

    func commitInitialLayout(_ context: inout _CommitContext) {
        context.scheduler.scratch.withLayoutEntries { entries in
            var ops = LayoutPass(layoutContainer: self, entries: &entries)
            layoutNodes.collect(into: &ops, context: &context, op: .added)

            ops.drain { entries in
                for index in entries.indices {
                    context.dom.appendChild(entries[unchecked: index].reference, to: domNode)
                }
                layoutObserver?.didLayoutChildren(entries: entries.span, context: &context)
            }
        }
    }

    private func markDirty(_ tx: inout _TransactionContext) {
        guard !isDirty else { return }

        isDirty = true
        tx.scheduler.addCommitAction(.patchLayout(container: self))
        layoutObserver?.willLayoutChildren(context: &tx)
    }

    private func reportLeavingElement(_ node: DOM.Node, _ tx: inout _TransactionContext) {
        layoutObserver?.setLeaveStatus(node, isLeaving: true, context: &tx)
    }

    private func reportReenteringElement(_ node: DOM.Node, _ tx: inout _TransactionContext) {
        layoutObserver?.setLeaveStatus(node, isLeaving: false, context: &tx)
    }

    func performLayout(_ context: inout _CommitContext) {
        guard isDirty else { return }
        isDirty = false

        context.scheduler.scratch.withLayoutEntries { entries in
            var ops = LayoutPass(layoutContainer: self, entries: &entries)
            layoutNodes.collect(into: &ops, context: &context, op: .unchanged)

            let canBatchReplace = ops.canBatchReplace
            let isAllRemovals = ops.isAllRemovals
            let isAllAdditions = ops.isAllAdditions
            ops.drain { entries in
                apply(
                    entries.span,
                    batchRemove: canBatchReplace && isAllRemovals && ownsAllChildren,
                    batchAppend: canBatchReplace && isAllAdditions,
                    &context
                )
            }
        }
    }

    private func apply(
        _ entries: borrowing Span<LayoutPass.Entry>,
        batchRemove: Bool,
        batchAppend: Bool,
        _ context: inout _CommitContext
    ) {
        if batchRemove {
            context.dom.clearChildren(in: domNode)
        } else if batchAppend {
            for index in entries.indices {
                context.dom.appendChild(entries[unchecked: index].reference, to: domNode)
            }
        } else {
            var sibling: DOM.Node?
            var index = entries.count
            while index > 0 {
                index -= 1
                let entry = entries[unchecked: index]
                switch entry.op {
                case .added, .moved:
                    context.dom.insertChild(entry.reference, before: sibling, in: domNode)
                    sibling = entry.reference
                case .removed:
                    context.dom.removeChild(entry.reference, from: domNode)
                case .unchanged:
                    sibling = entry.reference
                }
            }
        }

        layoutObserver?.didLayoutChildren(entries: entries, context: &context)
    }

    struct Handle {
        private let container: LayoutContainer

        init(container: LayoutContainer) {
            self.container = container
        }

        func reportLayoutChange(_ tx: inout _TransactionContext) {
            container.markDirty(&tx)
        }

        func reportLeavingElement(_ node: DOM.Node, _ tx: inout _TransactionContext) {
            container.reportLeavingElement(node, &tx)
        }

        func reportReenteringElement(_ node: DOM.Node, _ tx: inout _TransactionContext) {
            container.reportReenteringElement(node, &tx)
        }
    }
}

enum LayoutNode {
    case elementNode(DOM.Node)
    case textNode(DOM.Node)
    case container(MountContainer)

    func collect(
        into ops: inout LayoutPass,
        context: inout _CommitContext,
        op: LayoutPass.Entry.LayoutOp
    ) {
        switch self {
        case .elementNode(let node):
            ops.append(.init(op: op, reference: node, type: .element))
        case .textNode(let node):
            ops.append(.init(op: op, reference: node, type: .text))
        case .container(let container):
            container.collect(into: &ops, context: &context, op: op)
        }
    }

    var isStatic: Bool {
        switch self {
        case .elementNode, .textNode:
            true
        case .container:
            false
        }
    }

}

/// The DOM entries of one layout pass, collected into a scratch buffer that
/// is emptied once the pass has applied them.
struct LayoutPass: ~Copyable, ~Escapable {
    private var entries: _MutableRef<UniqueArray<Entry>>
    var containerHandle: LayoutContainer.Handle

    private(set) var isAllRemovals: Bool = true
    private(set) var isAllAdditions: Bool = true

    var canBatchReplace: Bool {
        (isAllRemovals || isAllAdditions) && count > 1
    }

    @_lifetime(&entries)
    fileprivate init(layoutContainer: LayoutContainer, entries: inout UniqueArray<Entry>) {
        self.entries = _MutableRef(&entries)
        self.containerHandle = .init(container: layoutContainer)
    }

    var count: Int {
        entries.value.count
    }

    /// Hands the entries to `body`, then discards them.
    mutating func drain(_ body: (inout InputSpan<Entry>) -> Void) {
        entries.value.consumeAll(consumingWith: body)
    }

    mutating func append(_ entry: Entry) {
        entries.value.append(entry)
        isAllAdditions = isAllAdditions && entry.op == .added
        isAllRemovals = isAllRemovals && entry.op == .removed
    }

    struct Entry {
        enum NodeType {
            case element
            case text
        }

        enum LayoutOp {
            case unchanged
            case added
            case removed
            case moved
        }

        let op: LayoutOp
        let reference: DOM.Node
        let type: NodeType
    }
}

/// The layout nodes of one slot. Most slots have exactly one, which needs no allocation.
enum SlotLayoutNodes: ~Copyable {
    case one(LayoutNode)
    case many(RigidArray<LayoutNode>)

    borrowing func collect(
        into ops: inout LayoutPass,
        context: inout _CommitContext,
        op: LayoutPass.Entry.LayoutOp
    ) {
        switch self {
        case .one(let node):
            node.collect(into: &ops, context: &context, op: op)
        case .many(let nodes):
            nodes.collect(into: &ops, context: &context, op: op)
        }
    }
}

extension RigidArray where Element == LayoutNode {
    borrowing func collect(
        into ops: inout LayoutPass,
        context: inout _CommitContext,
        op: LayoutPass.Entry.LayoutOp
    ) {
        let nodes = span
        for index in nodes.indices {
            nodes[unchecked: index].collect(into: &ops, context: &context, op: op)
        }
    }

}
