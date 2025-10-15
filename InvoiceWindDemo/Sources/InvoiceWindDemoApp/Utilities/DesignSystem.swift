import SwiftUI

enum InvoiceSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 40
}

enum InvoiceRadius {
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
}

enum InvoiceColors {
    static let background = Color(.systemBackground)
    static let surface = Color(.secondarySystemBackground)
    static let primary = Color(.label)
    static let secondaryText = Color(.secondaryLabel)
    static let border = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor(white: 0.35, alpha: 1) : UIColor(white: 0.87, alpha: 1)
    })
    static let separator = Color(.separator)
    static let primaryFill = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor.white : UIColor.black
    })
    static let primaryFillForeground = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor.black : UIColor.white
    })
    static let ghostStroke = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.6) : UIColor.black.withAlphaComponent(0.6)
    })
}

struct PrimaryFilledButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(InvoiceColors.primaryFillForeground)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(InvoiceColors.primaryFill.opacity(configuration.isPressed ? 0.85 : 1))
            .cornerRadius(InvoiceRadius.medium)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct SecondaryGhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(InvoiceColors.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .overlay(
                RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                    .stroke(InvoiceColors.ghostStroke.opacity(configuration.isPressed ? 0.5 : 1), lineWidth: 1)
            )
            .background(Color.clear)
            .cornerRadius(InvoiceRadius.medium)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct SectionHeader: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(InvoiceColors.secondaryText)
            .textCase(.uppercase)
    }
}

extension View {
    func invoiceSectionHeader() -> some View {
        modifier(SectionHeader())
    }
}

struct MinimalTextFieldModifier: ViewModifier {
    let isFocused: Bool
    func body(content: Content) -> some View {
        content
            .font(.system(size: 17))
            .padding(.vertical, InvoiceSpacing.sm)
            .padding(.horizontal, 0)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(isFocused ? InvoiceColors.primary : InvoiceColors.border)
                    .frame(height: isFocused ? 2 : 1)
                    .animation(.easeInOut(duration: 0.2), value: isFocused)
            }
    }
}

extension View {
    func minimalTextField(isFocused: Bool) -> some View {
        modifier(MinimalTextFieldModifier(isFocused: isFocused))
    }
}
