import JavaScriptKit

@JSFunction(from: .snippet("/Browser/JavaScript/router.js"))
func routerInstall(_ bridge: RouterBridge) throws(JSException) -> String

@JSFunction(from: .snippet("/Browser/JavaScript/router.js"))
func routerBase() throws(JSException) -> String

@JSFunction(from: .snippet("/Browser/JavaScript/router.js"))
func routerCurrentIndex() throws(JSException) -> Int

@JSFunction(from: .snippet("/Browser/JavaScript/router.js"))
func routerSetInterceptsLinks(_ value: Bool) throws(JSException)

@JSFunction(from: .snippet("/Browser/JavaScript/router.js"))
func routerPush(_ url: String, _ index: Int) throws(JSException)

@JSFunction(from: .snippet("/Browser/JavaScript/router.js"))
func routerReplace(_ url: String, _ index: Int) throws(JSException)

@JSFunction(from: .snippet("/Browser/JavaScript/router.js"))
func routerGo(_ delta: Int, _ silent: Bool) throws(JSException)

@JSFunction(from: .snippet("/Browser/JavaScript/router.js"))
func routerDidNavigate(_ index: Int, _ pathChanged: Bool, _ hash: String) throws(JSException)

/// Receives navigation events from the browser.
@JS
final class RouterBridge {
    // Closures keep this type free of router types, which compile out without the trait.
    var onNavigate: (String) -> Bool = { _ in false }
    var onTraverse: (String, Int) -> Void = { _, _ in }

    init() {}

    /// A same-origin link was clicked. Returns whether the router handles it.
    @JS
    func navigate(url: String) -> Bool {
        onNavigate(url)
    }

    /// The browser moved through the history (back/forward).
    @JS
    func traverse(url: String, index: Int) {
        onTraverse(url, index)
    }
}

#if ExperimentalRouter

import _UTF8Internals

// The router has already committed the location, so a failed history update is reported, not undone.
private func reportingErrors(_ body: () throws(JSException) -> Void) {
    do {
        try body()
    } catch {
        print("ElementaryRouter: browser history update failed: \(error.description)")
    }
}

extension RouterState {
    static func makeBrowserState() -> RouterState {
        let bridge = RouterBridge()
        let url: String
        let index: Int
        let base: BasePath
        do {
            url = try routerInstall(bridge)
            index = try routerCurrentIndex()
            base = BasePath(try routerBase())
        } catch {
            print("ElementaryRouter: browser history unavailable, using an in-memory history: \(error.description)")
            return RouterState(location: Location("/"), backend: .memory)
        }

        let driver = BrowserHistoryDriver(
            push: { url, index in reportingErrors { () throws(JSException) in try routerPush(url, index) } },
            replace: { url, index in reportingErrors { () throws(JSException) in try routerReplace(url, index) } },
            go: { delta, silent in reportingErrors { () throws(JSException) in try routerGo(delta, silent) } },
            setInterceptsLinks: { value in reportingErrors { () throws(JSException) in try routerSetInterceptsLinks(value) } },
            didNavigate: { index, pathChanged, hash in
                reportingErrors { () throws(JSException) in try routerDidNavigate(index, pathChanged, hash) }
            }
        )

        let location = Location(base.strip(url) ?? url)
        let state = RouterState(location: location, backend: .browser(driver), base: base)
        state.index = index
        if !base.url(for: location).utf8Equals(url) { driver.replace(base.url(for: location), index) }
        bridge.onNavigate = { url in
            guard let url = base.strip(url) else { return false }
            state.navigate(to: Location(url), kind: .push)
            return true
        }
        bridge.onTraverse = { url, index in
            let location = Location(base.strip(url) ?? url)
            state.browserDidTraverse(to: location, index: index)
            // the browser shows the URL as written; show the normal form of the entry it arrived at
            let normalURL = base.url(for: location)
            if state.location == location, !normalURL.utf8Equals(url) { driver.replace(normalURL, state.index) }
        }
        return state
    }
}

#endif
