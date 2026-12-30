final class FilterModifier: DOMElementModifier {
    typealias Value = CSSFilter.AnyFunction

    var value: CSSFilter.AnyFunction.ValueSource

    init(value: consuming Value) {
        self.value = value.makeSource()
    }

    func updateValue(_ value: consuming Value, _ tx: inout _TransactionContext) {
        switch (self.value, value) {
        case (.blur(let blur), .blur(let newBlur)):
            blur.updateValue(newBlur, &tx)
        case (.saturation(let saturation), .saturation(let newSaturation)):
            saturation.updateValue(newSaturation, &tx)
        case (.brightness(let brightness), .brightness(let newBrightness)):
            brightness.updateValue(newBrightness, &tx)
        default:
            assertionFailure("Cannot update value of different type")
        }
    }

    static func mount(_ modifiers: ModifierStack<FilterModifier>, on node: DOM.Node, _ ctx: inout _MountContext) {
        var layers: [AnyCSSAnimatedValueInstance<CSSFilter>] = []
        modifiers.forEach(.fromOutermost) { modifier in
            layers.append(modifier.value.makeInstance(&ctx))
        }
        ctx.registerUnmount(MountedStyleModifier(on: node, layers: layers, &ctx))
    }
}

extension CSSFilter.AnyFunction {
    enum ValueSource {
        case blur(CSSValueSource<CSSFilter.Blur>)
        case saturation(CSSValueSource<CSSFilter.Saturation>)
        case brightness(CSSValueSource<CSSFilter.Brightness>)

        func makeInstance(_ ctx: inout _MountContext) -> AnyCSSAnimatedValueInstance<CSSFilter> {
            switch self {
            case .blur(let value):
                AnyCSSAnimatedValueInstance(value.makeInstance(&ctx))
            case .saturation(let value):
                AnyCSSAnimatedValueInstance(value.makeInstance(&ctx))
            case .brightness(let value):
                AnyCSSAnimatedValueInstance(value.makeInstance(&ctx))
            }
        }
    }

    func makeSource() -> ValueSource {
        switch self {
        case .blur(let value):
            .blur(CSSValueSource(value: value))
        case .saturation(let value):
            .saturation(CSSValueSource(value: value))
        case .brightness(let value):
            .brightness(CSSValueSource(value: value))
        }
    }
}
