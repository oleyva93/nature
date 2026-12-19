import SwiftUI

extension Font {
    /// Wide, heavy lettering, like the Mexico 68 posters.
    static func display(_ style: Font.TextStyle, _ weight: Font.Weight = .black) -> Font {
        .system(style, weight: weight).width(.expanded)
    }
}

/// Circle with a wavy edge: the base shape of the mascot and the backgrounds.
struct Scallop: Shape {
    var waveCount = 12
    var depth = 0.07

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        let pointCount = waveCount * 16
        return Path { p in
            for i in 0..<pointCount {
                let angle = Double(i) / Double(pointCount) * 2 * .pi
                let r = radius * (1 - depth + depth * cos(Double(waveCount) * angle))
                let point = CGPoint(x: rect.midX + r * cos(angle), y: rect.midY + r * sin(angle))
                if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
            }
            p.closeSubpath()
        }
    }
}

/// Concentric lines that decorate colored backgrounds.
struct Waves: View {
    var color = Color.white.opacity(0.16)
    var lineCount = 6
    var thickness: CGFloat = 10

    var body: some View {
        ZStack {
            ForEach(0..<lineCount, id: \.self) { i in
                Scallop().stroke(color, lineWidth: thickness).padding(CGFloat(i) * thickness * 2 + thickness / 2)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Sol, Nature's mascot.
struct SunMascot: View {
    enum Mood { case normal, happy, sad, asleep }

    var mood = Mood.normal
    var color = Color.gold
    /// Wavy rings around it.
    var halo: [Color] = []
    /// Blinks and spins. Widgets use it still.
    var isAnimated = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotation = 0.0
    @State private var isBlinking = false

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let bodySize = side / (1 + CGFloat(halo.count) * 0.34)
            let ringSpacing = halo.isEmpty ? 0 : (side - bodySize) / 2 / CGFloat(halo.count)
            ZStack {
                ZStack {
                    ForEach(halo.indices, id: \.self) { i in
                        let thickness = ringSpacing * 0.5
                        Scallop().stroke(halo[i], lineWidth: thickness)
                            .frame(width: bodySize + CGFloat(i + 1) * ringSpacing * 2 - thickness)
                    }
                    Scallop().fill(color).frame(width: bodySize, height: bodySize)
                }
                .rotationEffect(.degrees(rotation))
                face(bodySize)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityHidden(true)
        .task {
            guard isAnimated, !reduceMotion else { return }
            withAnimation(.linear(duration: 40).repeatForever(autoreverses: false)) { rotation = 360 }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 2...4.5)))
                withAnimation(.easeInOut(duration: 0.08)) { isBlinking = true }
                try? await Task.sleep(for: .milliseconds(130))
                withAnimation(.easeInOut(duration: 0.08)) { isBlinking = false }
            }
        }
    }

    private func face(_ t: CGFloat) -> some View {
        let strokeStyle = StrokeStyle(lineWidth: t * 0.055, lineCap: .round)
        return VStack(spacing: t * 0.07) {
            HStack(spacing: t * 0.19) {
                ForEach(0..<2, id: \.self) { _ in
                    switch mood {
                    case .normal, .sad:
                        Capsule().frame(width: t * 0.085, height: t * 0.17).scaleEffect(y: isBlinking ? 0.1 : 1)
                    case .happy:
                        Curve(bend: -1).stroke(style: strokeStyle).frame(width: t * 0.14, height: t * 0.09)
                    case .asleep:
                        Curve(bend: 1).stroke(style: strokeStyle).frame(width: t * 0.14, height: t * 0.06)
                    }
                }
            }
            .frame(height: t * 0.17)
            Curve(bend: mood == .sad ? -1 : 1).stroke(style: strokeStyle)
                .frame(
                    width: t * (mood == .happy ? 0.3 : mood == .asleep ? 0.1 : 0.2),
                    height: t * (mood == .happy ? 0.13 : 0.06)
                )
        }
        .foregroundStyle(Color.night)
    }
}

/// Simple arc: a smile with 1, a pout with -1.
private struct Curve: Shape {
    let bend: CGFloat

    func path(in rect: CGRect) -> Path {
        let edgeY = bend > 0 ? rect.minY : rect.maxY
        return Path { p in
            p.move(to: .init(x: rect.minX, y: edgeY))
            p.addQuadCurve(to: .init(x: rect.maxX, y: edgeY), control: .init(x: rect.midX, y: edgeY + bend * rect.height * 2))
        }
    }
}
