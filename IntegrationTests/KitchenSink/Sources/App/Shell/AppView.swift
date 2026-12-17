import ElementaryRouter
import ElementaryUI

@View
struct AppView {
    var body: some View {
        nav(.class("sidebar")) {
            RouterAnchor(to: KitchenSinkRoute.index, activeMatch: .exact) { "Kitchen sink" }
                .attributes(.class("home"))
            NavLink(to: .structure, title: "Structure")
            NavLink(to: .state, title: "State")
            NavLink(to: .events, title: "Events")
            NavLink(to: .focus, title: "Focus")
            NavLink(to: .lifecycle, title: "Lifecycle")
            NavLink(to: .effects, title: "Effects")
            NavLink(to: .transitions, title: "Transitions")
            NavLink(to: .animations, title: "Animations")
            NavLink(to: .layout, title: "Layout")
        }
        main {
            RouteReader(KitchenSinkRoute.self) { route in
                switch route {
                case .index: IndexPage()
                case .structure: StructurePage()
                case .state: StatePage()
                case .events: EventsPage()
                case .focus: FocusPage()
                case .lifecycle: LifecyclePage()
                case .effects: EffectsPage()
                case .transitions: TransitionsPage()
                case .animations: AnimationsPage()
                case .layout: LayoutPage()
                }
            } notFound: {
                h1 { "Not found" }
            }
        }
    }
}

@View
struct NavLink {
    let to: KitchenSinkRoute
    let title: String

    var body: some View {
        RouterAnchor(to: to, activeMatch: .exact) { title }
            .attributes(.custom(name: "data-page", value: title))
    }
}

@View
struct IndexPage {
    var body: some View {
        h1 { "ElementaryUI kitchen sink" }
        p { "Each page lists variations of one feature. Use a case's \"isolate\" link to show it alone." }
    }
}
