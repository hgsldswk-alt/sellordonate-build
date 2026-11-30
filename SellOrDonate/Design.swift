import SwiftUI
import UIKit

enum Palette {
    static let paper = Color(red: 247 / 255, green: 245 / 255, blue: 239 / 255)
    static let surface = Color(red: 255 / 255, green: 254 / 255, blue: 251 / 255)
    static let ink = Color(red: 31 / 255, green: 35 / 255, blue: 38 / 255)
    static let muted = Color(red: 81 / 255, green: 92 / 255, blue: 89 / 255)
    static let line = Color(red: 217 / 255, green: 229 / 255, blue: 223 / 255)
    static let accent = Color(red: 30 / 255, green: 140 / 255, blue: 110 / 255)
    static let accentText = Color(red: 18 / 255, green: 105 / 255, blue: 79 / 255)
    static let onAccent = Color(red: 8 / 255, green: 14 / 255, blue: 13 / 255)
    static let tint = Color(red: 225 / 255, green: 243 / 255, blue: 237 / 255)
    static let sand = Color(red: 250 / 255, green: 235 / 255, blue: 195 / 255)
    static let ochre = Color(red: 133 / 255, green: 85 / 255, blue: 22 / 255)
    static let ocean = Color(red: 28 / 255, green: 91 / 255, blue: 133 / 255)
    static let terracotta = Color(red: 153 / 255, green: 61 / 255, blue: 49 / 255)
}

extension AppTheme {
    var accent: Color {
        switch self {
        case .mint: Palette.accentText
        case .ocean: Palette.ocean
        case .terracotta: Palette.terracotta
        }
    }

    var background: Color {
        switch self {
        case .mint: Palette.paper
        case .ocean: Color(red: 0.92, green: 0.96, blue: 0.98)
        case .terracotta: Color(red: 0.99, green: 0.94, blue: 0.90)
        }
    }

    var wash: Color { self == .mint ? Palette.tint : accent.opacity(0.10) }
}

extension View {
    func panel(tinted: Bool = false) -> some View {
        background(tinted ? Palette.tint : Palette.surface, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.line).allowsHitTesting(false))
    }

    func premiumPanel() -> some View {
        background(Palette.surface, in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: Palette.ink.opacity(0.07), radius: 12, y: 4)
    }
}

struct PremiumRow: View {
    let title: String
    let benefit: String
    let icon: String
    let color: Color

    init(_ title: String, _ benefit: String, _ icon: String, _ color: Color) {
        self.title = title
        self.benefit = benefit
        self.icon = icon
        self.color = color
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.body.weight(.semibold)).foregroundStyle(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t(title)).font(.subheadline.weight(.semibold))
                Caption(L.t(benefit))
            }
            Spacer(minLength: 0)
        }.accessibilityElement(children: .combine)
    }
}

struct PremiumButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(enabled ? Color.white : Palette.muted)
            .background(enabled ? Palette.accentText : Palette.tint, in: RoundedRectangle(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.88 : 1)
    }
}

struct ActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var filled = false

    func makeBody(configuration: Configuration) -> some View {
        let prominent = filled && enabled
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(prominent ? Palette.onAccent : (enabled ? Palette.accentText : Palette.muted))
            .background(prominent ? Palette.accent : Palette.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .strokeBorder(prominent ? Palette.accent : Palette.line).allowsHitTesting(false))
            .opacity(configuration.isPressed ? 0.96 : 1)
    }
}

struct QuietStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(enabled ? Palette.accentText : Palette.muted)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.95 : 1)
    }
}

struct Caption: View {
    var value: String
    init(_ value: String) { self.value = value }

    var body: some View {
        Text(value).font(.footnote).foregroundStyle(Palette.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SheetFrame<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var background = Palette.paper
    @ViewBuilder var content: Content

    var body: some View {
        NavigationStack {
            content
                .background(background.ignoresSafeArea())
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L.t("action.close")) { dismiss() }.accessibilityIdentifier("sheet.close")
                    }
                }
        }
        .tint(Palette.accentText)
        .foregroundStyle(Palette.ink)
    }
}

struct EditorField: View {
    var title: String
    var id: String
    @Binding var value: String
    var keyboard: UIKeyboardType = .decimalPad
    var note: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Caption(title)
            TextField(title, text: $value)
                .keyboardType(keyboard)
                .font(.body.monospacedDigit())
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Palette.tint, in: RoundedRectangle(cornerRadius: 9))
                .accessibilityIdentifier(id)
            if let note { Caption(note) }
        }
    }
}
