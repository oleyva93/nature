import SwiftUI

/// Main button across the app.
struct PillButtonStyle: ButtonStyle {
    var color = Color.mexicanPink
    var textColor = Color.white
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 20)
            .background(color, in: .capsule)
            .contentShape(.capsule)
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Tile with a pictogram, like the Metro station icons.
struct Tile: View {
    let symbol: String
    let color: Color
    var side: CGFloat = 52
    var isActive = true

    var body: some View {
        RoundedRectangle(cornerRadius: side * 0.3)
            .fill(isActive ? color : Color.surface)
            .strokeBorder(isActive ? .clear : Color.outline, lineWidth: 3)
            .frame(width: side, height: side)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: side * 0.4, weight: .bold))
                    .foregroundStyle(isActive ? Color.white : .secondary)
            }
    }
}

/// Progress with Sol traveling along the line.
struct ProgressLine: View {
    let value: Double
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let x = (geo.size.width - 30) * min(1, max(0, value))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.outline).frame(height: 8)
                Capsule().fill(color).frame(width: x + 15, height: 8)
                SunMascot(isAnimated: true).frame(width: 30, height: 30).offset(x: x)
            }
        }
        .frame(height: 30)
        .animation(.spring(duration: 0.5, bounce: 0.35), value: value)
        .accessibilityElement()
        .accessibilityLabel("Avance")
        .accessibilityValue(Text(value, format: .percent.precision(.fractionLength(0))))
    }
}

extension View {
    func card(_ radius: CGFloat = 24) -> some View {
        background(Color.surface, in: .rect(cornerRadius: radius))
    }
}
