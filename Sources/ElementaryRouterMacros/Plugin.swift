import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct RouterMacrosPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        RouteMacro.self,
        PathMacro.self,
        QueryParamsMacro.self,
    ]
}
