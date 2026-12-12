import SwiftUI

enum NotchPalette {
    static let surfaceTop = Color(red: 0.08, green: 0.085, blue: 0.105)
    static let surfaceBottom = Color(red: 0.11, green: 0.12, blue: 0.15)
    static let cardFill = Color.white.opacity(0.065)
    static let cardFillStrong = Color.white.opacity(0.11)
    static let cardBorder = Color.white.opacity(0.085)
    static let divider = Color.white.opacity(0.08)
    static let amber = Color(red: 0.96, green: 0.72, blue: 0.28)
    static let mint = Color(red: 0.36, green: 0.88, blue: 0.72)
    static let sky = Color(red: 0.24, green: 0.75, blue: 0.96)
    static let purple = Color(red: 0.68, green: 0.52, blue: 0.98)
    static let spotifyGreen = Color(red: 0.12, green: 0.84, blue: 0.38)
    static let darkText = Color(red: 0.10, green: 0.08, blue: 0.04)
}

struct NotchPanelShape: Shape {
    var bottomRadius: CGFloat = 24

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottomRadius))
        path.addArc(
            center: CGPoint(x: rect.maxX - bottomRadius, y: rect.maxY - bottomRadius),
            radius: bottomRadius,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX + bottomRadius, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + bottomRadius, y: rect.maxY - bottomRadius),
            radius: bottomRadius,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

struct NotchSurfaceModifier: ViewModifier {
    let useLiquidGlass: Bool
    let bottomRadius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = NotchPanelShape(bottomRadius: bottomRadius)
        content
            .background(backgroundLayer(shape: shape))
            .overlay(
                shape.stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.14), .white.opacity(0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.8
                )
            )
            .clipShape(shape)
    }

    @ViewBuilder
    private func backgroundLayer(shape: NotchPanelShape) -> some View {
        let baseGradient = LinearGradient(
            colors: [NotchPalette.surfaceTop, NotchPalette.surfaceBottom],
            startPoint: .top,
            endPoint: .bottom
        )
        if reduceTransparency {
            shape.fill(Color(nsColor: .windowBackgroundColor))
        } else if useLiquidGlass {
            if #available(macOS 26.0, *) {
                shape
                    .fill(baseGradient.opacity(0.94))
                    .glassEffect(.regular.tint(NotchPalette.surfaceTop.opacity(0.65)), in: shape)
            } else {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(baseGradient.opacity(0.88))
                }
            }
        } else {
            shape.fill(baseGradient)
        }
    }
}

// MARK: - Standardized Obsidian UI Components (matching Home)

struct NotchVerticalHairline: View {
    var body: some View {
        Rectangle()
            .fill(NotchPalette.divider)
            .frame(width: 1)
            .padding(.vertical, 6)
    }
}

struct NotchPillButton: View {
    let title: String
    var icon: String? = nil
    var tint: Color = NotchPalette.amber
    var isProminent: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 10, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isProminent ? NotchPalette.darkText : .white.opacity(0.85))
            .padding(.horizontal, isProminent ? 13 : 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isProminent ? tint : NotchPalette.cardFillStrong)
            )
        }
        .buttonStyle(.plain)
    }
}

struct NotchCircleButton: View {
    let icon: String
    var size: CGFloat = 28
    var isActive: Bool = false
    var activeTint: Color = NotchPalette.amber
    var helpText: String = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.39, weight: .semibold))
                .foregroundStyle(isActive ? NotchPalette.darkText : .white.opacity(0.82))
                .frame(width: size, height: size)
                .background(
                    Circle()
                        .fill(isActive ? activeTint : NotchPalette.cardFillStrong)
                )
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}

struct NotchSegmentControl<Option: Identifiable & Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String
    var accent: Color = NotchPalette.amber

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    Text(label(option))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isSelected ? accent : .white.opacity(0.6))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(isSelected ? accent.opacity(0.18) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(Capsule().fill(Color.white.opacity(0.06)))
    }
}

struct NotchToggleRow: View {
    let title: String
    @Binding var isOn: Bool
    var accent: Color = NotchPalette.amber

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Capsule()
                    .fill(isOn ? accent : Color.white.opacity(0.16))
                    .frame(width: 32, height: 18)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Circle()
                            .fill(isOn ? NotchPalette.darkText : .white.opacity(0.8))
                            .frame(width: 14, height: 14)
                            .padding(2)
                    }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct NotchInputField: View {
    let placeholder: String
    @Binding var text: String
    var isSecure: Bool = false

    var body: some View {
        Group {
            if isSecure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
            }
        }
        .textFieldStyle(.plain)
        .font(.system(size: 11.5))
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(NotchPalette.cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(NotchPalette.cardBorder, lineWidth: 0.75)
        )
    }
}

extension View {
    func notchSurface(useLiquidGlass: Bool, bottomRadius: CGFloat = 24) -> some View {
        modifier(NotchSurfaceModifier(useLiquidGlass: useLiquidGlass, bottomRadius: bottomRadius))
    }

    func notchCard(padding: CGFloat = 10, cornerRadius: CGFloat = 12) -> some View {
        self
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(NotchPalette.cardFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(NotchPalette.cardBorder, lineWidth: 0.75)
            )
    }

    func bentoCard() -> some View {
        notchCard()
    }
}
