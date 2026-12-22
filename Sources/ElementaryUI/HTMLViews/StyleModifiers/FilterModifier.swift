final class FilterModifier: DOMElementModifier {
    typealias Value = CSSFilter.AnyFunction

    let upstream: FilterModifier?

    var value: CSSFilter.AnyFunction.ValueSource

    init(value: consuming Value, upstream: borrowing DOMElementModifiers, ctx: inout _MountContext) {
        self.value = value.makeSource()
        self.upstream = upstream[FilterModifier.key]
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

    func mount(_ node: DOM.Node, _ ctx: inout _MountContext) {
        let modifier = MountedStyleModifier(node, makeLayers(&ctx), &ctx)
        ctx.registerUnmount(modifier)
    }

    private func makeLayers(_ ctx: inout _MountContext) -> [AnyCSSAnimatedValueInstance<CSSFilter>] {
        if var layers = upstream.map({ $0.makeLayers(&ctx) }) {
            layers.append(AnyCSSAnimatedValueInstance(value.makeInstance(&ctx)))
            return layers
        } else {
            return [AnyCSSAnimatedValueInstance(value.makeInstance(&ctx))]
        }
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
