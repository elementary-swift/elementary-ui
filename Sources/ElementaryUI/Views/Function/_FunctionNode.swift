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
    // a single reference, so type-erased slots store it without a box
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
    final var value: Value
    private final var mountedBody: MountedBody?

    required init(value: consuming Value, depthInTree: Int, scheduler: Scheduler) {
        self.value = value
        super.init(depthInTree: depthInTree, scheduler: scheduler)
    }

    final class func mount(
        _ value: consuming Value,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> Self {
        let function = Self(value: value, depthInTree: context.functionDepth, scheduler: ctx.scheduler)
        function.animatesWhileLeaving = context.isTransitionBody
        EnvironmentTracking.withTracking(of: function, in: &ctx) {
            Value.__initializeDynamicProperties(&function.value, context: context)
        }
        function.valueDidInitialize()

        var bodyContext = copy context
        bodyContext.functionDepth += 1
        let body = function.track { function.value.body }
        function.mountedBody = Value.Body._makeNode(body, context: bodyContext, ctx: &ctx)
        ctx.registerFunction(function)
        return function
    }

    final func patch(
        _ newValue: consuming Value,
        tx: inout _TransactionContext
    ) {
        guard !Value.__areEqual(a: newValue, b: value) else {
            return
        }

        Value.__moveDynamicProperties(from: &value, to: &newValue)
        value = newValue
        valueDidChange(tx: &tx)
    }

    func valueDidInitialize() {}

    func valueDidChange(tx: inout _TransactionContext) {
        update(tx: &tx)
    }

    override func render(tx: inout _TransactionContext) {
        let body = track { value.body }
        patchBody(body, tx: &tx)
    }

    final func patchBody(_ body: consuming Value.Body, tx: inout _TransactionContext) {
        Value.Body._patchNode(body, node: &mountedBody!, tx: &tx)
    }
}

final class AnimatableFunction<
    Value: __FunctionView & Animatable,
    MountedBody: ~Copyable
>: SchedulableFunction<Value, MountedBody>
where MountedBody == Value.Body._MountedNode {
    var animatedValue: AnimatedValue<Value.Value>

    required init(value: consuming Value, depthInTree: Int, scheduler: Scheduler) {
        animatedValue = AnimatedValue(value: value.animatableValue)
        super.init(value: value, depthInTree: depthInTree, scheduler: scheduler)
    }

    override func valueDidInitialize() {
        animatedValue.setValue(value.animatableValue)
    }

    override func valueDidChange(tx: inout _TransactionContext) {
        let didStartAnimation =
            animatedValue
            .setValueAndReturnIfAnimationWasStarted(
                value.animatableValue,
                transaction: tx.transaction,
                frameTime: tx.currentFrameTime
            )
        if didStartAnimation {
            tx.scheduler.registerAnimation(self)
        }
        super.valueDidChange(tx: &tx)
    }

    override func render(tx: inout _TransactionContext) {
        var presented = value
        presented.animatableValue = animatedValue.presentation
        let body = track { presented.body }
        patchBody(body, tx: &tx)
    }

    override func progressAnimation(
        tx: inout _TransactionContext
    ) -> AnimationProgressResult {
        guard animatedValue.isAnimating else { return .completed }
        animatedValue.progressToTime(tx.currentFrameTime)
        updateForAnimation(tx: &tx)
        return animatedValue.isAnimating ? .stillRunning : .completed
    }

    // a running animation retains the node
    override func unmount(_ context: inout _CommitContext) {
        super.unmount(&context)
        animatedValue.cancelAnimation()
    }
}
