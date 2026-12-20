import SwiftUI

extension Color {
    static let caseBackground = Color(hex: 0x17110B)
    static let casePanel = Color(hex: 0x33281C)
    static let caseInk = Color(hex: 0x1C130A)
    static let casePaper = Color(hex: 0xE3CC98)
    static let caseText = Color(hex: 0xF6EBD2)
    static let caseAccent = Color(hex: 0xEBC068)
}

/// Aged photo that fills its frame. Cities without a photo yet get a drawn postcard.
struct ScenePhoto: View {
    let name: String?

    var body: some View {
        Color.caseInk
            .overlay {
                if let name {
                    Image(name).resizable().scaledToFill()
                } else {
                    Postcard()
                }
            }
            .clipped()
            // A filled photo is wider than its frame: without this, its hidden edges take taps meant for other views.
            .contentShape(.rect)
            .accessibilityElement()
            .accessibilityLabel(name.flatMap(CaseLibrary.photo)?.caption ?? "Ilustración de una pirámide")
            .accessibilityAddTraits(.isImage)
    }
}

/// Stepped pyramid in sepia.
private struct Postcard: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Color(hex: 0xC9AC72), Color(hex: 0xEBD7A6)]), startPoint: .zero, endPoint: .init(x: 0, y: h * 0.7)))
            context.fill(Path(ellipseIn: .init(x: w * 0.68, y: h * 0.14, width: h * 0.16, height: h * 0.16)), with: .color(Color(hex: 0xF6E8C2)))
            var hills = Path()
            hills.move(to: .init(x: 0, y: h * 0.62))
            hills.addCurve(to: .init(x: w, y: h * 0.56), control1: .init(x: w * 0.3, y: h * 0.4), control2: .init(x: w * 0.65, y: h * 0.72))
            hills.addLine(to: .init(x: w, y: h)); hills.addLine(to: .init(x: 0, y: h))
            context.fill(hills, with: .color(Color(hex: 0x9A7A4B)))
            let levels = 5
            for i in 0..<levels {
                let width = w * (0.72 - 0.12 * Double(i)), height = h * 0.085
                let y = h * 0.76 - height * Double(i + 1)
                var level = Path()
                level.move(to: .init(x: (w - width) / 2, y: y + height))
                level.addLine(to: .init(x: (w - width) / 2 + w * 0.035, y: y))
                level.addLine(to: .init(x: (w + width) / 2 - w * 0.035, y: y))
                level.addLine(to: .init(x: (w + width) / 2, y: y + height))
                context.fill(level, with: .color(Color(hex: i.isMultiple(of: 2) ? 0x5C4327 : 0x6B4F2F)))
            }
            context.fill(Path(CGRect(x: w * 0.45, y: h * 0.335, width: w * 0.1, height: h * 0.425)), with: .color(Color(hex: 0x87683E)))
            for i in 0..<16 {
                let y = h * 0.335 + h * 0.425 * Double(i) / 16
                context.fill(Path(CGRect(x: w * 0.45, y: y, width: w * 0.1, height: 1)), with: .color(Color(hex: 0x4A341C)))
            }
            context.fill(Path(CGRect(x: 0, y: h * 0.76, width: w, height: h * 0.24)), with: .color(Color(hex: 0x4A3720)))
        }
    }
}

/// Drawn bust in sepia, like an old police file.
struct Portrait: View {
    let look: Look

    private var hair: Color {
        switch look.hair {
        case .dark: Color(hex: 0x2A1B0F)
        case .gray: Color(hex: 0xCDBFA3)
        case .red: Color(hex: 0xA3471F)
        }
    }

    var body: some View {
        Canvas { context, size in
            let s = min(size.width, size.height)
            context.translateBy(x: (size.width - s) / 2, y: (size.height - s) / 2)
            func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { .init(x: x * s, y: y * s, width: w * s, height: h * s) }
            func fill(_ path: Path, _ color: Color) { context.fill(path, with: .color(color)) }
            let skin = Color(hex: 0xC79C68), ink = Color.caseInk, coat = Color(hex: 0x4B3823)

            // Hair behind the head.
            switch look.style {
            case .long: fill(Path(roundedRect: rect(0.25, 0.2, 0.5, 0.58), cornerRadius: s * 0.2), hair)
            case .bun: fill(Path(ellipseIn: rect(0.4, 0.06, 0.2, 0.18)), hair)
            case .braids:
                for x in [0.2, 0.7] {
                    for i in 0..<4 { fill(Path(ellipseIn: rect(x, 0.42 + Double(i) * 0.1, 0.1, 0.12)), hair) }
                }
            default: break
            }
            // Shoulders, neck and face.
            fill(Path(roundedRect: rect(0.12, 0.76, 0.76, 0.5), cornerRadius: s * 0.2), coat)
            fill(Path(rect(0.42, 0.62, 0.16, 0.18)), Color(hex: 0xA87F4F))
            fill(Path(ellipseIn: rect(0.3, 0.2, 0.4, 0.5)), skin)
            var collar = Path()
            collar.move(to: .init(x: 0.36 * s, y: 0.77 * s)); collar.addLine(to: .init(x: 0.5 * s, y: 0.92 * s)); collar.addLine(to: .init(x: 0.64 * s, y: 0.77 * s))
            context.stroke(collar, with: .color(Color.casePaper), lineWidth: s * 0.035)
            // Hair on top.
            var top = Path()
            top.move(to: .init(x: 0.28 * s, y: 0.42 * s))
            top.addCurve(to: .init(x: 0.72 * s, y: 0.42 * s), control1: .init(x: 0.26 * s, y: 0.08 * s), control2: .init(x: 0.74 * s, y: 0.08 * s))
            top.addCurve(to: .init(x: 0.28 * s, y: 0.42 * s), control1: .init(x: 0.64 * s, y: 0.24 * s), control2: .init(x: 0.4 * s, y: 0.34 * s))
            fill(top, hair)
            if look.style == .cap {
                fill(Path(roundedRect: rect(0.28, 0.13, 0.44, 0.17), cornerRadius: s * 0.07), coat)
                fill(Path(roundedRect: rect(0.26, 0.28, 0.48, 0.05), cornerRadius: s * 0.02), ink)
            } else if look.style == .hat {
                fill(Path(roundedRect: rect(0.32, 0.07, 0.36, 0.22), cornerRadius: s * 0.08), Color.casePaper)
                fill(Path(ellipseIn: rect(0.1, 0.24, 0.8, 0.1)), Color.casePaper)
                fill(Path(rect(0.32, 0.22, 0.36, 0.035)), ink)
            }
            // Face.
            for x in [0.4, 0.56] { fill(Path(ellipseIn: rect(x, 0.43, 0.04, 0.045)), ink) }
            var nose = Path()
            nose.move(to: .init(x: 0.5 * s, y: 0.46 * s)); nose.addLine(to: .init(x: 0.475 * s, y: 0.54 * s)); nose.addLine(to: .init(x: 0.51 * s, y: 0.54 * s))
            context.stroke(nose, with: .color(Color(hex: 0x7A5630)), lineWidth: s * 0.014)
            fill(Path(roundedRect: rect(0.45, 0.6, 0.1, 0.016), cornerRadius: s * 0.01), Color(hex: 0x5C2F1B))
            switch look.extra {
            case .mustache:
                for (x, end) in [(0.5, 0.33), (0.5, 0.67)] {
                    var half = Path()
                    half.move(to: .init(x: x * s, y: 0.56 * s))
                    half.addQuadCurve(to: .init(x: end * s, y: 0.6 * s), control: .init(x: (x + end) / 2 * s, y: 0.53 * s))
                    half.addQuadCurve(to: .init(x: x * s, y: 0.6 * s), control: .init(x: (x + end) / 2 * s, y: 0.64 * s))
                    fill(half, hair)
                }
            case .glasses, .sunglasses:
                for x in [0.36, 0.52] {
                    let lens = Path(roundedRect: rect(x, 0.405, 0.12, 0.095), cornerRadius: s * 0.04)
                    if look.extra == .sunglasses { fill(lens, ink) }
                    context.stroke(lens, with: .color(ink), lineWidth: s * 0.016)
                }
                fill(Path(rect(0.48, 0.435, 0.04, 0.015)), ink)
            case .moon:
                // Brooch on the coat and a dark shawl over the shoulders.
                var shawl = Path()
                shawl.move(to: .init(x: 0.12 * s, y: 0.98 * s))
                shawl.addQuadCurve(to: .init(x: 0.5 * s, y: 0.8 * s), control: .init(x: 0.2 * s, y: 0.78 * s))
                shawl.addQuadCurve(to: .init(x: 0.88 * s, y: 0.98 * s), control: .init(x: 0.8 * s, y: 0.78 * s))
                shawl.addLine(to: .init(x: 0.88 * s, y: 1.1 * s)); shawl.addLine(to: .init(x: 0.12 * s, y: 1.1 * s))
                fill(shawl, Color(hex: 0x24180E))
                var moon = Path(ellipseIn: rect(0.43, 0.83, 0.14, 0.14))
                moon = moon.subtracting(Path(ellipseIn: rect(0.47, 0.81, 0.14, 0.14)))
                fill(moon, Color(hex: 0xF3E3B5))
                fill(Path(roundedRect: rect(0.45, 0.6, 0.1, 0.02), cornerRadius: s * 0.01), Color(hex: 0x6E2418))
            case nil: break
            }
            // Light from the left: the right side of the face and coat gets engraving lines.
            var shaded = Path(ellipseIn: rect(0.3, 0.2, 0.4, 0.5))
            shaded.addRoundedRect(in: rect(0.12, 0.76, 0.76, 0.5), cornerSize: .init(width: s * 0.2, height: s * 0.2))
            context.drawLayer { layer in
                layer.clip(to: shaded)
                layer.fill(Path(rect(0.56, 0, 0.5, 2)), with: .linearGradient(
                    Gradient(colors: [.caseInk.opacity(0), .caseInk.opacity(0.5)]), startPoint: .init(x: 0.5 * s, y: 0), endPoint: .init(x: 0.74 * s, y: 0)))
                for i in 0..<56 {
                    let y = Double(i) * 0.03
                    let line = Path { $0.move(to: .init(x: 0.5 * s, y: (y + 0.05) * s)); $0.addLine(to: .init(x: 0.9 * s, y: (y - 0.06) * s)) }
                    layer.stroke(line, with: .color(.caseInk.opacity(0.34)), lineWidth: s * 0.006)
                }
            }
        }
        .background {
            Canvas { context, size in
                for y in stride(from: 0, to: size.height, by: 4) {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.caseInk.opacity(0.16)))
                }
            }
            .background(Color(hex: 0x9C7D50))
        }
        .overlay { RadialGradient(colors: [.clear, .caseInk.opacity(0.6)], center: .center, startRadius: 20, endRadius: 120).blendMode(.multiply) }
        .saturation(0.75)
        .accessibilityHidden(true)
    }
}

/// Drawn scenes of the ending.
struct SceneArtView: View {
    @Environment(CaseSession.self) private var session
    let art: SceneArt

    var body: some View {
        switch art {
        case .canal:
            CanalScene().accessibilityLabel("Una trajinera cubierta de flores lleva la cabeza colosal por un canal de Xochimilco")
        case .culprit:
            if let culprit = session.culprit {
                PoliceFile(name: culprit.name, look: culprit.look, isArrested: session.ending == .arrest)
            }
        case .villain:
            VillainScene(villain: session.detectiveCase.finale.villain)
        }
    }
}

/// Night on a canal: a boat full of marigolds carries the stone head.
private struct CanalScene: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func rect(_ x: Double, _ y: Double, _ rw: Double, _ rh: Double) -> CGRect { .init(x: x * w, y: y * h, width: rw * w, height: rh * h) }
            func fill(_ path: Path, _ hex: UInt32, _ opacity: Double = 1) { context.fill(path, with: .color(Color(hex: hex).opacity(opacity))) }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Color(hex: 0x1E150C), Color(hex: 0x6B5132)]), startPoint: .zero, endPoint: .init(x: 0, y: h * 0.62)))
            let r = min(w, h) * 0.09
            fill(Path(ellipseIn: .init(x: w * 0.8 - r, y: h * 0.17 - r, width: r * 2, height: r * 2)), 0xF3E3B5)
            fill(Path(ellipseIn: .init(x: w * 0.8 - r * 2.2, y: h * 0.17 - r * 2.2, width: r * 4.4, height: r * 4.4)), 0xF3E3B5, 0.08)
            // Ahuejotes: tall, narrow trees on the far chinampa.
            for (x, height) in [(0.06, 0.34), (0.15, 0.42), (0.24, 0.3), (0.62, 0.38), (0.7, 0.46), (0.93, 0.36)] {
                fill(Path(ellipseIn: rect(x - 0.035, 0.6 - height, 0.07, height)), 0x22180D)
            }
            fill(Path(rect(0, 0.55, 1, 0.08)), 0x2A1E11)
            // Water with the moon's reflection.
            fill(Path(rect(0, 0.62, 1, 0.38)), 0x3A2C1A)
            for i in 0..<14 {
                let y = 0.64 + Double(i) * 0.026, width = 0.05 + Double(i % 4) * 0.025
                fill(Path(roundedRect: rect(0.8 - width / 2, y, width, 0.006), cornerRadius: 1), 0xF3E3B5, 0.35 - Double(i) * 0.02)
                fill(Path(rect(Double((i * 37) % 90) / 100, y + 0.01, 0.12, 0.003)), 0xC9AC72, 0.18)
            }
            // The boat.
            var hull = Path()
            hull.move(to: .init(x: w * 0.12, y: h * 0.7))
            hull.addLine(to: .init(x: w * 0.72, y: h * 0.7))
            hull.addLine(to: .init(x: w * 0.66, y: h * 0.82))
            hull.addLine(to: .init(x: w * 0.18, y: h * 0.82))
            hull.closeSubpath()
            fill(hull, 0x5C3B1E)
            fill(Path(rect(0.12, 0.7, 0.6, 0.025)), 0xA3471F)
            for x in [0.16, 0.68] { fill(Path(rect(x - 0.008, 0.32, 0.016, 0.38)), 0x3B2814) }
            // Arch with the boat's name, as trajineras have.
            fill(Path(roundedRect: rect(0.13, 0.27, 0.58, 0.09), cornerRadius: 6), 0xC98A3A)
            fill(Path(roundedRect: rect(0.145, 0.282, 0.55, 0.066), cornerRadius: 4), 0x7A3414)
            context.draw(Text("LUPITA").font(.system(size: max(10, h * 0.05), weight: .black, design: .serif)).foregroundStyle(Color(hex: 0xF3E3B5)),
                         at: .init(x: w * 0.42, y: h * 0.315))
            // The colossal head, half buried in marigolds.
            let head = rect(0.3, 0.36, 0.25, 0.36)
            fill(Path(roundedRect: head, cornerRadius: head.width * 0.38), 0x4A4036)
            fill(Path(roundedRect: rect(0.29, 0.36, 0.27, 0.09), cornerRadius: head.width * 0.2), 0x3B3229)
            for x in [0.355, 0.445] { fill(Path(ellipseIn: rect(x, 0.48, 0.05, 0.025)), 0x24180E) }
            fill(Path(roundedRect: rect(0.395, 0.5, 0.06, 0.08), cornerRadius: 8), 0x5A4E42)
            fill(Path(roundedRect: rect(0.38, 0.6, 0.09, 0.025), cornerRadius: 5), 0x2E251C)
            var seed: UInt64 = 7
            func random() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) }
            for _ in 0..<70 {
                let x = 0.14 + random() * 0.54, y = 0.6 + random() * 0.12, d = 0.025 + random() * 0.025
                fill(Path(ellipseIn: rect(x, y, d, d * w / h)), random() > 0.4 ? 0xD98A2B : 0xE8B04A)
            }
            // Fog over the canal.
            context.fill(Path(rect(0, 0.5, 1, 0.2)), with: .linearGradient(
                Gradient(colors: [.clear, Color(hex: 0xC9AC72).opacity(0.12), .clear]), startPoint: .init(x: 0, y: h * 0.5), endPoint: .init(x: 0, y: h * 0.7)))
        }
        .saturation(0.8)
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
    }
}

/// Police record of the thief, stamped when arrested.
private struct PoliceFile: View {
    let name: String
    let look: Look
    let isArrested: Bool

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width * 0.5, geo.size.height * 0.72)
            VStack(spacing: 8) {
                Portrait(look: look)
                    .frame(width: side, height: side)
                    .clipShape(.rect(cornerRadius: 6))
                    .padding(6)
                    .background(Color.casePaper, in: .rect(cornerRadius: 8))
                    .overlay(alignment: .bottomTrailing) {
                        if isArrested {
                            Text("ARRESTO")
                                .font(.system(size: side * 0.14, weight: .black, design: .serif))
                                .foregroundStyle(Color(hex: 0x8E2418))
                                .padding(.horizontal, 8)
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: 0x8E2418), lineWidth: 3))
                                .rotationEffect(.degrees(-14))
                                .offset(x: side * 0.12, y: -side * 0.08)
                        }
                    }
                Text(name).font(.system(.headline, design: .serif)).foregroundStyle(Color.caseText)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(hex: 0x241B12))
        .accessibilityElement()
        .accessibilityLabel(isArrested ? "Ficha de \(name), con el sello de arresto" : "Ficha de \(name)")
        .accessibilityAddTraits(.isImage)
    }
}

/// The villain in person, in the fog, under the moon.
private struct VillainScene: View {
    let villain: DetectiveCase.Character
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width * 0.52, geo.size.height * 0.74)
            ZStack {
                LinearGradient(colors: [Color(hex: 0x0F0A06), Color(hex: 0x3A2C1A)], startPoint: .top, endPoint: .bottom)
                Circle().fill(Color(hex: 0xF3E3B5)).frame(width: side * 1.15).blur(radius: 2)
                    .offset(x: side * 0.2, y: -side * 0.18)
                    .opacity(0.9)
                VStack(spacing: 8) {
                    Portrait(look: villain.look)
                        .frame(width: side, height: side)
                        .clipShape(.ellipse)
                        .overlay(Ellipse().stroke(Color.casePaper, lineWidth: 4))
                        .shadow(color: .black.opacity(0.6), radius: 12)
                    Text(villain.name).font(.system(.title3, design: .serif).bold()).foregroundStyle(Color.caseText)
                }
                .opacity(isVisible ? 1 : 0)
                .scaleEffect(isVisible ? 1 : 0.92)
                LinearGradient(colors: [.clear, Color(hex: 0xC9AC72).opacity(0.25)], startPoint: .center, endPoint: .bottom)
                    .allowsHitTesting(false)
            }
        }
        .onAppear { withAnimation(reduceMotion ? nil : .easeOut(duration: 1.6)) { isVisible = true } }
        .accessibilityElement()
        .accessibilityLabel("\(villain.name), de pelo plateado y rebozo oscuro, con un broche de luna")
        .accessibilityAddTraits(.isImage)
    }
}

/// Old map of Mexico with the cities of the case.
struct MexicoMap: View {
    let current: City
    let destinations: [City]
    /// Cities travelled through, in order.
    let trail: [City]
    let action: (City) -> Void

    /// Piece of the map on screen, in degrees.
    private struct Region {
        var west, east, north, south: Double
        static let country = Region(west: -118.4, east: -85.6, north: 33.4, south: 13.6)

        /// Smallest piece of the country that shows these cities with room for their names,
        /// with the shape of the frame (width / height).
        static func fitting(_ cities: [City], aspect: Double) -> Region {
            var middle = ((country.north + country.south) / 2, (country.east + country.west) / 2)
            var height = max(country.north - country.south, (country.east - country.west) * cos(middle.0 * .pi / 180) / aspect)
            let latitudes = cities.map(\.latitude), longitudes = cities.map(\.longitude)
            if cities.count > 1, let south = latitudes.min(), let north = latitudes.max(),
               let west = longitudes.min(), let east = longitudes.max() {
                let center = ((north + south) / 2, (east + west) / 2)
                let needed = max(1.6, max(north - south, (east - west) * cos(center.0 * .pi / 180) / aspect) * 1.6 + 0.6)
                if needed < height { (middle, height) = (center, needed) }
            }
            let width = height * aspect / cos(middle.0 * .pi / 180)
            return Region(west: middle.1 - width / 2, east: middle.1 + width / 2, north: middle.0 + height / 2, south: middle.0 - height / 2)
        }
    }

    /// Outline as longitude and latitude, clockwise from Tijuana.
    private static let outline: [(Double, Double)] = [
        (-117.12, 32.53), (-114.72, 32.72), (-114.81, 32.49), (-111.07, 31.33), (-108.21, 31.33), (-108.21, 31.78), (-106.53, 31.78),
        (-106.2, 31.47), (-104.9, 30.6), (-104.5, 29.65), (-103.3, 29), (-102.7, 29.7), (-101.4, 29.77), (-100.65, 29.1), (-100.3, 28.28),
        (-99.5, 27.5), (-99.1, 26.4), (-98.2, 26.05), (-97.14, 25.96), (-97.5, 25), (-97.7, 24), (-97.8, 22.6), (-97.3, 21.5), (-97.1, 20.7),
        (-96.4, 19.9), (-96.1, 19.2), (-95.6, 18.7), (-94.8, 18.5), (-94.4, 18.15), (-93.5, 18.4), (-92.7, 18.6), (-91.9, 18.65), (-91.3, 18.9),
        (-90.7, 19.35), (-90.5, 19.9), (-90.4, 20.7), (-90.3, 21.05), (-89.6, 21.3), (-88.3, 21.55), (-87.1, 21.55), (-86.8, 21.15), (-87, 20.6),
        (-87.45, 20.1), (-87.5, 19.4), (-87.7, 18.7), (-87.85, 18.2), (-88.3, 18.49), (-88.5, 18.48), (-88.85, 17.9), (-89.15, 17.82),
        (-90.99, 17.82), (-90.99, 17.25), (-91.45, 17.25), (-90.7, 16.7), (-90.45, 16.07), (-91.73, 16.07), (-92.2, 15.3), (-92.1, 14.55),
        (-92.25, 14.55), (-93.2, 15.5), (-94, 16), (-94.8, 16.25), (-95.3, 16), (-96.5, 15.65), (-97.8, 15.97), (-98.6, 16.3), (-99.8, 16.75),
        (-101, 17.25), (-101.9, 17.9), (-102.7, 18.05), (-103.6, 18.4), (-104.4, 19.1), (-105.2, 19.6), (-105.7, 20.4), (-105.3, 20.7),
        (-105.3, 21.5), (-105.7, 22.3), (-106.4, 23.2), (-107.4, 24.2), (-108.2, 25), (-109.1, 25.6), (-109.4, 26.3), (-109.9, 27),
        (-110.6, 27.6), (-111.2, 28), (-112.2, 29), (-112.8, 30), (-113.1, 31.1), (-114, 31.5), (-114.8, 31.8), (-114.7, 31), (-114.6, 30),
        (-113.6, 29.3), (-112.9, 28.4), (-112.3, 27.3), (-111.4, 26.3), (-111.2, 25.4), (-110.7, 24.6), (-110.3, 24.2), (-109.5, 23.5),
        (-109.45, 23.1), (-109.9, 22.88), (-110.3, 23.4), (-111.7, 24.4), (-112.2, 25.2), (-112.2, 26), (-113.2, 26.7), (-114.3, 27.15),
        (-115, 27.8), (-114.1, 28.1), (-114.3, 28.7), (-115.6, 29.7), (-116, 30.5), (-116.6, 31.6),
    ]

    var body: some View {
        Color.casePaper.overlay {
            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    Canvas { context, _ in draw(in: &context, size) }
                    ForEach(destinations) { city in
                        Button { action(city) } label: { pin(city, Color(hex: 0x8E2418)) }
                            .buttonStyle(.plain)
                            .position(point(city, size))
                            .accessibilityHidden(true) // The list below has the same destinations.
                    }
                    pin(current, .caseInk).position(point(current, size)).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
        }
        .clipped()
        .accessibilityElement()
        .accessibilityLabel("Mapa de México. Estás en \(current.name).")
    }

    private func region(_ size: CGSize) -> Region { .fitting([current] + destinations, aspect: size.width / max(size.height, 1)) }

    private func point(_ longitude: Double, _ latitude: Double, _ size: CGSize) -> CGPoint {
        let region = region(size)
        return .init(x: (longitude - region.west) / (region.east - region.west) * size.width,
                     y: (region.north - latitude) / (region.north - region.south) * size.height)
    }

    private func point(_ city: City, _ size: CGSize) -> CGPoint { point(city.longitude, city.latitude, size) }

    private func draw(in context: inout GraphicsContext, _ size: CGSize) {
        let region = region(size)
        let step = region.north - region.south > 8 ? 5.0 : 1
        for longitude in stride(from: (region.west / step).rounded(.up) * step, through: region.east, by: step) {
            context.stroke(Path { $0.move(to: point(longitude, region.north, size)); $0.addLine(to: point(longitude, region.south, size)) }, with: .color(.caseInk.opacity(0.12)), lineWidth: 0.5)
        }
        for latitude in stride(from: (region.south / step).rounded(.up) * step, through: region.north, by: step) {
            context.stroke(Path { $0.move(to: point(region.west, latitude, size)); $0.addLine(to: point(region.east, latitude, size)) }, with: .color(.caseInk.opacity(0.12)), lineWidth: 0.5)
        }
        let land = Path { path in
            // Curves through the middle of each side, for a softer coast.
            let points = Self.outline.map { point($0.0, $0.1, size) }
            func middle(_ a: CGPoint, _ b: CGPoint) -> CGPoint { .init(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
            path.move(to: middle(points[points.count - 1], points[0]))
            for (i, p) in points.enumerated() { path.addQuadCurve(to: middle(p, points[(i + 1) % points.count]), control: p) }
            path.closeSubpath()
        }
        // Darker sea next to the coast, like in engraved maps.
        for (width, opacity) in [(14.0, 0.08), (8, 0.12), (4, 0.2)] { context.stroke(land, with: .color(.caseInk.opacity(opacity)), lineWidth: width) }
        context.fill(land, with: .color(Color(hex: 0xC6A469)))
        context.stroke(land, with: .color(Color(hex: 0x5C4022)), lineWidth: 1.2)
        let route = Path { $0.addLines(trail.map { point($0, size) }) }
        context.stroke(route, with: .color(Color(hex: 0x8E2418)), style: .init(lineWidth: 2, lineCap: .round, dash: [4, 4]))
        guard region.north - region.south > 6 else {
            if region.north - region.south < 3 {
                context.draw(Text("Valle de México").font(.system(size: 12, design: .serif).italic()).foregroundStyle(Color.caseInk.opacity(0.6)),
                             at: .init(x: size.width * 0.22, y: size.height * 0.9))
            }
            return
        }
        context.draw(Text("Golfo de México").font(.system(size: 10, design: .serif).italic()).foregroundStyle(Color.caseInk.opacity(0.6)), at: point(-93.3, 23.6, size))
        context.draw(Text("Océano Pacífico").font(.system(size: 10, design: .serif).italic()).foregroundStyle(Color.caseInk.opacity(0.6)), at: point(-109, 17.5, size))
    }

    private func pin(_ city: City, _ color: Color) -> some View {
        Circle().fill(color).strokeBorder(Color.casePaper, lineWidth: 1.5).frame(width: 12, height: 12)
            .overlay(alignment: city.label == .trailing ? .leading : .center) {
                Text(city.name)
                    .font(.system(size: 11, weight: .bold, design: .serif))
                    .foregroundStyle(Color.caseInk)
                    .shadow(color: .casePaper, radius: 1).shadow(color: .casePaper, radius: 1)
                    .fixedSize()
                    .offset(x: city.label == .trailing ? 15 : 0, y: city.label == .top ? -14 : city.label == .bottom ? 14 : 0)
            }
            .padding(10)
            .contentShape(.rect)
    }
}
