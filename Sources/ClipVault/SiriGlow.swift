import SwiftUI

/// Тонкая переливающаяся кромка в стиле Siri / Apple Intelligence:
/// вращающийся angular-градиент фирменных цветов по контуру панели.
struct SiriGlow: View {
    var cornerRadius: CGFloat

    // Палитра Apple Intelligence; первый цвет повторён в конце, чтобы не было шва.
    private let colors: [Color] = [
        Color(red: 0.99, green: 0.36, blue: 0.62), // розовый
        Color(red: 0.69, green: 0.32, blue: 0.87), // фиолетовый
        Color(red: 0.21, green: 0.53, blue: 0.98), // синий
        Color(red: 0.22, green: 0.80, blue: 0.85), // бирюзовый
        Color(red: 0.99, green: 0.62, blue: 0.25), // оранжевый
        Color(red: 0.99, green: 0.36, blue: 0.62),
    ]

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let angle = Angle.degrees((t * 40).truncatingRemainder(dividingBy: 360))
            let gradient = AngularGradient(gradient: Gradient(colors: colors),
                                           center: .center, angle: angle)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(gradient, lineWidth: 2)
        }
        .allowsHitTesting(false)
    }
}

/// Нативный переключатель свечения (зелёный тумблер, как в настройках iOS/macOS).
struct GlowToggle: View {
    @AppStorage("glowEnabled") private var glowEnabled = true

    var body: some View {
        Toggle("", isOn: $glowEnabled)
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()
            .help(glowEnabled ? "Turn glow off" : "Turn glow on")
    }
}
