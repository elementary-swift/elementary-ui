import ElementaryUI
import Reactivity
import Testing

// TODO: revisit this with main actor stuff (if possible in embedded)
@MainActor
struct LifecycleTests {
    @Test
    func callsonAppearWhenElementIsMounted() {
        var mountCount = 0
        _ = mountOps {
            div {}
                .onAppear {
                    mountCount += 1
                }
        }

        #expect(mountCount == 1)
    }

    @Test
    func callsonAppearForMultipleElements() {
        var mountCount = 0
        _ = mountOps {
            div {
                p {}.onAppear { mountCount += 1 }
                span {}.onAppear { mountCount += 1 }
            }.onAppear { mountCount += 1 }
        }

        #expect(mountCount == 3)
    }

    @Test
    func callsonAppearForConditionalElements() {
        var mountCount = 0
        let state = ToggleState()
        _ = patchOps {
            div {
                if state.value {
                    p {}.onAppear {
                        mountCount += 1
                    }
                }
            }
        } toggle: {
            state.toggle()
        }

        #expect(mountCount == 1)
    }

    @Test
    func callsonAppearMultipleTimesForNestedLifecycleEvents() {
        var mountCount = 0
        _ = mountOps {
            div {}
                .onAppear { mountCount += 1 }
                .onAppear { mountCount += 1 }
        }

        #expect(mountCount == 2)
    }

    // MARK: - onDisappear Tests

    @Test
    func callsonDisappearWhenElementIsUnmounted() {
        var unmountCount = 0
        let state = ToggleState()
        state.toggle()

        _ = patchOps {
            div {
                if state.value {
                    p {}.onDisappear {
                        unmountCount += 1
                    }
                }
            }
        } toggle: {
            state.toggle()
        }

        #expect(unmountCount == 1)
    }

    @Test
    func callsonDisappearForMultipleElements() {
        var unmountCount = 0
        let state = ToggleState()
        state.toggle()

        _ = patchOps {
            if state.value {
                div {
                    p {}.onDisappear { unmountCount += 1 }
                    span {}.onDisappear { unmountCount += 1 }
                }.onDisappear { unmountCount += 1 }
            }
        } toggle: {
            state.toggle()
        }

        #expect(unmountCount == 3)
    }

    @Test
    func callsonDisappearForKeyedElements() {
        nonisolated(unsafe) var unmountCount = 0
        let state = StringListState(["A", "B"])

        _ = patchOps {
            ForEach(state.items, id: \.self) { item in
                p { item }.onDisappear {
                    if item == "A" {
                        unmountCount += 1
                    }
                }
            }
        } toggle: {
            state.items.removeFirst()  // Remove "A"
        }

        #expect(unmountCount == 1)
    }

    // MARK: - task Tests

    @Test
    func executesTaskonAppear() async {
        let taskStream = AsyncStream<Void> { continuation in
            _ = mountOps {
                div {}
                    .task {
                        continuation.yield(())
                        continuation.finish()
                    }
            }
        }

        var count = 0
        for await _ in taskStream {
            count += 1
        }

        #expect(count == 1)
    }

    @Test
    func cancelsTaskonDisappear() async {
        let taskStream = AsyncStream<Void> { continuation in
            let state = ToggleState()
            state.toggle()

            _ = patchOps {
                div {
                    if state.value {
                        p {}.task {
                            try? await Task.sleep(for: .seconds(10000))
                            continuation.yield(())
                            continuation.finish()
                        }
                    }
                }
            } toggle: {
                state.toggle()
            }
        }

        var count = 0
        for await _ in taskStream {
            count += 1
        }

        #expect(count == 1)
    }

    @Test
    func executesMultipleTasksIndependently() async {
        let taskStream = AsyncStream<Int> { continuation in
            var taskCount = 0

            _ = mountOps {
                div {
                    p {}.task {
                        taskCount += 1
                        continuation.yield(taskCount)
                        if taskCount == 2 {
                            continuation.finish()
                        }
                    }
                    span {}.task {
                        taskCount += 1
                        continuation.yield(taskCount)
                        if taskCount == 2 {
                            continuation.finish()
                        }
                    }
                }
            }
        }

        var finalCount = 0
        for await count in taskStream {
            finalCount = count
        }

        #expect(finalCount == 2)
    }

    // MARK: - task(id:) Tests

    @Test
    func restartsTaskWhenIDChanges() async {
        let taskStream = AsyncStream<String> { continuation in
            let state = CounterState()
            var events = 0

            _ = patchOps {
                div {}
                    .task(id: state.number) { [n = state.number] in
                        continuation.yield("start \(n)")
                        events += 1
                        if n == 0 {
                            try? await Task.sleep(for: .seconds(10000))
                            continuation.yield("end \(n) cancelled: \(Task.isCancelled)")
                            events += 1
                        }
                        if events == 3 { continuation.finish() }
                    }
            } toggle: {
                state.number = 1
            }
        }

        var events: [String] = []
        for await event in taskStream {
            events.append(event)
        }

        #expect(events.sorted() == ["end 0 cancelled: true", "start 0", "start 1"])
    }

    @Test
    func doesNotRestartTaskWhenIDStaysSame() async {
        let state = CounterState()
        let other = ToggleState()
        let cancelled = CancellationFlag()
        let (started, onStart) = AsyncStream<Void>.makeStream()

        let dom = TestDOM()
        dom.mount {
            div {
                if other.value { span {} }
            }
            .task(id: state.number) {
                await cancelled.wait(signalling: onStart)
            }
        }
        dom.runNextFrame()
        for await _ in started { break }

        other.toggle()
        state.number = 0
        dom.runNextFrame()
        #expect(!cancelled.value)

        state.number = 1
        dom.runNextFrame()
        #expect(cancelled.value)
    }

    @Test
    func keepsTaskRunningAcrossRerenders() async {
        let state = CounterState()
        let visible = ToggleState()
        visible.toggle()
        let cancelled = CancellationFlag()
        let (started, onStart) = AsyncStream<Void>.makeStream()

        let dom = TestDOM()
        dom.mount {
            div {
                if visible.value {
                    p { "\(state.number)" }
                        .task {
                            await cancelled.wait(signalling: onStart)
                        }
                }
            }
        }
        dom.runNextFrame()
        for await _ in started { break }

        state.number = 1
        dom.runNextFrame()
        #expect(!cancelled.value)

        visible.toggle()
        dom.runNextFrame()
        #expect(cancelled.value)
    }

    @Test
    func cancelsTaskWithIDOnDisappear() async {
        let taskStream = AsyncStream<Bool> { continuation in
            let state = ToggleState()
            state.toggle()

            _ = patchOps {
                div {
                    if state.value {
                        p {}.task(id: 0) {
                            try? await Task.sleep(for: .seconds(10000))
                            continuation.yield(Task.isCancelled)
                            continuation.finish()
                        }
                    }
                }
            } toggle: {
                state.toggle()
            }
        }

        var results: [Bool] = []
        for await cancelled in taskStream {
            results.append(cancelled)
        }

        #expect(results == [true])
    }

    // MARK: - Combined Lifecycle Tests

    @Test
    func combinesonAppearAndonDisappear() {
        var mountCount = 0
        var unmountCount = 0
        let state = ToggleState()
        state.toggle()  // Start with true

        _ = patchOps {
            div {
                if state.value {
                    p {}
                        .onAppear { mountCount += 1 }
                        .onDisappear { unmountCount += 1 }
                }
            }
        } toggle: {
            state.toggle()  // Change to false to trigger unmount
        }

        #expect(mountCount == 1)  // Element was mounted during initial mount
        #expect(unmountCount == 1)  // Element was unmounted during patch
    }

    @Test
    func handlesLifecycleEventsInForEach() {
        nonisolated(unsafe) var mountCount = 0
        let items = ["A", "B", "C"]

        _ = mountOps {
            ForEach(items, id: \.self) { item in
                p { item }.onAppear { mountCount += 1 }
            }
        }

        #expect(mountCount == 3)
    }

    @Test
    func handlesLifecycleEventsWithStateChanges() {
        nonisolated(unsafe) var mountCount = 0
        nonisolated(unsafe) var unmountCount = 0
        let state = CounterState()

        _ = patchOps {
            ForEach(0..<state.number, id: \.self) { i in
                p { "\(i)" }
                    .onAppear { mountCount += 1 }
                    .onDisappear { unmountCount += 1 }
            }
        } toggle: {
            state.number = 2  // Add 2 items
            state.number = 1  // Remove 1 item
        }

        #expect(mountCount == 1)  // Only 1 item remains mounted at the end
        #expect(unmountCount == 0)  // No items were unmounted (the final state has 1 item)
    }

    @Test
    func doesNotCallonAppearForExistingElements() {
        nonisolated(unsafe) var mountCount = 0
        let state = ToggleState()
        state.toggle()  // Start with true

        _ = patchOps {
            div {
                p {}.onAppear { mountCount += 1 }
                if state.value {
                    span {}  // This doesn't have onAppear, so adding it shouldn't trigger existing onAppear
                }
            }
        } toggle: {
            state.toggle()  // Just changes the conditional, doesn't remount the p
        }

        #expect(mountCount == 1)  // onAppear was called during initial mount when p was created
    }

    @Test
    func callsonDisappearMultipleTimesForNestedLifecycleEvents() {
        nonisolated(unsafe) var unmountCount = 0
        let state = ToggleState()
        state.toggle()  // Start with true

        _ = patchOps {
            if state.value {
                div {}
                    .onDisappear { unmountCount += 1 }
                    .onDisappear { unmountCount += 1 }
            }
        } toggle: {
            state.toggle()
        }

        #expect(unmountCount == 2)
    }
}

// MARK: - Test Helper Classes

private final class CancellationFlag: @unchecked Sendable {
    var value = false

    // onCancel runs synchronously inside `cancel()`, so `value` is set before the cancelling frame returns.
    func wait(signalling started: AsyncStream<Void>.Continuation) async {
        await withTaskCancellationHandler {
            started.yield()
            try? await Task.sleep(for: .seconds(10000))
        } onCancel: {
            self.value = true
        }
    }
}

@Reactive
private class ToggleState {
    var value = false

    func toggle() {
        value.toggle()
    }
}

@Reactive
private class CounterState {
    var number = 0
}

@Reactive
private class StringListState {
    var items: [String]

    init(_ items: [String] = []) {
        self.items = items
    }
}
