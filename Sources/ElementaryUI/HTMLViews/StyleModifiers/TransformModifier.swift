final class TransformModifier: DOMElementModifier {
    typealias Value = CSSTransform.AnyFunction

    var value: CSSTransform.AnyFunction.ValueSource

    init(value: consuming Value) {
        self.value = value.makeSource()
    }

    func updateValue(_ value: consuming Value, _ tx: inout _TransactionContext) {
        switch (self.value, value) {
        case (.rotation(let rotation), .rotation(let newRotation)):
            rotation.updateValue(newRotation, &tx)
        case (.translation(let translation), .translation(let newTranslation)):
            translation.updateValue(newTranslation, &tx)
        case (.relativeTranslation(let translation), .relativeTranslation(let newTranslation)):
            translation.updateValue(newTranslation, &tx)
        case (.scale(let scale), .scale(let newScale)):
            scale.updateValue(newScale, &tx)
        default:
            assertionFailure("Cannot update value of different type")
        }
    }

    func mount(_ node: DOM.Node, in modifiers: borrowing DOMElementModifiers, _ ctx: inout _MountContext) {
        var layers: [AnyCSSAnimatedValueInstance<CSSTransform>] = []
        for index in modifiers.indices {
            guard let modifier = modifiers[index, as: TransformModifier.key] else { continue }
            layers.append(AnyCSSAnimatedValueInstance(modifier.value.makeInstance(&ctx)))
        }
        ctx.registerUnmount(MountedStyleModifier(node, layers, &ctx))
    }
}

extension CSSTransform.AnyFunction {
    enum ValueSource {
        case rotation(CSSValueSource<CSSTransform.Rotation>)
        case translation(CSSValueSource<CSSTransform.Translation>)
        case relativeTranslation(CSSValueSource<CSSTransform.RelativeTranslation>)
        case scale(CSSValueSource<CSSTransform.Scale>)

        func makeInstance(_ ctx: inout _MountContext) -> AnyCSSAnimatedValueInstance<CSSTransform> {
            switch self {
            case .rotation(let value):
                AnyCSSAnimatedValueInstance(value.makeInstance(&ctx))
            case .translation(let value):
                AnyCSSAnimatedValueInstance(value.makeInstance(&ctx))
            case .relativeTranslation(let value):
                AnyCSSAnimatedValueInstance(value.makeInstance(&ctx))
            case .scale(let value):
                AnyCSSAnimatedValueInstance(value.makeInstance(&ctx))
            }
        }
    }

    func makeSource() -> ValueSource {
        switch self {
        case .rotation(let value):
            .rotation(CSSValueSource(value: value))
        case .translation(let value):
            .translation(CSSValueSource(value: value))
        case .relativeTranslation(let value):
            .relativeTranslation(CSSValueSource(value: value))
        case .scale(let value):
            .scale(CSSValueSource(value: value))
        }
    }
}
