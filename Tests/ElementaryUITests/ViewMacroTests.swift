import ElementaryUI
import Testing

@Suite
struct ViewMacroTests {
    @Test
    func viewMacro() {
        var view = MyView(number: 2)
        MyView.__initializeDynamicProperties(&view, context: .empty)

        var view2 = MyView()
        MyView.__moveDynamicProperties(from: &view, to: &view2)
        #expect(view2.number == 2)
    }

    @Test
    func viewMacroWithPublicAccess() {
        let view = PublicMacroView(number: 7)
        let body = view.body as! StringContent
        #expect(body.text == "Hello 7")
    }

    @Test
    func viewMacroWithPackageAccess() {
        let view = PackageMacroView(number: 11)
        let body = view.body as! StringContent
        #expect(body.text == "Hello 11")
    }

    @Test
    func viewMacroWithInternalAccess() {
        let view = MyInternalView(number: 3)
        let body = view.body as! StringContent
        #expect(body.text == "Hello 3")
    }

    @Test
    func viewMacroInfersSVGView() {
        let svgView: Any = InferredSVGMacroView()
        let htmlView: Any = StatelessView()
        #expect(svgView is any SVGView == true)
        #expect(svgView is any View == false)
        #expect(htmlView is any SVGView == false)
        #expect(htmlView is any View == true)
    }
}

@View
struct MyView {
    @State var number = 0

    var body: some View {
        "Hello \(number)"
    }
}

@View
struct StatelessView {
    var body: some View {
        "Hello"
    }
}

@View
internal struct MyInternalView {
    @State internal var number = 0

    internal var body: some View {
        "Hello \(number)"
    }
}

@View
public struct PublicMacroView {
    @State public var number = 0

    public var body: some View {
        "Hello \(number)"
    }
}

@View
package struct PackageMacroView {
    @State package var number = 0

    package var body: some View {
        "Hello \(number)"
    }
}

@View
private struct InferredSVGMacroView {
    var body: some SVGView {
        SVG.rect(.width(10), .height(10))
    }
}
