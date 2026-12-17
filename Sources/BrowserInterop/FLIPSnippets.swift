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

@JSFunction(from: .snippet("/JavaScript/flip.js"))
public func flipAbsolutePositionRect(_ element: JSElement) throws(JSException) -> JSRect?

@JSFunction(from: .snippet("/JavaScript/flip.js"))
public func flipPinAbsolutePosition(
    _ element: JSElement,
    _ x: Double,
    _ y: Double,
    _ width: Double,
    _ height: Double
) throws(JSException)

@JSFunction(from: .snippet("/JavaScript/flip.js"))
public func flipUnpinAbsolutePosition(_ element: JSElement) throws(JSException)
