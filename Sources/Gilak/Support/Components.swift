import AppKit
import GilakCore
import SwiftUI

// MARK: - Brand & app icons

struct AppLogoView: View {
    var size: CGFloat = 34

    private static let bundledIcon = Bundle.main.url(forResource: "AppIcon", withExtension: "icns")
        .flatMap { NSImage(contentsOf: $0) }

    var body: some View {
        Group {
            if let icon = Self.bundledIcon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .scaleEffect(1.16)
                    .accessibilityHidden(true)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Theme.accent, Theme.cyan],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "keyboard.fill")
                        .font(.system(size: size * 0.48, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .shadow(color: Theme.accent.opacity(0.28), radius: 6, x: 0, y: 3)
            }
        }
        .frame(width: size, height: size)
    }
}

struct AppIconView: View {
    let bundleIdentifier: String?
    var size: CGFloat = 46

    var body: some View {
        Group {
            if let icon = Self.icon(for: bundleIdentifier) {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Theme.accent, Theme.cyan],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "app.fill")
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
    }

    private static func icon(for bundleIdentifier: String?) -> NSImage? {
        guard let bundleIdentifier else { return nil }
        if let running = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleIdentifier }),
           let icon = running.icon {
            return icon
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return nil
    }
}

// MARK: - Layout chips

struct LayoutBadge: View {
    let source: InputSource?
    let fallbackName: String?

    init(source: InputSource?, fallbackName: String? = nil) {
        self.source = source
        self.fallbackName = fallbackName
    }

    var body: some View {
        let code = source?.shortCode ?? "!"
        let flag = source?.flag ?? "⚠️"
        let tint = source.map { LayoutTint.color(for: $0.shortCode) } ?? Theme.amber

        HStack(spacing: 5) {
            Text(flag)
                .font(.system(size: 12))
            Text(code)
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(tint.opacity(0.15)))
        .overlay(Capsule().strokeBorder(tint.opacity(0.24), lineWidth: 0.5))
        .foregroundStyle(tint)
        .help(source?.name ?? fallbackName ?? "Saved layout is not installed")
    }
}

struct LayoutIdentityView: View {
    let source: InputSource?
    let fallbackName: String?
    let unavailable: Bool

    var body: some View {
        let tint = source.map { LayoutTint.color(for: $0.shortCode) } ?? Theme.amber
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(tint.opacity(0.15))
                Text(source?.flag ?? "⚠️")
                    .font(.system(size: 25))
            }
            .frame(width: 50, height: 50)

            VStack(alignment: .leading, spacing: 2) {
                Text(source?.name ?? fallbackName ?? "Layout unavailable")
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(unavailable ? Theme.amber : Color.secondary)
                    .lineLimit(1)
            }
        }
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Color.primary.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(tint.opacity(0.24), lineWidth: 1)
        )
    }

    private var subtitle: String {
        if unavailable {
            return "SAVED LAYOUT NOT INSTALLED"
        }
        if let source {
            return "\(source.flag) \(source.shortCode) · CURRENT LAYOUT"
        }
        return "UNAVAILABLE"
    }
}

// MARK: - Small labels

struct ScopeBadge: View {
    let scope: ContextScope
    var overrideTitle: String?

    var body: some View {
        Label(overrideTitle ?? scope.shortTitle, systemImage: scope.systemImage)
            .font(.system(size: 10.5, weight: .bold))
            .tracking(0.35)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(scope.tint.opacity(0.14)))
            .foregroundStyle(scope.tint)
    }
}

struct StatusPill: View {
    let title: String
    let tint: Color
    var systemImage: String?

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .bold))
            } else {
                Circle()
                    .fill(tint)
                    .frame(width: 7, height: 7)
            }
            Text(title)
                .font(.system(size: 12, weight: .semibold))
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Capsule().fill(tint.opacity(0.14)))
        .foregroundStyle(tint)
    }
}

// MARK: - Page scaffolding

struct PageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    private let trailing: () -> Trailing

    init(title: String, subtitle: String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 16)
            trailing()
        }
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var tint: Color = Theme.accent

    var body: some View {
        VStack(spacing: 13) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.12))
                Image(systemName: systemImage)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(tint)
            }
            .frame(width: 58, height: 58)

            Text(title)
                .font(.system(size: 16, weight: .semibold))
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: 430)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .padding(.horizontal, 24)
    }
}

struct SearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Capsule().fill(Color.primary.opacity(0.055)))
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.07), lineWidth: 1))
    }
}

struct DividerLine: View {
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.07))
            .frame(height: 1)
    }
}
