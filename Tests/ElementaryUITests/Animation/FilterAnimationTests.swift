import Testing

@testable import ElementaryUI

@Suite
struct FilterAnimationTests {
    @Test
    func overshootingSpringStaysInValidRange() {
        #expect(lowestSample(from: CSSFilter.Blur(radius: 4), to: CSSFilter.Blur(radius: 0), \.radius) == 0)
        #expect(lowestSample(from: CSSFilter.Saturation(amount: 1), to: CSSFilter.Saturation(amount: 0), \.amount) == 0)
        #expect(lowestSample(from: CSSFilter.Brightness(amount: 1), to: CSSFilter.Brightness(amount: 0), \.amount) == 0)
    }
}

private func lowestSample<Value: CSSAnimatable>(
    from start: Value,
    to end: Value,
    _ component: KeyPath<Value, Double>
) -> Double? {
    var value = AnimatedValue(value: start)
    value.animate(to: end, startTime: 0, animation: .bouncy)
    return value.peekFutureValuesUnlessCompletedOrFinished(stride(from: 0, through: 1.5, by: cssAnimationSampleInterval))
        .map { $0[keyPath: component] }
        .min()
}
