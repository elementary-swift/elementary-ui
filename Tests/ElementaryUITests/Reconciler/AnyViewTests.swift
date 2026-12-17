import ElementaryUI
import Reactivity
import Testing

@MainActor
struct AnyViewTests {
    @Test
    func patchesSameTypeInPlace() {
        let state = AnyViewState()
        var mountCount = 0
        let ops = patchOps {
            div {
                AnyView(
                    p { "\(state.value)" }
                        .onAppear { mountCount += 1 }
                )
            }
        } toggle: {
            state.value.toggle()
        }

        #expect(ops == [.patchText(node: "false", to: "true")])
        #expect(mountCount == 1)
    }

    @Test
    func remountsOnTypeChange() {
        let state = AnyViewState()
        var unmountCount = 0
        let ops = patchOps {
            div {
                state.value ? AnyView(a {}) : AnyView(p {}.onDisappear { unmountCount += 1 })
            }
        } toggle: {
            state.value.toggle()
        }

        #expect(
            ops == [
                .createElement("a"),
                .addChild(parent: "<div>", child: "<a>", before: nil),
                .removeChild(parent: "<div>", child: "<p>"),
            ]
        )
        #expect(unmountCount == 1)
    }

    @Test(arguments: [false, true])
    func exitTransitionCompletesOnTypeChange(erased: Bool) {
        let state = AnyViewState()
        let dom = TestDOM()
        dom.mount {
            div {
                if erased {
                    state.value ? AnyView(a {}.transition(.opacity)) : AnyView(p {}.transition(.opacity))
                } else if state.value {
                    a {}.transition(.opacity)
                } else {
                    p {}.transition(.opacity)
                }
            }
        }
        dom.runNextFrame()
        dom.clearOps()

        withAnimation(.linear(duration: 1)) {
            state.value = true
        }
        for _ in 0..<5 {
            dom.advanceTime(by: 0.5)
            dom.finishAnimations()
            dom.runNextFrame()
        }

        #expect(dom.ops.contains(.removeChild(parent: "<div>", child: "<p>")))
    }

    @Test
    func revivesLeavingViewWhenTypeSwitchesBack() {
        let state = AnyViewState()
        let label = AnyViewState()
        var mountCount = 0
        let dom = TestDOM()
        dom.mount {
            div {
                state.value
                    ? AnyView(a {}.transition(.opacity))
                    : AnyView(
                        p { "\(label.value)" }
                            .onAppear { mountCount += 1 }
                            .transition(.opacity)
                    )
            }
        }
        dom.runNextFrame()

        withAnimation(.linear(duration: 1)) {
            state.value = true
        }
        dom.runNextFrame()
        dom.clearOps()

        withAnimation(.linear(duration: 1)) {
            state.value = false
            label.value = true
        }
        dom.runNextFrame()

        #expect(dom.ops.contains(.patchText(node: "false", to: "true")))
        #expect(!dom.ops.contains(.createElement("p")))
        #expect(mountCount == 1)
    }

    @Test
    func flattensNestedErasure() {
        func erase<V: View>(_ view: V) -> AnyView { AnyView(view) }
        let state = AnyViewState()
        let ops = patchOps {
            div {
                state.value ? erase(AnyView(p { "b" })) : AnyView(p { "a" })
            }
        } toggle: {
            state.value.toggle()
        }

        #expect(ops == [.patchText(node: "a", to: "b")])
    }
}

@Reactive
private class AnyViewState {
    var value = false
}
