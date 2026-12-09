// bridge-js: skip
// swift-format-ignore-file
// NOTICE: This is auto-generated code by BridgeJS from JavaScriptKit,
// DO NOT EDIT.
//
// To update this file, just rebuild your project or run
// `swift package bridge-js`.

@_spi(BridgeJS) import JavaScriptKit

@_expose(wasm, "bjs_RouterBridge_navigate")
@_cdecl("bjs_RouterBridge_navigate")
public func _bjs_RouterBridge_navigate(_ _self: UnsafeMutableRawPointer, _ urlBytes: Int32, _ urlLength: Int32) -> Int32 {
    #if arch(wasm32)
    let url = String.bridgeJSLiftParameter(urlBytes, urlLength)
    let _self = RouterBridge.bridgeJSLiftParameter(_self)
    let ret = _self.navigate(url: url)
    return ret.bridgeJSLowerReturn()
    #else
    fatalError("Only available on WebAssembly")
    #endif
}

@_expose(wasm, "bjs_RouterBridge_traverse")
@_cdecl("bjs_RouterBridge_traverse")
public func _bjs_RouterBridge_traverse(_ _self: UnsafeMutableRawPointer, _ urlBytes: Int32, _ urlLength: Int32, _ index: Int32) -> Void {
    #if arch(wasm32)
    let index = Int.bridgeJSLiftParameter(index)
    let url = String.bridgeJSLiftParameter(urlBytes, urlLength)
    let _self = RouterBridge.bridgeJSLiftParameter(_self)
    _self.traverse(url: url, index: index)
    #else
    fatalError("Only available on WebAssembly")
    #endif
}

@_expose(wasm, "bjs_RouterBridge_deinit")
@_cdecl("bjs_RouterBridge_deinit")
public func _bjs_RouterBridge_deinit(_ pointer: UnsafeMutableRawPointer) -> Void {
    #if arch(wasm32)
    Unmanaged<RouterBridge>.fromOpaque(pointer).release()
    #else
    fatalError("Only available on WebAssembly")
    #endif
}

extension RouterBridge: ConvertibleToJSValue, _BridgedSwiftHeapObject, _BridgedSwiftProtocolExportable {
    var jsValue: JSValue {
        return .object(JSObject(id: UInt32(bitPattern: _bjs_RouterBridge_wrap(Unmanaged.passRetained(self).toOpaque()))))
    }
    consuming func bridgeJSLowerAsProtocolReturn() -> Int32 {
        _bjs_RouterBridge_wrap(Unmanaged.passRetained(self).toOpaque())
    }
}

#if arch(wasm32)
@_extern(wasm, module: "ElementaryRouter", name: "bjs_RouterBridge_wrap")
fileprivate func _bjs_RouterBridge_wrap_extern(_ pointer: UnsafeMutableRawPointer) -> Int32
#else
fileprivate func _bjs_RouterBridge_wrap_extern(_ pointer: UnsafeMutableRawPointer) -> Int32 {
    fatalError("Only available on WebAssembly")
}
#endif
@inline(never) fileprivate func _bjs_RouterBridge_wrap(_ pointer: UnsafeMutableRawPointer) -> Int32 {
    return _bjs_RouterBridge_wrap_extern(pointer)
}

extension RouterBridge: BridgedSwiftGenericBridgeable {
    @_spi(BridgeJS) public static let bridgeJSTypeHandle = RouterBridge.bridgeJSMakeTypeHandle()
}

#if arch(wasm32)
@_extern(wasm, module: "ElementaryRouter", name: "bjs_routerInstall")
fileprivate func bjs_routerInstall_extern(_ bridge: UnsafeMutableRawPointer) -> Int32
#else
fileprivate func bjs_routerInstall_extern(_ bridge: UnsafeMutableRawPointer) -> Int32 {
    fatalError("Only available on WebAssembly")
}
#endif
@inline(never) fileprivate func bjs_routerInstall(_ bridge: UnsafeMutableRawPointer) -> Int32 {
    return bjs_routerInstall_extern(bridge)
}

func _$routerInstall(_ bridge: RouterBridge) throws(JSException) -> String {
    let bridgePointer = bridge.bridgeJSLowerParameter()
    let ret = bjs_routerInstall(bridgePointer)
    if let error = _swift_js_take_exception() {
        throw error
    }
    return String.bridgeJSLiftReturn(ret)
}

#if arch(wasm32)
@_extern(wasm, module: "ElementaryRouter", name: "bjs_routerBase")
fileprivate func bjs_routerBase_extern() -> Int32
#else
fileprivate func bjs_routerBase_extern() -> Int32 {
    fatalError("Only available on WebAssembly")
}
#endif
@inline(never) fileprivate func bjs_routerBase() -> Int32 {
    return bjs_routerBase_extern()
}

func _$routerBase() throws(JSException) -> String {
    let ret = bjs_routerBase()
    if let error = _swift_js_take_exception() {
        throw error
    }
    return String.bridgeJSLiftReturn(ret)
}

#if arch(wasm32)
@_extern(wasm, module: "ElementaryRouter", name: "bjs_routerCurrentIndex")
fileprivate func bjs_routerCurrentIndex_extern() -> Int32
#else
fileprivate func bjs_routerCurrentIndex_extern() -> Int32 {
    fatalError("Only available on WebAssembly")
}
#endif
@inline(never) fileprivate func bjs_routerCurrentIndex() -> Int32 {
    return bjs_routerCurrentIndex_extern()
}

func _$routerCurrentIndex() throws(JSException) -> Int {
    let ret = bjs_routerCurrentIndex()
    if let error = _swift_js_take_exception() {
        throw error
    }
    return Int.bridgeJSLiftReturn(ret)
}

#if arch(wasm32)
@_extern(wasm, module: "ElementaryRouter", name: "bjs_routerSetInterceptsLinks")
fileprivate func bjs_routerSetInterceptsLinks_extern(_ value: Int32) -> Void
#else
fileprivate func bjs_routerSetInterceptsLinks_extern(_ value: Int32) -> Void {
    fatalError("Only available on WebAssembly")
}
#endif
@inline(never) fileprivate func bjs_routerSetInterceptsLinks(_ value: Int32) -> Void {
    return bjs_routerSetInterceptsLinks_extern(value)
}

func _$routerSetInterceptsLinks(_ value: Bool) throws(JSException) -> Void {
    let valueValue = value.bridgeJSLowerParameter()
    bjs_routerSetInterceptsLinks(valueValue)
    if let error = _swift_js_take_exception() {
        throw error
    }
}

#if arch(wasm32)
@_extern(wasm, module: "ElementaryRouter", name: "bjs_routerPush")
fileprivate func bjs_routerPush_extern(_ urlWord0: Int32, _ urlWord1: Int32, _ urlWord2: Int32, _ index: Int32) -> Void
#else
fileprivate func bjs_routerPush_extern(_ urlWord0: Int32, _ urlWord1: Int32, _ urlWord2: Int32, _ index: Int32) -> Void {
    fatalError("Only available on WebAssembly")
}
#endif
@inline(never) fileprivate func bjs_routerPush(_ urlWord0: Int32, _ urlWord1: Int32, _ urlWord2: Int32, _ index: Int32) -> Void {
    return bjs_routerPush_extern(urlWord0, urlWord1, urlWord2, index)
}

func _$routerPush(_ url: String, _ index: Int) throws(JSException) -> Void {
    url.bridgeJSWithLoweredParameter { (urlWord0, urlWord1, urlWord2) in
        let indexValue = index.bridgeJSLowerParameter()
        bjs_routerPush(urlWord0, urlWord1, urlWord2, indexValue)
    }
    if let error = _swift_js_take_exception() {
        throw error
    }
}

#if arch(wasm32)
@_extern(wasm, module: "ElementaryRouter", name: "bjs_routerReplace")
fileprivate func bjs_routerReplace_extern(_ urlWord0: Int32, _ urlWord1: Int32, _ urlWord2: Int32, _ index: Int32) -> Void
#else
fileprivate func bjs_routerReplace_extern(_ urlWord0: Int32, _ urlWord1: Int32, _ urlWord2: Int32, _ index: Int32) -> Void {
    fatalError("Only available on WebAssembly")
}
#endif
@inline(never) fileprivate func bjs_routerReplace(_ urlWord0: Int32, _ urlWord1: Int32, _ urlWord2: Int32, _ index: Int32) -> Void {
    return bjs_routerReplace_extern(urlWord0, urlWord1, urlWord2, index)
}

func _$routerReplace(_ url: String, _ index: Int) throws(JSException) -> Void {
    url.bridgeJSWithLoweredParameter { (urlWord0, urlWord1, urlWord2) in
        let indexValue = index.bridgeJSLowerParameter()
        bjs_routerReplace(urlWord0, urlWord1, urlWord2, indexValue)
    }
    if let error = _swift_js_take_exception() {
        throw error
    }
}

#if arch(wasm32)
@_extern(wasm, module: "ElementaryRouter", name: "bjs_routerGo")
fileprivate func bjs_routerGo_extern(_ delta: Int32, _ silent: Int32) -> Void
#else
fileprivate func bjs_routerGo_extern(_ delta: Int32, _ silent: Int32) -> Void {
    fatalError("Only available on WebAssembly")
}
#endif
@inline(never) fileprivate func bjs_routerGo(_ delta: Int32, _ silent: Int32) -> Void {
    return bjs_routerGo_extern(delta, silent)
}

func _$routerGo(_ delta: Int, _ silent: Bool) throws(JSException) -> Void {
    let silentValue = silent.bridgeJSLowerParameter()
    let deltaValue = delta.bridgeJSLowerParameter()
    bjs_routerGo(deltaValue, silentValue)
    if let error = _swift_js_take_exception() {
        throw error
    }
}

#if arch(wasm32)
@_extern(wasm, module: "ElementaryRouter", name: "bjs_routerDidNavigate")
fileprivate func bjs_routerDidNavigate_extern(_ index: Int32, _ pathChanged: Int32, _ hashWord0: Int32, _ hashWord1: Int32, _ hashWord2: Int32) -> Void
#else
fileprivate func bjs_routerDidNavigate_extern(_ index: Int32, _ pathChanged: Int32, _ hashWord0: Int32, _ hashWord1: Int32, _ hashWord2: Int32) -> Void {
    fatalError("Only available on WebAssembly")
}
#endif
@inline(never) fileprivate func bjs_routerDidNavigate(_ index: Int32, _ pathChanged: Int32, _ hashWord0: Int32, _ hashWord1: Int32, _ hashWord2: Int32) -> Void {
    return bjs_routerDidNavigate_extern(index, pathChanged, hashWord0, hashWord1, hashWord2)
}

func _$routerDidNavigate(_ index: Int, _ pathChanged: Bool, _ hash: String) throws(JSException) -> Void {
    hash.bridgeJSWithLoweredParameter { (hashWord0, hashWord1, hashWord2) in
        let pathChangedValue = pathChanged.bridgeJSLowerParameter()
        let indexValue = index.bridgeJSLowerParameter()
        bjs_routerDidNavigate(indexValue, pathChangedValue, hashWord0, hashWord1, hashWord2)
    }
    if let error = _swift_js_take_exception() {
        throw error
    }
}

#if arch(wasm32)
@_extern(wasm, module: "bjs", name: "bjs_ElementaryRouter_register_type_handles")
fileprivate func _bjs_ElementaryRouter_register_type_handles_extern(_ base: UnsafePointer<Int32>?, _ count: Int32)

@_expose(wasm, "bjs_ElementaryRouter_register_type_handles")
public func _bjs_ElementaryRouter_register_type_handles() {
    let typeIds: [Int32] = [
        RouterBridge.bridgeJSTypeID,
    ]
    typeIds.withUnsafeBufferPointer { buffer in
        _bjs_ElementaryRouter_register_type_handles_extern(buffer.baseAddress, Int32(buffer.count))
    }
}
#endif