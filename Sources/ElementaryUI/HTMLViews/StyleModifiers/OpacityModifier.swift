final class OpacityModifier: DOMElementModifier {
    typealias Value = CSSOpacity

    var value: CSSValueSource<CSSOpacity>

    init(value: consuming Value) {
        self.value = CSSValueSource(value: value)
    }

    func updateValue(_ value: consuming Value, _ tx: inout _TransactionContext) {
        self.value.updateValue(value, &tx)
    }

    func mount(_ node: DOM.Node, in modifiers: borrowing DOMElementModifiers, _ ctx: inout _MountContext) {
        var layers: [CSSValueSource<CSSOpacity>.Instance] = []
        for index in modifiers.indices {
            guard let modifier = modifiers[index, as: OpacityModifier.key] else { continue }
            layers.append(modifier.value.makeInstance(&ctx))
        }
        ctx.registerUnmount(MountedStyleModifier(node, layers, &ctx))
    }
}
