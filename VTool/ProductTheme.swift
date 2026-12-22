import SwiftUI

enum Theme {
#if I3U_FLAVOR
    static let midnight = Color(hex: 0x03102A)
    static let royal = Color(hex: 0x053A82)
    static let gradientMid = Color(hex: 0x1B6FD8)
    static let electricViolet = Color(hex: 0x2A7BEF)
    static let periwinkle = Color(hex: 0x5C9DFF)
    static let softLavender = Color(hex: 0x9EC5FF)
    static let softLavenderLight = Color(hex: 0xC8DFFF)
    static let neonMagenta = Color(hex: 0xF0F8FF)
    static let electricSky = Color(hex: 0x4DA8FF)
    static let iceLavender = Color(hex: 0xDCEBFF)
    static let iceWhite = Color(hex: 0xFFFFFF)
    static let zipSilver = Color(hex: 0xB5C2D4)
#elseif IKEYPRO_FLAVOR
    static let midnight = Color(hex: 0x05140C)
    static let royal = Color(hex: 0x0C3320)
    static let gradientMid = Color(hex: 0x2ECC71)
    static let electricViolet = Color(hex: 0x43A047)
    static let periwinkle = Color(hex: 0xFFC107)
    static let softLavender = Color(hex: 0xC8E6C9)
    static let softLavenderLight = Color(hex: 0xE8F5E9)
    static let neonMagenta = Color(hex: 0xE53935)
    static let electricSky = Color(hex: 0xA5D6A7)
    static let iceLavender = Color(hex: 0xF1F8E9)
    static let iceWhite = Color(hex: 0xFFFFFF)
    static let zipSilver = Color(hex: 0xCFD8DC)
#elseif IACTIVATOR_FLAVOR
    static let midnight = Color(hex: 0x0E0820)
    static let royal = Color(hex: 0x2A1858)
    static let gradientMid = Color(hex: 0x6D5BD0)
    static let electricViolet = Color(hex: 0xB794F6)
    static let periwinkle = Color(hex: 0xC4B5FD)
    static let softLavender = Color(hex: 0xDDD6FE)
    static let softLavenderLight = Color(hex: 0xEDE9FE)
    static let neonMagenta = Color(hex: 0x22D3EE)
    static let electricSky = Color(hex: 0x38BDF8)
    static let iceLavender = Color(hex: 0xE0E7FF)
    static let iceWhite = Color(hex: 0xF8FAFC)
    static let zipSilver = Color(hex: 0xCBD5E1)
#elseif EHIDDEN_FLAVOR
    static let midnight = Color(hex: 0x0A0A10)
    static let royal = Color(hex: 0x1C1608)
    static let gradientMid = Color(hex: 0x9A7B2F)
    static let electricViolet = Color(hex: 0xD4AF37)
    static let periwinkle = Color(hex: 0xE8D5A3)
    static let softLavender = Color(hex: 0xF0E2BC)
    static let softLavenderLight = Color(hex: 0xFAF3E0)
    static let neonMagenta = Color(hex: 0xFFD54F)
    static let electricSky = Color(hex: 0xFFF8E7)
    static let iceLavender = Color(hex: 0xFFF5E6)
    static let iceWhite = Color(hex: 0xFFFFFF)
    static let zipSilver = Color(hex: 0xC9B896)
#else
    static let midnight = Color(hex: 0x07040F)
    static let royal = Color(hex: 0x1A0A2E)
    static let gradientMid = Color(hex: 0x5B1A8C)
    static let electricViolet = Color(hex: 0x9B30FF)
    static let periwinkle = Color(hex: 0xB24BF3)
    static let softLavender = Color(hex: 0xD4A5FF)
    static let softLavenderLight = Color(hex: 0xE8CCFF)
    static let neonMagenta = Color(hex: 0xFF3DCE)
    static let electricSky = Color(hex: 0x00E8FF)
    static let iceLavender = Color(hex: 0xF0E6FF)
    static let iceWhite = Color(hex: 0xFFF8FF)
    static let zipSilver = Color(hex: 0xC0B8D0)
#endif

    static var iridescentBorder: LinearGradient {
#if I3U_FLAVOR
        LinearGradient(
            colors: [iceWhite.opacity(0.95), electricSky.opacity(0.90), royal.opacity(0.85), iceWhite.opacity(0.70)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#elseif IKEYPRO_FLAVOR
        LinearGradient(
            colors: [iceWhite.opacity(0.95), electricSky.opacity(0.90), gradientMid.opacity(0.85), periwinkle.opacity(0.75)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#elseif IACTIVATOR_FLAVOR
        LinearGradient(
            colors: [iceWhite.opacity(0.92), electricSky.opacity(0.88), electricViolet.opacity(0.80), periwinkle.opacity(0.70)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#elseif EHIDDEN_FLAVOR
        LinearGradient(
            colors: [iceWhite.opacity(0.94), electricViolet.opacity(0.88), gradientMid.opacity(0.82), neonMagenta.opacity(0.70)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#else
        LinearGradient(
            colors: [iceWhite.opacity(0.90), neonMagenta.opacity(0.75), electricViolet.opacity(0.65), electricSky.opacity(0.90)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#endif
    }

    static var chromeText: LinearGradient {
        LinearGradient(
            colors: [iceWhite, softLavenderLight, electricSky.opacity(0.95)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var actionGradient: LinearGradient {
#if I3U_FLAVOR
        LinearGradient(colors: [electricSky, gradientMid, royal], startPoint: .topLeading, endPoint: .bottomTrailing)
#elseif IKEYPRO_FLAVOR
        LinearGradient(colors: [gradientMid, electricViolet, royal], startPoint: .topLeading, endPoint: .bottomTrailing)
#elseif IACTIVATOR_FLAVOR
        LinearGradient(colors: [electricSky, electricViolet, royal], startPoint: .topLeading, endPoint: .bottomTrailing)
#elseif EHIDDEN_FLAVOR
        LinearGradient(colors: [neonMagenta, electricViolet, gradientMid, royal], startPoint: .topLeading, endPoint: .bottomTrailing)
#else
        LinearGradient(colors: [neonMagenta, electricViolet, electricSky], startPoint: .topLeading, endPoint: .bottomTrailing)
#endif
    }

    static var taglineTracking: CGFloat { BuildInfo.uiTaglineTracking }

    static var logoGlassStroke: LinearGradient {
#if I3U_FLAVOR
        LinearGradient(
            colors: [iceWhite.opacity(0.98), electricSky.opacity(0.92), electricViolet.opacity(0.88), zipSilver.opacity(0.75)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#elseif IKEYPRO_FLAVOR
        LinearGradient(
            colors: [iceWhite.opacity(0.96), electricSky.opacity(0.90), gradientMid.opacity(0.88), periwinkle.opacity(0.70)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#elseif IACTIVATOR_FLAVOR
        LinearGradient(
            colors: [iceWhite.opacity(0.95), periwinkle.opacity(0.90), electricSky.opacity(0.85), electricViolet.opacity(0.70)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#elseif EHIDDEN_FLAVOR
        LinearGradient(
            colors: [iceWhite.opacity(0.97), electricViolet.opacity(0.92), gradientMid.opacity(0.85), zipSilver.opacity(0.75)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#else
        LinearGradient(
            colors: [electricSky.opacity(0.95), neonMagenta.opacity(0.85), electricViolet.opacity(0.75), electricSky.opacity(0.55)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#endif
    }

    static var accentGlow: Color {
#if I3U_FLAVOR
        electricSky
#elseif IKEYPRO_FLAVOR
        gradientMid
#elseif IACTIVATOR_FLAVOR
        electricSky
#elseif EHIDDEN_FLAVOR
        electricViolet
#else
        neonMagenta
#endif
    }

    static var backgroundDepth: Color {
#if I3U_FLAVOR
        Color(hex: 0x062656)
#elseif IKEYPRO_FLAVOR
        Color(hex: 0x0A2216)
#elseif IACTIVATOR_FLAVOR
        Color(hex: 0x1E1245)
#elseif EHIDDEN_FLAVOR
        Color(hex: 0x14100A)
#else
        Color(hex: 0x120818)
#endif
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

struct LiquidGlassBackground: View {
    private static let starPoints: [(CGFloat, CGFloat, CGFloat)] = [
        (0.14, 0.12, 2.2), (0.82, 0.16, 1.8), (0.68, 0.08, 2.6),
        (0.25, 0.34, 1.5), (0.88, 0.42, 2.0), (0.12, 0.66, 2.2),
        (0.76, 0.72, 1.8), (0.38, 0.85, 2.4), (0.90, 0.88, 1.6)
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Theme.midnight, Theme.royal, Theme.backgroundDepth.opacity(0.94), Theme.midnight],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            FlavorHeroLayers.layers

            backgroundOrnaments

            starfield
        }
        .ignoresSafeArea()
    }

    private var backgroundOrnaments: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 68, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: ornamentStrokePair,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2
                )
                .background(
                    RoundedRectangle(cornerRadius: 68, style: .continuous)
                        .fill(Theme.electricViolet.opacity(0.07))
                )
                .frame(width: 340, height: 340)
                .rotationEffect(.degrees(22))
                .offset(x: 110, y: -230)
                .blur(radius: 1.5)

            RoundedRectangle(cornerRadius: 64, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: ornamentStrokePair.reversed(),
                        startPoint: .topTrailing,
                        endPoint: .bottomLeading
                    ),
                    lineWidth: 1.5
                )
                .frame(width: 300, height: 300)
                .rotationEffect(.degrees(-18))
                .offset(x: -130, y: 270)
                .blur(radius: 1.5)

            Circle()
                .fill(Theme.electricViolet.opacity(0.50))
                .frame(width: 360, height: 360)
                .blur(radius: 140)
                .offset(x: -120, y: -280)

            Circle()
                .fill(Theme.electricSky.opacity(0.40))
                .frame(width: 330, height: 330)
                .blur(radius: 145)
                .offset(x: 160, y: 300)

            Circle()
                .fill(Theme.accentGlow.opacity(0.28))
                .frame(width: 260, height: 260)
                .blur(radius: 120)
                .offset(x: 100, y: -80)

            Circle()
                .fill(Theme.gradientMid.opacity(0.30))
                .frame(width: 280, height: 280)
                .blur(radius: 130)
                .offset(x: -150, y: 160)
        }
    }

    private var ornamentStrokePair: [Color] {
#if I3U_FLAVOR
        [Theme.iceWhite.opacity(0.32), Theme.electricSky.opacity(0.28)]
#elseif IKEYPRO_FLAVOR
        [Theme.electricSky.opacity(0.35), Theme.gradientMid.opacity(0.30)]
#elseif IACTIVATOR_FLAVOR
        [Theme.electricSky.opacity(0.38), Theme.electricViolet.opacity(0.28)]
#elseif EHIDDEN_FLAVOR
        [Theme.electricViolet.opacity(0.40), Theme.neonMagenta.opacity(0.28)]
#else
        [Theme.neonMagenta.opacity(0.35), Theme.electricSky.opacity(0.28)]
#endif
    }

    private var starfield: some View {
        GeometryReader { geo in
            ForEach(0..<Self.starPoints.count, id: \.self) { i in
                let p = Self.starPoints[i]
                Circle()
                    .fill(i % 2 == 0 ? Theme.iceWhite.opacity(0.70) : Theme.electricSky.opacity(0.55))
                    .frame(width: p.2, height: p.2)
                    .shadow(color: Theme.accentGlow.opacity(0.30), radius: 4)
                    .position(x: geo.size.width * p.0, y: geo.size.height * p.1)
            }
        }
        .allowsHitTesting(false)
    }
}

struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
    var glowColor: Color = Theme.electricViolet

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(cardFillGradient)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Theme.iceWhite.opacity(0.22), .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .padding(1)
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Theme.iridescentBorder, lineWidth: 1.35)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius - 2, style: .continuous)
                    .stroke(Theme.electricSky.opacity(0.22), lineWidth: 0.5)
                    .padding(2)
            )
            .shadow(color: glowColor.opacity(0.35), radius: 20, y: 10)
            .shadow(color: Theme.accentGlow.opacity(0.16), radius: 12, y: 4)
            .shadow(color: Theme.electricSky.opacity(0.14), radius: 6, y: 2)
    }

    private var cardFillGradient: LinearGradient {
#if I3U_FLAVOR
        LinearGradient(
            colors: [Theme.iceWhite.opacity(0.18), Theme.electricSky.opacity(0.10), Theme.royal.opacity(0.08)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#elseif IKEYPRO_FLAVOR
        LinearGradient(
            colors: [Theme.iceWhite.opacity(0.16), Theme.electricSky.opacity(0.12), Theme.royal.opacity(0.10)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#elseif IACTIVATOR_FLAVOR
        LinearGradient(
            colors: [Theme.iceWhite.opacity(0.17), Theme.periwinkle.opacity(0.10), Theme.royal.opacity(0.09)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#elseif EHIDDEN_FLAVOR
        LinearGradient(
            colors: [Theme.iceWhite.opacity(0.18), Theme.electricViolet.opacity(0.12), Theme.royal.opacity(0.10)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#else
        LinearGradient(
            colors: [Theme.iceWhite.opacity(0.16), Theme.electricViolet.opacity(0.10), Theme.neonMagenta.opacity(0.06), Theme.electricSky.opacity(0.08)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
#endif
    }
}

extension View {
    func liquidGlassCard(cornerRadius: CGFloat = 24, glow: Color = Theme.electricViolet) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, glowColor: glow))
    }
}

struct BrandLogoChrome: ViewModifier {
    var size: CGFloat = 62
    var cornerRadius: CGFloat = 18

    private var effectiveCorner: CGFloat {
#if I3U_FLAVOR
        max(cornerRadius, 20)
#else
        cornerRadius
#endif
    }

    func body(content: Content) -> some View {
        Group {
#if IACTIVATOR_FLAVOR
            content
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.logoGlassStroke, lineWidth: 2))
                .overlay(Circle().stroke(Theme.iceWhite.opacity(0.28), lineWidth: 0.75).padding(2))
#else
            content
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: effectiveCorner, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: effectiveCorner, style: .continuous)
                        .stroke(Theme.logoGlassStroke, lineWidth: 2)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: effectiveCorner - 2, style: .continuous)
                        .stroke(Theme.iceWhite.opacity(0.30), lineWidth: 0.75)
                        .padding(2)
                )
#endif
        }
        .shadow(color: Theme.accentGlow.opacity(0.50), radius: 16, y: 5)
        .shadow(color: Theme.electricSky.opacity(0.40), radius: 10, y: 2)
    }
}

extension View {
    func brandLogoChrome(size: CGFloat = 62, cornerRadius: CGFloat = 18) -> some View {
        modifier(BrandLogoChrome(size: size, cornerRadius: cornerRadius))
    }
}

/// Slanted parallelogram shape matching `logo/vtool.svg` chamfered dash & PRO tag.
struct VToolChamferShape: Shape {
    var slant: CGFloat = 5

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let s = min(slant, rect.width * 0.25)
        p.move(to: CGPoint(x: s, y: 0))
        p.addLine(to: CGPoint(x: rect.width, y: 0))
        p.addLine(to: CGPoint(x: rect.width - s, y: rect.height))
        p.addLine(to: CGPoint(x: 0, y: rect.height))
        p.closeSubpath()
        return p
    }
}

/// Native 60fps SwiftUI reproduction of `logo/vtool.svg`:
/// Winged-V emblem (pulsing orange/cyan aura + breathing + sheen),
/// kinetic shimmer `-Tool`, chamfered cyan-blue `PRO` tag, flowing energy bar + orb, and `PRO SOFTWARE SUITE`.
struct VToolAnimatedBrandLogo: View {
    var scale: CGFloat = 1.0
    var showSlogan: Bool = true

    @State private var breathing = false
    @State private var sheenSweep = false
    @State private var orbRight = false
    @State private var barPhase = false

    var body: some View {
        let iconSize: CGFloat = 46 * scale
        let barWidth: CGFloat = 126 * scale

        HStack(alignment: .center, spacing: 4 * scale) {
            // 1. Winged-V Emblem with pulsing radial aura + breathing + diagonal sheen
            ZStack {
                Ellipse()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(stops: [
                                .init(color: Color(hex: 0xFF5E1A).opacity(breathing ? 0.56 : 0.30), location: 0.0),
                                .init(color: Color(hex: 0x06B6D4).opacity(breathing ? 0.28 : 0.14), location: 0.55),
                                .init(color: Color(hex: 0x06B6D4).opacity(0.0), location: 1.0)
                            ]),
                            center: .center,
                            startRadius: 2,
                            endRadius: iconSize * 0.64
                        )
                    )
                    .frame(width: iconSize * 1.18, height: iconSize * 1.08)
                    .scaleEffect(breathing ? 1.08 : 0.94)

                Image("BrandWingedV")
                    .resizable()
                    .scaledToFit()
                    .frame(width: iconSize, height: iconSize)
                    .overlay(
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.55), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: iconSize * 0.42, height: iconSize * 1.4)
                        .rotationEffect(.degrees(20))
                        .offset(x: sheenSweep ? iconSize * 0.95 : -iconSize * 0.95)
                        .mask(
                            Image("BrandWingedV")
                                .resizable()
                                .scaledToFit()
                                .frame(width: iconSize, height: iconSize)
                        )
                    )
                    .shadow(color: Color(hex: 0x020617).opacity(0.45), radius: 3, y: 1.5)
                    .scaleEffect(breathing ? 1.04 : 1.0)
                    .offset(y: breathing ? -1.2 * scale : 0)
            }
            .frame(width: iconSize * 1.04, height: iconSize * 1.04)

            // 2. Right block: -Tool [PRO], flowing kinetic bar, PRO SOFTWARE SUITE
            VStack(alignment: .leading, spacing: 3.5 * scale) {
                HStack(alignment: .center, spacing: 4 * scale) {
                    // Slanted connector dash (orange -> cyan)
                    VToolChamferShape(slant: 2 * scale)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xF97316), Color(hex: 0x22D3EE)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 9 * scale, height: 3.8 * scale)
                        .offset(y: 1 * scale)

                    // Italic bold "Tool" with shimmering silver-cyan gradient
                    Text("Tool")
                        .font(.system(size: 24 * scale, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(
                            LinearGradient(
                                colors: barPhase
                                    ? [Color(hex: 0xBAE6FD), .white, Color(hex: 0xE2E8F0)]
                                    : [.white, Color(hex: 0xBAE6FD), .white],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .shadow(color: Color(hex: 0x020617).opacity(0.45), radius: 2, y: 1)

                    // Chamfered electric cyan-to-blue PRO badge
                    ZStack {
                        VToolChamferShape(slant: 4.5 * scale)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0x22D3EE), Color(hex: 0x0EA5E9), Color(hex: 0x2563EB)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                VToolChamferShape(slant: 4.5 * scale)
                                    .stroke(Color(hex: 0x7DD3FC).opacity(0.6), lineWidth: 0.8)
                            )
                            .overlay(
                                LinearGradient(
                                    colors: [.clear, .white.opacity(0.55), .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                .frame(width: 14 * scale, height: 24 * scale)
                                .rotationEffect(.degrees(18))
                                .offset(x: sheenSweep ? 38 * scale : -38 * scale)
                                .clipShape(VToolChamferShape(slant: 4.5 * scale))
                            )

                        Text("PRO")
                            .font(.system(size: 10.5 * scale, weight: .black, design: .rounded))
                            .italic()
                            .tracking(0.7)
                            .foregroundStyle(.white)
                    }
                    .frame(width: 46 * scale, height: 18 * scale)
                    .shadow(color: Color(hex: 0x020617).opacity(0.40), radius: 2, y: 1)
                }

                // Flowing Cyan -> Orange Kinetic Energy Bar + Gliding Glowing Orb
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: barPhase
                                    ? [Color(hex: 0xF97316), Color(hex: 0x38BDF8), Color(hex: 0x22D3EE)]
                                    : [Color(hex: 0x22D3EE), Color(hex: 0x38BDF8), Color(hex: 0xF97316)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: barWidth, height: 2.6 * scale)

                    Circle()
                        .fill(orbRight ? Color(hex: 0xFDBA74) : Color(hex: 0x67E8F9))
                        .frame(width: 4.6 * scale, height: 4.6 * scale)
                        .shadow(color: (orbRight ? Color(hex: 0xF97316) : Color(hex: 0x22D3EE)).opacity(0.9), radius: 3)
                        .offset(x: orbRight ? (barWidth - 4.6 * scale) : 0)
                }
                .frame(width: barWidth, height: 5 * scale, alignment: .leading)

                if showSlogan {
                    Text("PRO SOFTWARE SUITE")
                        .font(.system(size: 7.4 * scale, weight: .bold, design: .rounded))
                        .tracking(2.0 * scale)
                        .foregroundStyle(Color.white.opacity(0.72))
                        .lineLimit(1)
                }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                breathing = true
            }
            withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: false)) {
                sheenSweep = true
            }
            withAnimation(.easeInOut(duration: 3.8).repeatForever(autoreverses: true)) {
                orbRight = true
                barPhase = true
            }
        }
    }
}