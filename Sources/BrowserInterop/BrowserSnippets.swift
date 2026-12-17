@_spi(BridgeJS) import JavaScriptKit

@JSFunction(from: .snippet("/JavaScript/dom.js"))
public func domAnimate(
    _ element: JSElement,
    _ property: String,
    _ values: [String],
    _ duration: Int,
    _ composite: JSCompositeOperation,
    _ onFinish: @escaping () -> Void
) throws(JSException) -> JSAnimation

@JSFunction(from: .snippet("/JavaScript/dom.js"))
public func domRetargetAnimation(
    _ animation: JSAnimation,
    _ property: String,
    _ values: [String],
    _ duration: Int
) throws(JSException)
