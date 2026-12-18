struct _AnimateContainerLayoutModifier<Tag: HTMLTagDefinition>: ViewModifier {
    typealias _ResultTag = Tag
    typealias _MountedState = FLIPLayoutObserver

    var animateContainerSize: Bool

    static func _makeNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _StatefulNode<FLIPLayoutObserver, Content._MountedNode> {

        // TODO: make this nicer
        let flipScheduler = ctx.scheduler.getOrAddExtension(FLIPScheduler.self) {
            FLIPScheduler(dom: ctx.dom)
        }
        let observer = FLIPLayoutObserver(
            animateContainerSize: modifier.animateContainerSize,
            scheduler: flipScheduler
        )

        var context = copy context
        context.layoutObservers.add(observer)

        let child = Content._makeNode(content, context: context, ctx: &ctx)
        return _StatefulNode(registering: observer, child: child, ctx: &ctx)
    }

    static func _patchNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        node: inout _StatefulNode<FLIPLayoutObserver, Content._MountedNode>,
        tx: inout _TransactionContext
    ) {
        node.state.update(animateContainerSize: modifier.animateContainerSize)
        Content._patchNode(content, node: &node.child, tx: &tx)
    }
}

public extension View {
    /// Automatically animates layout changes when children are modified within an element.
    ///
    /// This modifier observes when children inside the element it's attached to are added, removed,
    /// or reordered, and automatically animates their layout transitions. It uses the FLIP
    /// (First, Last, Invert, Play) technique to create smooth animations.
    ///
    /// ```swift
    /// struct ContentView: View {
    ///     @State var items = ["Item 1", "Item 2", "Item 3"]
    ///
    ///     var body: some View {
    ///         div {
    ///             ForEach(items, id: { $0 }) { item in
    ///                 p { item }
    ///             }
    ///         }
    ///         .animateContainerLayout()
    ///     }
    /// }
    /// ```
    ///
    /// - Parameter animateContainerSize: Whether to animate changes to the container's size.
    ///   Defaults to `true`.
    /// - Returns: A view that animates layout changes when its children are modified with an animation.
    func animateContainerLayout(
        animateContainerSize: Bool = true
    ) -> some View<Self.Tag> {
        modifier(_AnimateContainerLayoutModifier<Tag>(animateContainerSize: animateContainerSize))
    }
}
