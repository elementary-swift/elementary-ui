final class OpacityModifier: DOMElementModifier {
    typealias Value = CSSOpacity

    let upstream: OpacityModifier?

    var value: CSSValueSource<CSSOpacity>

    init(value: consuming Value, upstream: borrowing DOMElementModifiers, ctx: inout _MountContext) {
        self.value = CSSValueSource(value: value)
        self.upstream = upstream[OpacityModifier.key]
    }

    func updateValue(_ value: consuming Value, _ tx: inout _TransactionContext) {
        self.value.updateValue(value, &tx)
    }

    func mount(_ node: DOM.Node, _ ctx: inout _MountContext) {
        let modifier = MountedStyleModifier(node, makeLayers(&ctx), &ctx)
        ctx.registerUnmount(modifier)
    }

    private func makeLayers(_ ctx: inout _MountContext) -> [CSSValueSource<CSSOpacity>.Instance] {
        if var layers = upstream.map({ $0.makeLayers(&ctx) }) {
            layers.append(value.makeInstance(&ctx))
            return layers
        } else {
            return [value.makeInstance(&ctx)]
        }
    }
}
