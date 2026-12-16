import ElementaryUI

@View
struct TransitionsView {
    @State var isShown = true

    var body: some View {
        div {
            h3 { "Transitions" }

            div(.style(["display": "flex", "gap": "16px", "flex-wrap": "wrap"])) {
                Group {
                    TransitionTile(label: "identity", isShown: isShown, transition: .identity)
                    TransitionTile(label: "opacity", isShown: isShown, transition: .opacity)
                    TransitionTile(label: "scale", isShown: isShown, transition: .scale)
                    TransitionTile(label: "scale(0.5, topLeading)", isShown: isShown, transition: .scale(0.5, anchor: .topLeading))
                    TransitionTile(label: "offset(y: 30)", isShown: isShown, transition: .offset(y: 30))
                    TransitionTile(label: "move(.top)", isShown: isShown, transition: .move(edge: .top))
                    TransitionTile(label: "move(.trailing)", isShown: isShown, transition: .move(edge: .trailing))
                    TransitionTile(label: "slide", isShown: isShown, transition: .slide)
                    TransitionTile(label: "push(from: .bottom)", isShown: isShown, transition: .push(from: .bottom))
                    TransitionTile(label: "blurReplace", isShown: isShown, transition: .blurReplace)
                    TransitionTile(label: "blurReplace(.upUp)", isShown: isShown, transition: .blurReplace(.upUp))
                }
                TransitionTile(label: "opacity + scale", isShown: isShown, transition: .opacity.combined(with: .scale))
                TransitionTile(
                    label: "asymmetric",
                    isShown: isShown,
                    transition: .asymmetric(insertion: .move(edge: .leading), removal: .opacity)
                )
                TransitionTile(label: "opacity, 2s linear", isShown: isShown, transition: .opacity.animation(.linear(duration: 2)))
            }

            div(.style(["display": "flex", "gap": "8px", "margin-top": "8px"])) {
                toggleButton("smooth", .smooth)
                toggleButton("bouncy", .bouncy)
                toggleButton("linear 1s", .linear(duration: 1))
                toggleButton("no animation", nil)
            }
        }
    }

    private func toggleButton(_ label: String, _ animation: Animation?) -> some View<HTMLTag.button> {
        button { "\(isShown ? "Hide" : "Show") (\(label))" }
            .onClick { _ in
                withAnimation(animation) {
                    isShown.toggle()
                }
            }
    }
}

@View
struct TransitionTile<T: Transition> {
    let label: String
    let isShown: Bool
    let transition: T

    var body: some View {
        div(.style(["display": "flex", "flex-direction": "column", "gap": "4px"])) {
            div(
                .style([
                    "position": "relative", "width": "96px", "height": "72px", "overflow": "hidden",
                    "border": "1px dashed #bbb",
                ])
            ) {
                if isShown {
                    div(.style(["position": "absolute", "inset": "0", "background": "#2a7ae3"])) {}
                        .transition(transition)
                }
            }
            small { label }
        }
    }
}
