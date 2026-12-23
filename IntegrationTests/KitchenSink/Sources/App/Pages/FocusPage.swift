import ElementaryUI

@View
struct FocusPage {
    var body: some View {
        DemoPage("Focus") {
            CaseGrid {
                DemoCase("focus-enum", label: "@FocusState with an enum") { FocusEnumDemo() }
                DemoCase("focus-bool", label: "@FocusState Bool") { FocusBoolDemo() }
                DemoCase("focus-inserted", label: "focus a field as it is inserted") { FocusInsertedDemo() }
                DemoCase("focus-enabled", label: "focus a field as it is enabled") { FocusEnabledDemo() }
                DemoCase("focus-swapped", label: "keep focus as fields swap") { FocusSwappedDemo() }
            }
        }
    }
}

@View
struct FocusEnumDemo {
    enum Field: Hashable, CustomStringConvertible {
        case first
        case second

        var description: String {
            switch self {
            case .first: return "first"
            case .second: return "second"
            }
        }
    }

    @State var firstText: String = "First"
    @State var secondText: String = "Second"
    @FocusState var focusedField: Field?
    @State var showDoubleBind: Bool = false

    var body: some View {
        div(.class("column")) {
            p {
                "focused: "
                output(.class("focused")) { focusedField.map { $0.description } ?? "nil" }
            }

            div(.class("row")) {
                button(.class("focus-first")) { "Focus first" }
                    .onClick { focusedField = .first }
                button(.class("focus-second")) { "Focus second" }
                    .onClick { focusedField = .second }
                button(.class("clear")) { "Clear" }
                    .onClick { focusedField = nil }
            }

            input(.type(.text), .class("first"))
                .bindValue($firstText)
                .focused($focusedField, equals: .first)

            input(.type(.text), .class("second"))
                .bindValue($secondText)
                .focused($focusedField, equals: .second)
                .onChange(of: secondText.isEmpty) {
                    if secondText.isEmpty {
                        focusedField = .first
                    }
                }

            button { showDoubleBind ? "Hide double-bind" : "Show double-bind" }
                .onClick { showDoubleBind.toggle() }

            if showDoubleBind {
                p {
                    "Also bound to .first: "
                    input(.type(.text))
                        .bindValue($firstText)
                        .focused($focusedField, equals: .first)
                }
            }
        }
    }
}

@View
struct FocusBoolDemo {
    @State var text = ""
    @FocusState var isFocused: Bool

    var body: some View {
        div(.class("column")) {
            p {
                "focused: "; output(.class("focused")) { "\(isFocused)" }
            }
            button(.class("toggle")) { "Toggle focus" }
                .onClick { isFocused.toggle() }
            input(.type(.text)).bindValue($text).focused($isFocused)
        }
    }
}

@View
struct FocusInsertedDemo {
    @State var isEditing = false
    @FocusState var isFocused: Bool

    var body: some View {
        div(.class("column")) {
            button(.class("edit")) { isEditing ? "Done" : "Edit" }
                .onClick {
                    isEditing.toggle()
                    isFocused = isEditing
                }
            if isEditing {
                input(.type(.text)).focused($isFocused)
            }
        }
    }
}

@View
struct FocusEnabledDemo {
    @State var text = ""
    @FocusState var isFocused: Bool

    var body: some View {
        div(.class("column")) {
            p { "Typing three characters disables the field." }
            input(.type(.text)).attributes(.disabled, when: text.utf8.count >= 3).bindValue($text).focused($isFocused)
            button(.class("again")) { "Again" }
                .onClick {
                    text = ""
                    isFocused = true
                }
        }
    }
}

@View
struct FocusSwappedDemo {
    @State var isSecond = false
    @FocusState var isFocused: Bool

    var body: some View {
        div(.class("column")) {
            button(.class("swap")) { "Swap" }
                .onClick {
                    withAnimation(.linear(duration: 1)) { isSecond.toggle() }
                    isFocused = true
                }
            if isSecond {
                input(.type(.text), .class("second")).focused($isFocused).transition(.opacity)
            } else {
                input(.type(.text), .class("first")).focused($isFocused).transition(.opacity)
            }
        }
    }
}
