import JavaScriptKit

@JSFunction(from: .snippet("/Browser/JavaScript/router.js"))
func routerInstall(_ bridge: RouterBridge) throws(JSException) -> String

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
func routerDidNavigate(_ kind: String, _ index: Int, _ pathChanged: Bool, _ hash: String) throws(JSException)

/// Receives navigation events from the browser.
@JS
final class RouterBridge {
    // Closures keep this type free of router types, which compile out without the trait.
    var onNavigate: (String) -> Void = { _ in }
    var onTraverse: (String, Int) -> Void = { _, _ in }

    init() {}

    /// A same-origin link was clicked.
    @JS
    func navigate(url: String) {
        onNavigate(url)
    }

    /// The browser moved through the history (back/forward).
    @JS
    func traverse(url: String, index: Int) {
        onTraverse(url, index)
    }
}

#if ExperimentalRouter

extension RouterState {
    static func makeBrowserState() -> RouterState {
        let bridge = RouterBridge()
        let url: String
        let index: Int
        do {
            url = try routerInstall(bridge)
            index = try routerCurrentIndex()
        } catch {
            return RouterState(location: Location("/"), backend: .memory)
        }

        let driver = BrowserHistoryDriver(
            push: { url, index in _ = try? routerPush(url, index) },
            replace: { url, index in _ = try? routerReplace(url, index) },
            go: { delta, silent in _ = try? routerGo(delta, silent) },
            setInterceptsLinks: { value in _ = try? routerSetInterceptsLinks(value) },
            didNavigate: { kind, index, pathChanged, hash in
                let name =
                    switch kind {
                    case .push: "push"
                    case .replace: "replace"
                    case .traverse: "traverse"
                    }
                _ = try? routerDidNavigate(name, index, pathChanged, hash)
            }
        )

        let state = RouterState(location: Location(url), backend: .browser(driver))
        state.index = index
        bridge.onNavigate = { url in state.navigate(to: Location(url), kind: .push) }
        bridge.onTraverse = { url, index in state.browserDidTraverse(to: Location(url), index: index) }
        return state
    }
}

#endif
