import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum BrandChrome {
    static let tint: Color = Color(red: 0.95, green: 0.45, blue: 0.32)
    static let controlSize: CGFloat = 34
}

struct BrandNavTile: View {
    var size: CGFloat = BrandChrome.controlSize
    var tint: Color = BrandChrome.tint

    var body: some View {
        Image("BrandMark", bundle: .module)
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .strokeBorder(tint.opacity(0.35), lineWidth: 1)
            )
            .shadow(color: tint.opacity(0.22), radius: 3, x: 0, y: 1)
            .contentShape(Rectangle())
    }
}

struct BrandNavTitle: View {
    let title: String
    var status: String?
    var tint: Color = BrandChrome.tint

    var body: some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            if let status, !status.isEmpty {
                HStack(spacing: 4) {
                    Circle()
                        .fill(tint)
                        .frame(width: 6, height: 6)
                    Text(status)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
        .frame(maxWidth: 220)
        .accessibilityElement(children: .combine)
    }
}

struct BrandCircleButtonStyle: ButtonStyle {
    var tint: Color = BrandChrome.tint
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: BrandChrome.controlSize, height: BrandChrome.controlSize)
            .background(Circle().fill(Color(uiColor: .secondarySystemGroupedBackground)))
            .overlay(Circle().strokeBorder(tint.opacity(0.28), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct BrandToolbarItem<Content: View>: ToolbarContent {
    let placement: ToolbarItemPlacement
    @ViewBuilder let content: () -> Content

    init(placement: ToolbarItemPlacement, @ViewBuilder content: @escaping () -> Content) {
        self.placement = placement
        self.content = content
    }

    var body: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: placement) { content() }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: placement) { content() }
        }
    }
}

extension View {
    func brandNavBar() -> some View {
        navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color(uiColor: .systemGroupedBackground), for: .navigationBar)
    }
}