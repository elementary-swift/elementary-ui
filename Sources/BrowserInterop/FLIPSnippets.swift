@_spi(BridgeJS) import JavaScriptKit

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
