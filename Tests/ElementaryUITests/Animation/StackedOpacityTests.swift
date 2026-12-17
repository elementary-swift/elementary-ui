import Testing

@testable @_spi(Benchmarking) import ElementaryUI

@Suite
struct StackedOpacityTests {
    @Test
    func multipliesStaticAndOffsetTracks() {
        let layers = [
            Layer(.single(CSSOpacity(value: 0.5))),
            Layer(.animated(track(startTime: 10, [1, 0.5, 0]))),
            // half a sample earlier, so its frames are interpolated
            Layer(.animated(track(startTime: 10 - cssAnimationSampleInterval / 2, [0.2, 0.4, 0.6, 0.8, 1]))),
        ]

        let effect = CSSOpacity.combinedEffect(layers.span, at: 10)

        let expected = [0.5 * 1 * 0.3, 0.5 * 0.5 * 0.5, 0]
        #expect(effect.values.count == expected.count)
        for (value, expected) in zip(effect.values, expected) {
            #expect(abs(Double(value)! - expected) < 1e-9)
        }
        #expect(effect.duration == 50)
        #expect(effect.composite == .replace)
    }
}

private func track(startTime: Double, _ values: [Double]) -> SampledAnimationTrack<CSSOpacity> {
    SampledAnimationTrack(
        startTime: startTime,
        duration: cssAnimationSampleInterval * Double(values.count - 1),
        sampledFrames: values.map { CSSOpacity(value: $0) }
    )
}

private struct Layer: CSSAnimatedValueInstance {
    let value: CSSAnimatedValue<CSSOpacity>
    let dependencySource = DependencyNode()
    var isDirty: Bool {
        get { false }
        nonmutating set {}
    }

    init(_ value: CSSAnimatedValue<CSSOpacity>) {
        self.value = value
    }

    func unmount(_ context: inout _CommitContext) {}
    func progressAnimation(_ context: inout _TransactionContext) {}
}
