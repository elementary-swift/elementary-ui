struct ContainerLayoutContextModifier: ContextModifier {
    typealias MountedState = FLIPLayoutObserver

    var animateContainerSize: Bool

    static func apply(
        _ modifier: consuming Self,
        to context: inout _ViewContext,
        ctx: inout _MountContext
    ) -> MountedState {
        // TODO: make this nicer
        let flipScheduler = ctx.scheduler.getOrAddExtension(FLIPScheduler.self) {
            FLIPScheduler(dom: ctx.dom)
        }
        let observer = FLIPLayoutObserver(
            animateContainerSize: modifier.animateContainerSize,
            scheduler: flipScheduler
        )

        context.layoutObservers.add(observer)
        // unmounts before the content, which is fine: it only cancels its own animations
        ctx.registerUnmount(observer)
        return observer
    }

    static func update(
        _ modifier: consuming Self,
        state: inout MountedState,
        tx: inout _TransactionContext
    ) {
        state.update(animateContainerSize: modifier.animateContainerSize)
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
        contextModifier(ContainerLayoutContextModifier(animateContainerSize: animateContainerSize))
    }
}
