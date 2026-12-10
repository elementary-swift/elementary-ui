#if ExperimentalRouter

extension RouterState {
    /// The app-wide router state: browser-backed in the browser, in-memory elsewhere.
    static let shared: RouterState = {
        #if arch(wasm32)
        return RouterState.makeBrowserState()
        #else
        assertionFailure("No router in the environment; set Router.static(url:) for server rendering, or Router.memory(url:)")
        return RouterState(location: Location("/"), backend: .memory)
        #endif
    }()
}

#endif
