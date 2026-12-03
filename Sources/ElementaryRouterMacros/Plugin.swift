import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct RouterMacrosPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        RoutesMacro.self,
        PathMacro.self,
        QueryParamsMacro.self,
    ]
}
