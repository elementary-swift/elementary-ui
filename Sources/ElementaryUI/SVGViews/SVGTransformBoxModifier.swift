// Marks an SVG element for the TransformModifiers below it. SVG resolves transform-origin and
// percentages against the viewBox, so rotate(), scale() and translate(%) would follow the canvas, not the shape.
final class SVGTransformBoxModifier: DOMElementModifier {
    typealias Value = Void

    init(value: consuming Void, upstream: borrowing DOMElementModifiers, ctx: inout _MountContext) {}

    func updateValue(_ value: consuming Void, _ context: inout _TransactionContext) {}

    func mount(_ node: DOM.Node, _ context: inout _MountContext) {}
}
