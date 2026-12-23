import SwiftUI
import AppKit
import CleanMacCore

enum CleanMacTheme {
    static let primaryGradient = LinearGradient(
        colors: [
            Color(red: 0.14, green: 0.68, blue: 0.98),
            Color(red: 0.44, green: 0.36, blue: 0.96)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let smartCareGradient = LinearGradient(
        colors: [
            Color(red: 0.18, green: 0.74, blue: 0.98),
            Color(red: 0.46, green: 0.38, blue: 0.96),
            Color(red: 0.86, green: 0.32, blue: 0.68)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let dangerGradient = LinearGradient(
        colors: [
            Color(red: 0.96, green: 0.32, blue: 0.38),
            Color(red: 0.86, green: 0.20, blue: 0.52)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let successGradient = LinearGradient(
        colors: [
            Color(red: 0.14, green: 0.78, blue: 0.56),
            Color(red: 0.12, green: 0.64, blue: 0.86)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let warningGradient = LinearGradient(
        colors: [
            Color(red: 0.98, green: 0.62, blue: 0.16),
            Color(red: 0.94, green: 0.36, blue: 0.28)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func categoryColor(_ category: ScanCategory) -> Color {
        switch category {
        case .userCaches: return Color(red: 0.18, green: 0.68, blue: 0.98)
        case .applicationSupport: return Color(red: 0.56, green: 0.42, blue: 0.96)
        case .userLogs: return Color(red: 0.20, green: 0.76, blue: 0.64)
        case .downloads: return Color(red: 0.96, green: 0.58, blue: 0.18)
        case .applications: return Color(red: 0.90, green: 0.34, blue: 0.56)
        case .devCaches: return Color(red: 0.32, green: 0.52, blue: 0.98)
        case .timeMachineSnapshots: return Color(red: 0.72, green: 0.46, blue: 0.94)
        }
    }
}

/// Subtle, minimalist ambient background reminiscent of CleanMyMac.
struct AmbientBackdropView: View {
    var tint: Color = Color(red: 0.34, green: 0.48, blue: 0.98)
    var secondaryTint: Color = Color(red: 0.84, green: 0.32, blue: 0.68)

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)

            RadialGradient(
                colors: [tint.opacity(0.11), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 520
            )

            RadialGradient(
                colors: [secondaryTint.opacity(0.08), .clear],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 460
            )
        }
        .ignoresSafeArea()
    }
}

/// Frosted glass card modifier with crisp 1px hairline border.
struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 10, y: 4)
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 16, padding: CGFloat = 16) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}

/// Prominent pill CTA button with hover lift and subtle glow.
struct GlowingPillButtonStyle: ButtonStyle {
    var gradient: LinearGradient = CleanMacTheme.primaryGradient
    var compact: Bool = false

    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? .callout.weight(.semibold) : .headline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 18 : 30)
            .padding(.vertical, compact ? 9 : 13)
            .background(
                Capsule(style: .continuous)
                    .fill(gradient)
                    .shadow(
                        color: Color.accentColor.opacity(isHovering ? 0.40 : 0.24),
                        radius: isHovering ? 14 : 8,
                        y: isHovering ? 5 : 3
                    )
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.96 : (isHovering ? 1.02 : 1.0))
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.18), value: isHovering)
            .onHover { hovering in
                isHovering = hovering
            }
    }
}

/// Continuous 60fps orbital pulse animation so long-running operations never look frozen.
struct OrbitalActivityView: View {
    var size: CGFloat = 168
    var progress: Double? = nil
    var accentColors: [Color] = [
        Color(red: 0.16, green: 0.72, blue: 0.98),
        Color(red: 0.46, green: 0.36, blue: 0.96),
        Color(red: 0.88, green: 0.32, blue: 0.66)
    ]
    var systemImage: String? = "sparkles"
    var appImage: NSImage? = nil

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let rotationDegrees = (t * 95).truncatingRemainder(dividingBy: 360)
            let reverseDegrees = -(t * 55).truncatingRemainder(dividingBy: 360)
            let pulseA = (t * 0.65).truncatingRemainder(dividingBy: 1.0)
            let pulseB = (t * 0.65 + 0.5).truncatingRemainder(dividingBy: 1.0)
            let breathe = 1.0 + sin(t * 2.6) * 0.04

            ZStack {
                // Concentric expanding sonar ripples
                Circle()
                    .stroke(accentColors.first?.opacity((1.0 - pulseA) * 0.38) ?? .clear, lineWidth: 2)
                    .frame(width: size * (0.72 + pulseA * 0.58), height: size * (0.72 + pulseA * 0.58))

                Circle()
                    .stroke(accentColors.last?.opacity((1.0 - pulseB) * 0.28) ?? .clear, lineWidth: 1.5)
                    .frame(width: size * (0.72 + pulseB * 0.58), height: size * (0.72 + pulseB * 0.58))

                // Soft glowing ambient halo
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                (accentColors.first ?? .blue).opacity(0.24),
                                (accentColors.last ?? .purple).opacity(0.08),
                                .clear
                            ],
                            center: .center,
                            startRadius: size * 0.18,
                            endRadius: size * 0.68
                        )
                    )
                    .frame(width: size * 1.35, height: size * 1.35)
                    .scaleEffect(breathe)

                // Track ring
                Circle()
                    .stroke(Color.primary.opacity(0.08), lineWidth: 6)
                    .frame(width: size, height: size)

                // Determinate progress ring (when available)
                if let progress {
                    Circle()
                        .trim(from: 0, to: max(0.04, min(progress, 1.0)))
                        .stroke(
                            AngularGradient(
                                colors: accentColors + [accentColors.first ?? .blue],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .frame(width: size, height: size)
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 0.25), value: progress)
                }

                // Continuous rotating radar sweep arc
                Circle()
                    .trim(from: 0.0, to: 0.28)
                    .stroke(
                        AngularGradient(
                            colors: [
                                .clear,
                                (accentColors.first ?? .cyan).opacity(0.5),
                                accentColors.last ?? .purple
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .frame(width: size, height: size)
                    .rotationEffect(.degrees(rotationDegrees))

                // Inner dashed counter-rotating orbit
                Circle()
                    .stroke(
                        (accentColors.first ?? .blue).opacity(0.25),
                        style: StrokeStyle(lineWidth: 1.5, dash: [4, 8])
                    )
                    .frame(width: size * 0.78, height: size * 0.78)
                    .rotationEffect(.degrees(reverseDegrees))

                // Center frosted disc with icon or app icon
                Circle()
                    .fill(.regularMaterial)
                    .frame(width: size * 0.62, height: size * 0.62)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.08), radius: 12, y: 4)

                if let appImage {
                    Image(nsImage: appImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: size * 0.34, height: size * 0.34)
                        .scaleEffect(breathe)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: size * 0.24, weight: .medium))
                        .foregroundStyle(
                            LinearGradient(
                                colors: accentColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .scaleEffect(breathe)
                }
            }
            .frame(width: size * 1.35, height: size * 1.35)
        }
    }
}

/// Three subtle pulsing dots to accompany active status labels.
struct AnimatedActivityDots: View {
    var color: Color = .accentColor

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { idx in
                    let phase = sin(t * 4.5 - Double(idx) * 0.9)
                    let scale = 0.72 + max(0, phase) * 0.45
                    let opacity = 0.35 + max(0, phase) * 0.65
                    Circle()
                        .fill(color)
                        .frame(width: 5, height: 5)
                        .scaleEffect(scale)
                        .opacity(opacity)
                }
            }
        }
    }
}
