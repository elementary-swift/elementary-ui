@_spi(BridgeJS) import JavaScriptKit

@JS
public struct JSRect {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

@JS
public struct JSPoint {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

@JSFunction(from: .snippet("/JavaScript/dom.js"))
public func domRect(_ element: JSElement) throws(JSException) -> JSRect

@JSFunction(from: .snippet("/JavaScript/dom.js"))
public func domScrollOffset() throws(JSException) -> JSPoint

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
