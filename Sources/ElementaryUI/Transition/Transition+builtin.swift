/// A transition that leaves the view unchanged.
public struct IdentityTransition: Transition {
    public init() {}

    public func body(content: Content, phase: TransitionPhase) -> Content {
        content
    }
}

extension Transition where Self == IdentityTransition {
    /// A transition that leaves the view unchanged.
    public static var identity: Self { .init() }
}

/// A transition that fades the view in and out.
public struct OpacityTransition: Transition {
    public init() {}

    public func body(content: Content, phase: TransitionPhase) -> some View {
        content.opacity(phase.isIdentity ? 1 : 0)
    }
}

extension Transition where Self == OpacityTransition {
    /// A transition that fades the view in and out.
    public static var opacity: Self { .init() }

    @available(*, deprecated, renamed: "opacity")
    public static var fade: Self { .init() }
}

@available(*, deprecated, renamed: "OpacityTransition")
public typealias FadeTransition = OpacityTransition

/// A transition that scales the view in and out.
public struct ScaleTransition: Transition {
    /// The scale of the view while it is not shown.
    public var scale: Double
    public var anchor: UnitPoint

    public init(_ scale: Double, anchor: UnitPoint = .center) {
        self.scale = scale
        self.anchor = anchor
    }

    public func body(content: Content, phase: TransitionPhase) -> some View {
        content.scaleEffect(phase.isIdentity ? 1 : scale, anchor: anchor)
    }
}

extension Transition where Self == ScaleTransition {
    /// A transition that scales the view from and to zero.
    public static var scale: Self { .init(0) }

    /// A transition that scales the view from and to `scale`.
    public static func scale(_ scale: Double, anchor: UnitPoint = .center) -> Self {
        .init(scale, anchor: anchor)
    }
}

/// A transition that offsets the view by a fixed distance while it is not shown.
public struct OffsetTransition: Transition {
    public var x: Double
    public var y: Double

    public init(x: Double = 0, y: Double = 0) {
        self.x = x
        self.y = y
    }

    public func body(content: Content, phase: TransitionPhase) -> some View {
        content.offset(x: phase.isIdentity ? 0 : x, y: phase.isIdentity ? 0 : y)
    }
}

extension Transition where Self == OffsetTransition {
    /// A transition that offsets the view by `x` and `y` pixels while it is not shown.
    public static func offset(x: Double = 0, y: Double = 0) -> Self {
        .init(x: x, y: y)
    }
}

/// A transition that moves the view in from and out to an edge, by its own size.
public struct MoveTransition: Transition {
    public var edge: Edge

    public init(edge: Edge) {
        self.edge = edge
    }

    public func body(content: Content, phase: TransitionPhase) -> some View {
        content.translated(toward: edge, by: phase.isIdentity ? 0 : 1)
    }
}

extension Transition where Self == MoveTransition {
    /// A transition that moves the view in from and out to `edge`, by its own size.
    public static func move(edge: Edge) -> Self {
        .init(edge: edge)
    }
}

/// A transition that moves the view in from the leading edge and out to the
/// trailing edge, by its own size.
public struct SlideTransition: Transition {
    public init() {}

    public func body(content: Content, phase: TransitionPhase) -> some View {
        content.translated(toward: .trailing, by: phase.value)
    }
}

extension Transition where Self == SlideTransition {
    /// A transition that moves the view in from the leading edge and out to
    /// the trailing edge, by its own size.
    public static var slide: Self { .init() }
}

/// A transition that moves and fades the view in from an edge and out to the
/// opposite edge, by its own size.
public struct PushTransition: Transition {
    public var edge: Edge

    public init(edge: Edge) {
        self.edge = edge
    }

    public func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .translated(toward: edge, by: -phase.value)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

extension Transition where Self == PushTransition {
    /// A transition that moves and fades the view in from `edge` and out to
    /// the opposite edge, by its own size.
    public static func push(from edge: Edge) -> Self {
        .init(edge: edge)
    }
}

/// A transition that blurs, scales and fades the view in and out.
public struct BlurReplaceTransition: Transition {
    /// The direction of the scale when the view is inserted and removed.
    public struct Configuration: Equatable, Sendable {
        fileprivate let removalScale: Double

        /// Scales up on insertion and down on removal.
        public static var downUp: Self { .init(removalScale: 0.8) }

        /// Scales up on both insertion and removal.
        public static var upUp: Self { .init(removalScale: 1.2) }
    }

    public var configuration: Configuration

    public init(configuration: Configuration) {
        self.configuration = configuration
    }

    public func body(content: Content, phase: TransitionPhase) -> some View {
        let scale: Double =
            switch phase {
            case .willAppear: 0.8
            case .identity: 1
            case .didDisappear: configuration.removalScale
            }
        return
            content
            .blur(radius: phase.isIdentity ? 0 : 10)
            .scaleEffect(scale)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

extension Transition where Self == BlurReplaceTransition {
    /// A transition that blurs, scales and fades the view in and out.
    public static var blurReplace: Self { .init(configuration: .downUp) }

    /// A transition that blurs, scales and fades the view in and out, scaling
    /// as `configuration` describes.
    public static func blurReplace(_ configuration: BlurReplaceTransition.Configuration = .downUp) -> Self {
        .init(configuration: configuration)
    }
}

extension AnyTransition {
    /// A transition that leaves the view unchanged.
    public static var identity: AnyTransition { AnyTransition(IdentityTransition()) }

    /// A transition that fades the view in and out.
    public static var opacity: AnyTransition { AnyTransition(OpacityTransition()) }

    @available(*, deprecated, renamed: "opacity")
    public static var fade: AnyTransition { .opacity }

    /// A transition that scales the view from and to zero.
    public static var scale: AnyTransition { AnyTransition(ScaleTransition(0)) }

    /// A transition that scales the view from and to `scale`.
    public static func scale(scale: Double, anchor: UnitPoint = .center) -> AnyTransition {
        AnyTransition(ScaleTransition(scale, anchor: anchor))
    }

    /// A transition that offsets the view by `x` and `y` pixels while it is not shown.
    public static func offset(x: Double = 0, y: Double = 0) -> AnyTransition {
        AnyTransition(OffsetTransition(x: x, y: y))
    }

    /// A transition that moves the view in from and out to `edge`, by its own size.
    public static func move(edge: Edge) -> AnyTransition {
        AnyTransition(MoveTransition(edge: edge))
    }

    /// A transition that moves the view in from the leading edge and out to
    /// the trailing edge, by its own size.
    public static var slide: AnyTransition { AnyTransition(SlideTransition()) }

    /// A transition that moves and fades the view in from `edge` and out to
    /// the opposite edge, by its own size.
    public static func push(from edge: Edge) -> AnyTransition {
        AnyTransition(PushTransition(edge: edge))
    }

    /// A transition that blurs, scales and fades the view in and out.
    public static var blurReplace: AnyTransition { AnyTransition(BlurReplaceTransition(configuration: .downUp)) }

    /// A transition that blurs, scales and fades the view in and out, scaling
    /// as `configuration` describes.
    public static func blurReplace(_ configuration: BlurReplaceTransition.Configuration = .downUp) -> AnyTransition {
        AnyTransition(BlurReplaceTransition(configuration: configuration))
    }
}

private extension View {
    /// Translates toward `edge` by `fraction` of the view's own size.
    func translated(toward edge: Edge, by fraction: Double) -> some View<Tag> {
        let translation =
            switch edge {
            case .top: CSSTransform.RelativeTranslation(x: 0, y: -fraction)
            case .leading: CSSTransform.RelativeTranslation(x: -fraction, y: 0)
            case .bottom: CSSTransform.RelativeTranslation(x: 0, y: fraction)
            case .trailing: CSSTransform.RelativeTranslation(x: fraction, y: 0)
            }
        return DOMEffectView<TransformModifier, Self>(value: .relativeTranslation(translation), wrapped: self)
    }
}
