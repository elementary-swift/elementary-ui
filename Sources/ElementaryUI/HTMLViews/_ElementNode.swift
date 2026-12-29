public struct _ElementNode:
    ~Copyable
{
    private var child: UniqueAny
    private var attributes: _ElementAttributes

    @inline(never)
    init(
        tag: String,
        namespaceURI: String? = nil,
        attributes: _AttributeStorage,
        context: borrowing _ViewContext,
        ctx: inout _MountContext,
        makeChild: (borrowing _ViewContext, inout _MountContext) -> UniqueAny
    ) {
        let domNode: DOM.Node
        if let namespaceURI {
            domNode = ctx.dom.createElementNS(
                namespaceURI: namespaceURI,
                element: tag
            )
        } else {
            domNode = ctx.dom.createElement(tag)
        }

        ctx.appendStaticElement(domNode)

        self.attributes = .mount(attributes, on: domNode, modifiers: context.elementModifiers, &ctx)

        guard context.hasPendingModifiers else {
            var childCtx = ctx.childContext()
            self.child = makeChild(context, &childCtx)
            childCtx.mountInDOMNode(domNode)
            return
        }

        var childCtx = ctx.childContext()
        self.child = makeChild(context.withoutPendingModifiers(), &childCtx)
        childCtx.mountInDOMNode(domNode, layoutModifier: context.layoutModifier)

        // after the children, so the slot unmounts them first
        context.elementModifiers.mount(on: domNode, &ctx)
    }

    @inline(never)
    mutating func update(
        attributes: _AttributeStorage,
        _ context: inout _TransactionContext,
        block: (inout UniqueAny, inout _TransactionContext) -> Void
    ) {
        self.attributes.patch(attributes, context: &context)
        block(&child, &context)
    }
}

struct _ElementAttributes {
    private enum Storage {
        case inline(node: DOM.Node, lastApplied: _AttributeStorage)
        case combined(MountedAttributes)
    }

    private var storage: Storage

    private init(storage: consuming Storage) {
        self.storage = storage
    }

    static func mount(
        _ attributes: _AttributeStorage,
        on node: DOM.Node,
        modifiers: DOMElementModifiers,
        _ ctx: inout _MountContext
    ) -> Self {
        if let modifiers = modifiers.stack(of: AttributeModifier.self) {
            return Self(storage: .combined(MountedAttributes(attributes, on: node, modifiers: modifiers, &ctx)))
        }
        addHTMLAttributes(attributes, to: node, using: ctx.dom)
        return Self(storage: .inline(node: node, lastApplied: attributes))
    }

    @inline(never)
    mutating func patch(
        _ attributes: _AttributeStorage,
        context: inout _TransactionContext
    ) {
        switch storage {
        case .combined(let mounted):
            mounted.updateValue(attributes, &context)
        case .inline(let node, let lastApplied):
            guard attributes != lastApplied else { return }
            context.scheduler.addCommitAction(
                .patchAttributes(
                    node: node,
                    from: lastApplied,
                    to: attributes
                )
            )
            storage = .inline(
                node: node,
                lastApplied: attributes
            )
        }
    }
}
