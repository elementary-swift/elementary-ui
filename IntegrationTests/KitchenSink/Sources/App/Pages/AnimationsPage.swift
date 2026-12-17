import ElementaryUI
import _ElementaryMath

@View
struct AnimationsPage {
    @State var isOn = false

    var body: some View {
        DemoPage("Animations") {
            controlButton("toggle", isOn ? "Back" : "Go") { isOn.toggle() }
        } content: {
            h2 { "Curves" }
            p { "Each dot animates with .animation(_:value:) when the page toggle changes." }
            CaseGrid {
                Group {
                    CurveCase("linear", .linear(duration: 1), isOn: isOn)
                    CurveCase("ease-in", .easeIn(duration: 1), isOn: isOn)
                    CurveCase("ease-out", .easeOut(duration: 1), isOn: isOn)
                    CurveCase("ease-in-out", .easeInOut(duration: 1), isOn: isOn)
                    CurveCase("bezier", .bezier(x1: 0.7, y1: 0, x2: 0.3, y2: 1, duration: 1), isOn: isOn)
                }
                Group {
                    CurveCase("smooth", .smooth, isOn: isOn)
                    CurveCase("snappy", .snappy, isOn: isOn)
                    CurveCase("bouncy", .bouncy, isOn: isOn)
                    CurveCase("custom-steps", Animation(StepsAnimation(steps: 4, duration: 1)), isOn: isOn)
                }
                Group {
                    CurveCase("delay", .linear(duration: 0.5).delay(1), isOn: isOn)
                    CurveCase("speed", .linear(duration: 2).speed(4), isOn: isOn)
                }
            }
            h2 { "Transactions" }
            CaseGrid {
                DemoCase("completion", label: "withAnimation completion") { CompletionDemo() }
                DemoCase("disables-animation", label: "disablesAnimation beats .animation(_:value:)") { DisablesAnimationDemo() }
                DemoCase("transaction-modifier", label: ".transaction { $0.animation = nil }") { TransactionModifierDemo() }
                DemoCase("retarget", label: "interrupting a spring") { RetargetDemo() }
            }
            h2 { "Animatable and phases" }
            CaseGrid {
                DemoCase("animatable", label: "custom Animatable") { AnimatableDemo() }
                DemoCase("phase-loop", label: "PhaseAnimator, looping") {
                    PhaseAnimator([false, true]) { highlighted in
                        div(.class("dot")) {}
                            .scaleEffect(highlighted ? 1.4 : 0.8)
                            .opacity(highlighted ? 1 : 0.5)
                    } animation: { _ in
                        .easeInOut(duration: 0.8)
                    }
                }
                DemoCase("phase-trigger", label: "phaseAnimator(trigger:)") { PhaseTriggerDemo() }
            }
        }
    }
}

@View
struct PhaseTriggerDemo {
    @State var trigger = 0

    var body: some View {
        div(.class("row")) {
            button { "Trigger" }.onClick { trigger += 1 }
            div(.class("dot")) {}
                .phaseAnimator([0, 1, 2], trigger: trigger) { content, phase in
                    content
                        .offset(y: phase == 1 ? -20 : 0)
                        .scaleEffect(phase == 2 ? 1.5 : 1)
                } animation: { _ in
                    .bouncy(duration: 0.4)
                }
        }
    }
}

@View
struct CurveCase {
    let id: String
    let animation: Animation
    let isOn: Bool

    init(_ id: String, _ animation: Animation, isOn: Bool) {
        self.id = id
        self.animation = animation
        self.isOn = isOn
    }

    var body: some View {
        DemoCase("curve-\(id)", label: id) {
            Track(x: isOn ? 120 : 0)
                .animation(animation, value: isOn)
        }
    }
}

@View
struct Track {
    let x: Double

    var body: some View<HTMLTag.div> {
        div(.class("track")) {
            div(.class("dot")) {}
                .offset(x: x)
        }
    }
}

/// Jumps toward the target in `steps` equal increments.
struct StepsAnimation: CustomAnimation {
    let steps: Int
    let duration: Double

    func animate(value: AnimatableVector, time: Double, context: inout AnimationContext) -> AnimatableVector? {
        guard time < duration else { return nil }
        return value * (Double(Int(time / duration * Double(steps))) / Double(steps))
    }
}

@View
struct CompletionDemo {
    @State var isOn = false
    @State var log: [String] = []

    var body: some View {
        div(.class("column")) {
            button(.class("run")) { "Run" }
                .onClick {
                    log.append("start")
                    withAnimation(.linear(duration: 0.5)) {
                        isOn.toggle()
                    } completion: {
                        log.append("done")
                    }
                }
            Track(x: isOn ? 120 : 0)
            LogView(lines: log)
        }
    }
}

@View
struct DisablesAnimationDemo {
    @State var isOn = false

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button(.class("animated")) { "Animated" }.onClick { isOn.toggle() }
                button(.class("disabled")) { "Disabled" }
                    .onClick {
                        var transaction = Transaction()
                        transaction.disablesAnimation = true
                        withTransaction(transaction) { isOn.toggle() }
                    }
            }
            Track(x: isOn ? 120 : 0)
                .animation(.linear(duration: 1), value: isOn)
        }
    }
}

@View
struct TransactionModifierDemo {
    @State var isOn = false

    var body: some View {
        div(.class("column")) {
            button(.class("run")) { "Toggle with animation" }
                .onClick { withAnimation(.linear(duration: 1)) { isOn.toggle() } }
            Track(x: isOn ? 120 : 0)
                .attributes(.class("animated"))
            Track(x: isOn ? 120 : 0)
                .attributes(.class("instant"))
                .transaction { $0.animation = nil }
        }
    }
}

@View
struct RetargetDemo {
    @State var x = 0.0

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button(.class("right")) { "Right" }.onClick { withAnimation(.smooth(duration: 1)) { x = 120 } }
                button(.class("middle")) { "Middle" }.onClick { withAnimation(.smooth(duration: 1)) { x = 60 } }
                button(.class("left")) { "Left" }.onClick { withAnimation(.smooth(duration: 1)) { x = 0 } }
            }
            Track(x: x)
        }
    }
}

@View
struct AnimatableDemo {
    @State var angle: Double = 0

    var body: some View {
        div(.class("column")) {
            button(.class("run")) { "Quarter turn" }
                .onClick { withAnimation(.smooth) { angle += .pi / 2 } }
            Orbit(angle: angle)
        }
    }
}

/// Moves along a circle; animating `angle` keeps the dot on the circle at every frame.
@View
struct Orbit {
    var angle: Double

    let radius = 30.0

    var body: some View {
        div(.class("orbit")) {
            div(.class("dot")) {}
                .attributes(
                    .style([
                        "transform": "translate(\(radius * cos(angle))px, \(radius * sin(angle))px)"
                    ])
                )
        }
    }
}

extension Orbit: Animatable {
    var animatableValue: Double {
        get { angle }
        set { angle = newValue }
    }
}
