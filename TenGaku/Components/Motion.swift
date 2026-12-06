import SwiftUI

/// Card press: sinks slightly while held, springs back on release.
struct PressableButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

/// Quick squash-and-bounce with a light haptic whenever `isOn` turns true.
/// `strength` scales the bounce; keep it small for wide views so they stay on screen.
struct PopOnChange: ViewModifier {
    let isOn: Bool
    var haptics = true
    var strength: CGFloat = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pops = 0

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: 1.0, trigger: pops) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                KeyframeTrack {
                    SpringKeyframe(1 - 0.25 * strength, duration: 0.08)
                    SpringKeyframe(1 + 0.3 * strength, duration: 0.16, spring: .bouncy)
                    SpringKeyframe(1.0, duration: 0.3, spring: .bouncy)
                }
            }
            .onChange(of: isOn) { old, new in
                if new && !old && !reduceMotion { pops += 1 }
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: isOn) { old, new in haptics && new && !old }
            .sensoryFeedback(.impact(weight: .light), trigger: isOn) { old, new in haptics && old && !new }
    }
}

/// Side-to-side shake, driven by an increasing counter (e.g. wrong answers).
struct ShakeEffect: GeometryEffect {
    var shakes: CGFloat

    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(shakes * .pi * 4), y: 0))
    }
}

/// Animates a number counting up from zero the first time it appears.
struct CountUpText: View {
    let value: Int
    var font: Font = .title2.weight(.bold)
    var delay: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    var body: some View {
        Text("\(shown)")
            .font(font)
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(shown)))
            .task(id: value) {
                guard !reduceMotion, value != shown else { shown = value; return }
                let start = shown
                let steps = min(abs(value - start), 20)
                try? await Task.sleep(for: .seconds(delay))
                for step in 1...max(steps, 1) {
                    try? await Task.sleep(for: .seconds(0.6 / Double(max(steps, 1))))
                    guard !Task.isCancelled else { return }
                    withAnimation(.snappy(duration: 0.2)) {
                        shown = start + (value - start) * step / max(steps, 1)
                    }
                }
            }
    }
}

struct RiseIn: ViewModifier {
    let delay: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 18)
            .onAppear {
                guard !shown else { return }
                if reduceMotion { shown = true; return }
                withAnimation(.snappy(duration: 0.45).delay(delay)) { shown = true }
            }
    }
}

/// Thin progress bar that fills from empty when it appears and springs to new values.
struct GrowingProgressBar: View {
    let fraction: Double

    @State private var shown: Double = 0

    var body: some View {
        Capsule()
            .fill(Color.primary.opacity(0.12))
            .frame(height: 4)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: geo.size.width * min(max(shown, 0), 1))
                }
            }
            .clipShape(Capsule())
            .onAppear {
                withAnimation(.spring(duration: 0.8, bounce: 0.2).delay(0.15)) { shown = fraction }
            }
            .onChange(of: fraction) { _, new in
                withAnimation(.bouncy(duration: 0.5)) { shown = new }
            }
    }
}

extension View {
    /// Fades and rises into place the first time it appears. Use increasing
    /// delays on neighbouring views for a staggered entrance.
    func riseIn(delay: Double = 0) -> some View { modifier(RiseIn(delay: delay)) }
    func popOnChange(_ isOn: Bool, haptics: Bool = true, strength: CGFloat = 1) -> some View {
        modifier(PopOnChange(isOn: isOn, haptics: haptics, strength: strength))
    }

    /// Cards fade and settle in as they scroll onto the screen.
    func cardScrollTransition() -> some View {
        scrollTransition(.animated(.snappy(duration: 0.35))) { content, phase in
            content
                .opacity(phase.isIdentity ? 1 : 0.4)
                .scaleEffect(phase.isIdentity ? 1 : 0.94)
                .offset(y: phase.value > 0 ? 12 : 0)
        }
    }
}
