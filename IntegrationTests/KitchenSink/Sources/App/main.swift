import ElementaryUI
import JavaScriptEventLoop

JavaScriptEventLoop.installGlobalExecutor()

Application(AppView()).mount(in: "#app")
