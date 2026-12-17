import ElementaryUI
import Reactivity

@View
struct StatePage {
    var body: some View {
        DemoPage("State") {
            CaseGrid {
                Group {
                    DemoCase("binding-child", label: "$state passed to a child") { BindingParentDemo() }
                    DemoCase("reactive-object", label: "@Reactive object shared by siblings") { ReactiveObjectDemo() }
                    DemoCase("reactive-ignored", label: "@ReactiveIgnored does not re-render") { ReactiveIgnoredDemo() }
                }
                Group {
                    DemoCase("environment-value", label: "environment value, nested override") { EnvironmentValueDemo() }
                    DemoCase("environment-default", label: "environment default without provider") {
                        EnvironmentValueReader()
                    }
                    DemoCase("environment-object", label: "environment object + optional") { EnvironmentObjectDemo() }
                    DemoCase("environment-object-missing", label: "optional object without provider") {
                        OptionalObjectReader()
                    }
                }
                Group {
                    DemoCase("on-change", label: "onChange(of:) old / new") { OnChangeDemo() }
                    DemoCase("on-change-initial", label: "onChange(of:initial: true)") { OnChangeInitialDemo() }
                }
            }
        }
    }
}

@View
struct BindingParentDemo {
    @State var value = 0

    var body: some View {
        div(.class("column")) {
            p {
                "parent: "; output(.class("parent")) { "\(value)" }
            }
            Stepper(value: $value)
            button(.class("reset")) { "Reset from parent" }.onClick { value = 0 }
        }
    }
}

@View
struct Stepper {
    @Binding var value: Int

    var body: some View {
        div(.class("row")) {
            button(.class("decrement")) { "-" }.onClick { value -= 1 }
            output(.class("child")) { "\(value)" }
            button(.class("increment")) { "+" }.onClick { value += 1 }
        }
    }
}

@Reactive
final class SharedModel {
    var name: String = ""
    @ReactiveIgnored var untracked: Int = 0
}

@View
struct ReactiveObjectDemo {
    @State var model = SharedModel()

    var body: some View {
        div(.class("column")) {
            input(.type(.text))
                .bindValue(#Binding(model.name))
            NameMirror(model: model)
            NameMirror(model: model)
        }
    }
}

@View
struct NameMirror {
    let model: SharedModel

    var body: some View {
        output(.class("mirror")) { model.name }
    }
}

@View
struct ReactiveIgnoredDemo {
    @State var model = SharedModel()

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button(.class("bump-ignored")) { "Bump ignored" }.onClick { model.untracked += 1 }
                button(.class("bump-tracked")) { "Bump tracked" }.onClick { model.name += "x" }
            }
            p {
                "ignored: "; output(.class("ignored")) { "\(model.untracked)" }
            }
            p {
                "tracked: "; output(.class("tracked")) { model.name }
            }
        }
    }
}

extension EnvironmentValues {
    @Entry var sampleText: String = "default"
}

@View
struct EnvironmentValueDemo {
    @State var text = "outer"

    var body: some View {
        div(.class("column")) {
            input(.type(.text)).bindValue($text)
            div(.class("outer")) {
                EnvironmentValueReader()
                div(.class("inner")) {
                    EnvironmentValueReader()
                }
                .environment(#Key(\.sampleText), "inner override")
            }
            .environment(#Key(\.sampleText), text)
        }
    }
}

@View
struct EnvironmentValueReader {
    @Environment(#Key(\.sampleText)) var text

    var body: some View {
        output { text }
    }
}

@View
struct EnvironmentObjectDemo {
    @State var model = SharedModel()

    var body: some View {
        div(.class("column")) {
            input(.type(.text)).bindValue(#Binding(model.name))
            div {
                ObjectReader()
                OptionalObjectReader()
            }
            .environment(model)
        }
    }
}

@View
struct ObjectReader {
    @Environment(SharedModel.self) var model: SharedModel

    var body: some View {
        p {
            "object: "; output(.class("object")) { model.name }
        }
    }
}

@View
struct OptionalObjectReader {
    @Environment(SharedModel.self) var model: SharedModel?

    var body: some View {
        p {
            "optional: "; output(.class("optional")) { model.map { $0.name } ?? "nil" }
        }
    }
}

@View
struct OnChangeDemo {
    @State var count = 0
    @State var log: [String] = []

    var body: some View {
        div(.class("column")) {
            button(.class("increment")) { "Increment (\(count))" }.onClick { count += 1 }
            button(.class("same")) { "Set same value" }.onClick { count = count }
            LogView(lines: log)
        }
        .onChange(of: count) { oldValue, newValue in
            log.append("\(oldValue) -> \(newValue)")
        }
    }
}

@View
struct OnChangeInitialDemo {
    @State var count = 0
    @State var log: [String] = []

    var body: some View {
        div(.class("column")) {
            button { "Increment" }.onClick { count += 1 }
            LogView(lines: log)
        }
        .onChange(of: count, initial: true) {
            log.append("count \(count)")
        }
    }
}
