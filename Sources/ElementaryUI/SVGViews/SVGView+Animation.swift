// Disfavored so that `<svg>`, which is both a View and an SVGView, keeps using View's.
extension SVGView {
    /// Modifies the transaction of updates to this content when the given value changes.
    @_disfavoredOverload
    public func transaction<Value: Equatable>(
        value: Value,
        _ transform: @escaping (inout Transaction) -> Void
    ) -> some SVGView<Self.Tag> {
        _ValueTransactionTransformView(wrapped: self, value: value, transform: transform)
    }

    /// Animates changes to this content when the given value changes.
    ///
    /// - Parameters:
    ///   - animation: The animation to use, or `nil` to disable animation.
    ///   - value: A value to monitor for changes.
    @_disfavoredOverload
    public func animation<Value: Equatable>(
        _ animation: Animation?,
        value: Value
    ) -> some SVGView<Self.Tag> {
        _ValueTransactionTransformView(wrapped: self, value: value, animation: animation)
    }

    /// Modifies the transaction of every update to this content.
    @_disfavoredOverload
    public func transaction(_ transform: @escaping (inout Transaction) -> Void) -> some SVGView<Self.Tag> {
        _TransactionTransformView(wrapped: self, transform: transform)
    }
}
