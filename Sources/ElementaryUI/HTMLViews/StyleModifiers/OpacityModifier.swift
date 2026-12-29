final class OpacityModifier: DOMElementModifier {
    typealias Value = CSSOpacity

    var value: CSSValueSource<CSSOpacity>

    init(value: consuming Value) {
        self.value = CSSValueSource(value: value)
    }

    func updateValue(_ value: consuming Value, _ tx: inout _TransactionContext) {
        self.value.updateValue(value, &tx)
    }

    static func mount(_ modifiers: ModifierStack<OpacityModifier>, on node: DOM.Node, _ ctx: inout _MountContext) {
        var layers: [CSSValueSource<CSSOpacity>.Instance] = []
        modifiers.forEach(.fromOutermost) { modifier in
            layers.append(modifier.value.makeInstance(&ctx))
        }
        ctx.registerUnmount(MountedStyleModifier(on: node, layers: layers, &ctx))
    }
}
