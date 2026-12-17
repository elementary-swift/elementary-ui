import ElementaryUI

@View
struct TransitionsPage {
    @State var isShown = true

    var body: some View {
        DemoPage("Transitions") {
            toggleButton("smooth", "smooth", .smooth)
            toggleButton("bouncy", "bouncy", .bouncy)
            toggleButton("linear", "linear 1s", .linear(duration: 1))
            toggleButton("none", "no animation", nil)
        } content: {
            CaseGrid {
                Group {
                    TransitionCase("identity", isShown: isShown, transition: .identity)
                    TransitionCase("opacity", isShown: isShown, transition: .opacity)
                    TransitionCase("scale", isShown: isShown, transition: .scale)
                    TransitionCase(
                        "scale-top-leading",
                        label: "scale(0.5, topLeading)",
                        isShown: isShown,
                        transition: .scale(0.5, anchor: .topLeading)
                    )
                    TransitionCase("offset-y", label: "offset(y: 30)", isShown: isShown, transition: .offset(y: 30))
                    TransitionCase("move-top", label: "move(.top)", isShown: isShown, transition: .move(edge: .top))
                    TransitionCase(
                        "move-trailing",
                        label: "move(.trailing)",
                        isShown: isShown,
                        transition: .move(edge: .trailing)
                    )
                }
                Group {
                    TransitionCase("slide", isShown: isShown, transition: .slide)
                    TransitionCase(
                        "push-bottom",
                        label: "push(from: .bottom)",
                        isShown: isShown,
                        transition: .push(from: .bottom)
                    )
                    TransitionCase("blur-replace", label: "blurReplace", isShown: isShown, transition: .blurReplace)
                    TransitionCase(
                        "blur-replace-up-up",
                        label: "blurReplace(.upUp)",
                        isShown: isShown,
                        transition: .blurReplace(.upUp)
                    )
                    TransitionCase(
                        "opacity-scale",
                        label: "opacity + scale",
                        isShown: isShown,
                        transition: .opacity.combined(with: .scale)
                    )
                    TransitionCase(
                        "asymmetric",
                        label: "asymmetric(move(.leading), opacity)",
                        isShown: isShown,
                        transition: .asymmetric(insertion: .move(edge: .leading), removal: .opacity)
                    )
                    TransitionCase(
                        "asymmetric-push",
                        label: "asymmetric(push(.top), push(.bottom))",
                        isShown: isShown,
                        transition: .asymmetric(insertion: .push(from: .top), removal: .push(from: .bottom))
                    )
                    TransitionCase(
                        "opacity-linear-2s",
                        label: "opacity.animation(.linear(2s))",
                        isShown: isShown,
                        transition: .opacity.animation(.linear(duration: 2))
                    )
                }
                Group {
                    TransitionCase("custom", label: "custom Transition (spin + fade)", isShown: isShown, transition: SpinTransition())
                    TransitionAnimationCase(isShown: isShown)
                }
            }
        }
    }

    private func toggleButton(_ id: String, _ label: String, _ animation: Animation?) -> some View<HTMLTag.button> {
        controlButton("toggle-\(id)", "\(isShown ? "Hide" : "Show") (\(label))") {
            withAnimation(animation) {
                isShown.toggle()
            }
        }
    }
}

struct SpinTransition: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .rotationEffect(.degrees(phase.isIdentity ? 0 : 90))
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

@View
struct TransitionAnimationCase {
    let isShown: Bool

    var body: some View {
        DemoCase("transition-animation", label: ".transition(.slide.animation(.linear(2s)))") {
            div(.class("transition-frame")) {
                if isShown {
                    div(.class("box")) {}
                        .transition(.slide.animation(.linear(duration: 2)))
                }
            }
        }
    }
}

@View
struct TransitionCase<T: Transition> {
    let id: String
    let label: String
    let isShown: Bool
    let transition: T

    init(_ id: String, label: String? = nil, isShown: Bool, transition: T) {
        self.id = id
        self.label = label ?? id
        self.isShown = isShown
        self.transition = transition
    }

    var body: some View {
        DemoCase(id, label: label) {
            div(.class("transition-frame")) {
                if isShown {
                    div(.class("box")) {}
                        .transition(transition)
                }
            }
        }
    }
}
