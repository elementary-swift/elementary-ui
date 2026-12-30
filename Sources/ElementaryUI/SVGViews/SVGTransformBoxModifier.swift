// SVG resolves transform-origin against the viewBox and defaults it to 0 0, so rotate() and scale() would pivot on the canvas corner.
final class SVGTransformBoxModifier: DOMElementModifier {
    typealias Value = Void

    init(value: consuming Void) {}

    func updateValue(_ value: consuming Void, _ tx: inout _TransactionContext) {}

    static func mount(_ modifiers: ModifierStack<SVGTransformBoxModifier>, on node: DOM.Node, _ ctx: inout _MountContext) {
        ctx.dom.setStyleProperty(node, name: "transform-box", value: "fill-box")
        ctx.dom.setStyleProperty(node, name: "transform-origin", value: "50% 50%")
    }
}
