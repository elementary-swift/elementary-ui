import Reactivity

// NOTE: the implementation is split up like this to improve code size
// statically splitting out the animation machinery for non-animatable views helps with that

// FIXME EMBEDDED: these typealiases work around the embedded compiler failing
// to resolve Value.Body._MountedNode directly at some use sites.
public typealias _FunctionNode<Value: __FunctionView> = __FunctionNode<
    Value,
    Value.Body._MountedNode
>

public typealias _AnimatableFunctionNode<Value: __FunctionView & Animatable> =
    __AnimatableFunctionNode<Value, Value.Body._MountedNode>

public struct __FunctionNode<
    Value: __FunctionView,
    ChildNode: ~Copyable
>: ~Copyable
where ChildNode == Value.Body._MountedNode {
    // A single reference, so that type-erased slots store the node without a box.
    private let function: SchedulableFunction<Value, ChildNode>

    init(
        value: consuming Value,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) {
        function = .mount(value, context: context, ctx: &ctx)
    }

    mutating func patch(
        _ value: consuming Value,
        tx: inout _TransactionContext
    ) {
        function.patch(value, tx: &tx)
    }
}

public struct __AnimatableFunctionNode<
    Value: __FunctionView & Animatable,
    ChildNode: ~Copyable
>: ~Copyable
where ChildNode == Value.Body._MountedNode {
    private let function: AnimatableFunction<Value, ChildNode>

    init(
        value: consuming Value,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) {
        function = .mount(value, context: context, ctx: &ctx)
    }

    mutating func patch(
        _ value: consuming Value,
        tx: inout _TransactionContext
    ) {
        function.patch(value, tx: &tx)
    }
}

class SchedulableFunction<
    Value: __FunctionView,
    MountedBody: ~Copyable
>: SchedulableNode
where MountedBody == Value.Body._MountedNode {
    final var child: MountedBody
    final var wiredValue: Value

    required init(
        child: consuming MountedBody,
        wiredValue: Value,
        depthInTree: Int,
        dependencies: consuming ReactiveTracking.AccessedDependencies?,
        scheduler: Scheduler
    ) {
        self.child = child
        self.wiredValue = wiredValue
        super.init(depthInTree: depthInTree, dependencies: dependencies, scheduler: scheduler)
    }

    final class func mount(
        _ value: consuming Value,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> Self {
        ctx.mountFunction { ctx in
            let environment = ctx.loadEnvironment {
                Value.__initializeDynamicProperties(&value, context: context)
            }

            var childContext = copy context
            childContext.functionDepth += 1

            var dependencies: ReactiveTracking.AccessedDependencies?
            let body = ReactiveTracking.track(into: &dependencies) { value.body }
            let child = Value.Body._makeNode(body, context: childContext, ctx: &ctx)

            let function = Self(
                child: child,
                wiredValue: copy value,
                depthInTree: context.functionDepth,
                dependencies: dependencies,
                scheduler: ctx.scheduler
            )
            ctx.addEnvironmentDependencies(of: function, environment)
            return function
        }
    }

    final func patch(
        _ newValue: consuming Value,
        tx: inout _TransactionContext
    ) {
        guard !Value.__areEqual(a: newValue, b: wiredValue) else {
            return
        }

        swap(&newValue, &wiredValue)
        Value.__moveDynamicProperties(from: newValue, to: &wiredValue)
        valueDidChange(tx: &tx)
    }

    /// The parent patched in a different value.
    func valueDidChange(tx: inout _TransactionContext) {
        update(tx: &tx)
    }

    override func performUpdate(tx: inout _TransactionContext) {
        let body = trackDependencies { wiredValue.body }
        Value.Body._patchNode(body, node: &child, tx: &tx)
    }
}

final class AnimatableFunction<
    Value: __FunctionView & Animatable,
    MountedBody: ~Copyable
>: SchedulableFunction<Value, MountedBody>
where MountedBody == Value.Body._MountedNode {
    var animatedValue: AnimatedValue<Value.Value>

    required init(
        child: consuming MountedBody,
        wiredValue: Value,
        depthInTree: Int,
        dependencies: consuming ReactiveTracking.AccessedDependencies?,
        scheduler: Scheduler
    ) {
        animatedValue = AnimatedValue(value: wiredValue.animatableValue)
        super.init(
            child: child,
            wiredValue: wiredValue,
            depthInTree: depthInTree,
            dependencies: dependencies,
            scheduler: scheduler
        )
    }

    override func valueDidChange(tx: inout _TransactionContext) {
        let didStartAnimation =
            animatedValue
            .setValueAndReturnIfAnimationWasStarted(
                wiredValue.animatableValue,
                transaction: tx.transaction,
                frameTime: tx.currentFrameTime
            )
        if didStartAnimation {
            tx.scheduler.registerAnimation(self)
        }
        super.valueDidChange(tx: &tx)
    }

    override func performUpdate(tx: inout _TransactionContext) {
        var value = wiredValue
        value.animatableValue = animatedValue.presentation
        let body = trackDependencies { value.body }
        Value.Body._patchNode(body, node: &child, tx: &tx)
    }

    override func progressAnimation(
        tx: inout _TransactionContext
    ) -> AnimationProgressResult {
        guard animatedValue.isAnimating else { return .completed }
        animatedValue.progressToTime(tx.currentFrameTime)
        updateForAnimation(tx: &tx)
        return animatedValue.isAnimating ? .stillRunning : .completed
    }

    // A running animation retains the box; it must not update removed content.
    override func unmount(_ context: inout _CommitContext) {
        super.unmount(&context)
        animatedValue.cancelAnimation()
    }
}
