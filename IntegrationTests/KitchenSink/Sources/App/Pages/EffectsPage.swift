import ElementaryUI

/// Every effect runs on a 30×30 square at (25, 25) in an 80×80 frame, for HTML and SVG alike,
/// so both renderings can be checked against the same expected geometry.
@View
struct EffectsPage {
    @State var isOn = false

    var angle: Angle { .degrees(isOn ? 45 : 0) }
    var scale: Double { isOn ? 1.6 : 1 }

    var body: some View {
        DemoPage("Effects") {
            controlButton("toggle", isOn ? "Reset" : "Apply") {
                withAnimation(.bouncy) { isOn.toggle() }
            }
            controlButton("toggle-none", isOn ? "Reset (no animation)" : "Apply (no animation)") {
                isOn.toggle()
            }
        } content: {
            h2 { "HTML" }
            CaseGrid {
                Group {
                    HTMLEffectCase("opacity") { $0.opacity(isOn ? 0.25 : 1) }
                    HTMLEffectCase("offset") { $0.offset(x: isOn ? 15 : 0) }
                    HTMLEffectCase("rotate-center") { $0.rotationEffect(angle) }
                    HTMLEffectCase("rotate-top-leading") { $0.rotationEffect(angle, anchor: .topLeading) }
                    HTMLEffectCase("scale-center") { $0.scaleEffect(scale) }
                    HTMLEffectCase("scale-bottom-trailing") { $0.scaleEffect(scale, anchor: .bottomTrailing) }
                }
                Group {
                    HTMLEffectCase("scale-x") { $0.scaleEffect(x: scale, y: 1) }
                    HTMLEffectCase("rotate-scale") { $0.rotationEffect(angle).scaleEffect(scale) }
                    HTMLEffectCase("blur") { $0.blur(radius: isOn ? 4 : 0) }
                    HTMLEffectCase("saturation") { $0.saturation(isOn ? 0 : 1) }
                    HTMLEffectCase("brightness") { $0.brightness(isOn ? 1.5 : 1) }
                }
            }
            h2 { "SVG" }
            CaseGrid {
                Group {
                    SVGEffectCase("opacity") { $0.opacity(isOn ? 0.25 : 1) }
                    SVGEffectCase("offset") { $0.offset(x: isOn ? 15 : 0) }
                    SVGEffectCase("rotate-center") { $0.rotationEffect(angle) }
                    SVGEffectCase("rotate-top-leading") { $0.rotationEffect(angle, anchor: .topLeading) }
                    SVGEffectCase("scale-center") { $0.scaleEffect(scale) }
                    SVGEffectCase("scale-bottom-trailing") { $0.scaleEffect(scale, anchor: .bottomTrailing) }
                }
                Group {
                    SVGEffectCase("scale-x") { $0.scaleEffect(x: scale, y: 1) }
                    SVGEffectCase("rotate-scale") { $0.rotationEffect(angle).scaleEffect(scale) }
                    SVGEffectCase("blur") { $0.blur(radius: isOn ? 4 : 0) }
                    SVGEffectCase("saturation") { $0.saturation(isOn ? 0 : 1) }
                    SVGEffectCase("brightness") { $0.brightness(isOn ? 1.5 : 1) }
                    DemoCase("svg-rotate-group", label: "rotate a <g>") {
                        SVGFrame {
                            SVG.g(.class("subject")) {
                                SVG.rect(.x(25), .y(25), .width(30), .height(12), .fill("#e3a72a"))
                                SVG.rect(.x(25), .y(43), .width(30), .height(12), .fill("#e3a72a"))
                            }
                            .rotationEffect(angle)
                        }
                    }
                }
            }
        }
    }
}

@View
struct HTMLEffectCase<Effected: View> {
    let id: String
    let effected: Effected

    init(_ id: String, _ effect: (HTMLSquare) -> Effected) {
        self.id = id
        self.effected = effect(HTMLSquare())
    }

    var body: some View {
        DemoCase("html-\(id)", label: id) {
            div(.class("effect-frame")) { effected }
        }
    }
}

@View
struct HTMLSquare {
    var body: some View<HTMLTag.div> {
        div(.class("subject effect-square")) {}
    }
}

@View
struct SVGEffectCase<Effected: SVGView> {
    let id: String
    let effected: Effected

    init(_ id: String, _ effect: (SVGSquare) -> Effected) {
        self.id = id
        self.effected = effect(SVGSquare())
    }

    var body: some View {
        DemoCase("svg-\(id)", label: id) {
            SVGFrame { effected }
        }
    }
}

@View
struct SVGSquare: SVGView {
    var body: some SVGView<SVGTag.rect> {
        SVG.rect(.class("subject"), .x(25), .y(25), .width(30), .height(30), .fill("#2a7ae3"))
    }
}

@View
struct SVGFrame<Content: SVGView> {
    let content: Content

    init(@ContentBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        SVG.svg(.class("effect-frame"), .width(80), .height(80), .viewBox(0, 0, 80, 80)) {
            content
        }
    }
}
