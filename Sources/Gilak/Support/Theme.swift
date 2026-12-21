import AppKit
import GilakCore
import SwiftUI

enum Theme {
    static let accent = Color(red: 0.36, green: 0.45, blue: 0.98)
    static let cyan = Color(red: 0.13, green: 0.72, blue: 0.81)
    static let mint = Color(red: 0.18, green: 0.72, blue: 0.52)
    static let amber = Color(red: 0.95, green: 0.61, blue: 0.18)
    static let coral = Color(red: 0.93, green: 0.40, blue: 0.36)
    static let purple = Color(red: 0.60, green: 0.38, blue: 0.94)
}

enum LayoutTint {
    private static let extras: [Color] = [
        Color(red: 0.18, green: 0.58, blue: 0.68),
        Color(red: 0.78, green: 0.42, blue: 0.62),
        Color(red: 0.36, green: 0.56, blue: 0.28),
        Color(red: 0.74, green: 0.48, blue: 0.22)
    ]

    static func color(for code: String) -> Color {
        switch code {
        case "EN": return Color(red: 0.20, green: 0.50, blue: 0.94)
        case "GE": return Color(red: 0.91, green: 0.39, blue: 0.32)
        case "RU": return Color(red: 0.41, green: 0.40, blue: 0.91)
        case "UA": return Color(red: 0.93, green: 0.63, blue: 0.15)
        case "DE": return Color(red: 0.23, green: 0.45, blue: 0.35)
        case "FR": return Color(red: 0.25, green: 0.40, blue: 0.83)
        case "ES": return Color(red: 0.84, green: 0.50, blue: 0.14)
        case "TR": return Color(red: 0.80, green: 0.24, blue: 0.26)
        case "ZH": return Color(red: 0.82, green: 0.30, blue: 0.28)
        case "JA": return Color(red: 0.84, green: 0.33, blue: 0.50)
        default:
            let sum = code.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            return extras[sum % extras.count]
        }
    }
}

extension ContextScope {
    var tint: Color {
        switch self {
        case .web: return Theme.accent
        case .window: return Theme.cyan
        case .app: return Theme.purple
        }
    }
}

extension RuleOrigin {
    var systemImage: String {
        switch self {
        case .web: return "globe"
        case .window: return "macwindow"
        case .appFallback: return "app.badge"
        case .learned: return "sparkles"
        case .manual: return "hand.tap.fill"
        case .none: return "pause.circle"
        }
    }
}

extension View {
    func card(padding: CGFloat = 20) -> some View {
        modifier(CardModifier(padding: padding))
    }
}

struct CardModifier: ViewModifier {
    var padding: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.07), radius: 14, x: 0, y: 6)
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            RadialGradient(
                colors: [Theme.accent.opacity(0.11), Color.clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 560
            )
            RadialGradient(
                colors: [Theme.cyan.opacity(0.075), Color.clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

enum TimeFormat {
    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    static func relative(_ date: Date, to now: Date = Date()) -> String {
        relativeFormatter.localizedString(for: date, relativeTo: now)
    }
}
