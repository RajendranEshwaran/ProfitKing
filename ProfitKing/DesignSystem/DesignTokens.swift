import SwiftUI
import UIKit

/// The Indigo glass theme. Views take every color, size, radius and font from here.
///
/// Values come from the design canvas, consolidated: two text greys instead of four,
/// three corner radii, and the accessible gain green (#087F56).
enum DesignTokens {

    /// Adaptive colors. Each has a light and a dark value.
    enum Colors {
        static let background = Color(light: 0xEEEBFF, dark: 0x0E0D1F)
        static let textPrimary = Color(light: 0x1B1A3A, dark: 0xF2F1FF)
        /// Body copy and field labels.
        static let textSecondary = Color(light: 0x5A5780, dark: 0xB4B1D6)
        /// Placeholders and quiet captions.
        static let textTertiary = Color(light: 0x6B6890, dark: 0x9693BA)

        static let accent = Color(light: 0x5B4CF5, dark: 0x9A90FF)
        static let accentPressed = Color(light: 0x4334D9, dark: 0xB8B1FF)
        static let onAccent = Color.white

        static let gain = Color(light: 0x087F56, dark: 0x34D399)
        static let loss = Color(light: 0xD2412F, dark: 0xFF7A66)
        /// Pale fills behind gain and loss text, as in price pills.
        static let gainSoft = Color(light: 0xDDF7EC, dark: 0x34D399, darkAlpha: 0.16)
        static let lossSoft = Color(light: 0xFDE7E3, dark: 0xFF7A66, darkAlpha: 0.16)
        /// Pale accent fill behind icons and the near-trigger banner.
        static let accentSoft = Color(light: 0xEFE9FF, dark: 0x9A90FF, darkAlpha: 0.18)
        /// Unfilled part of meters and the off state of switches.
        static let track = Color(light: 0xD3D0E6, dark: 0xFFFFFF, darkAlpha: 0.16)
        /// A neutral "off" or "closed" status.
        static let inactive = Color(light: 0x8C89AD, dark: 0x8C89AD)

        /// Tint laid over the glass material.
        static let glassFill = Color(light: 0xFFFFFF, lightAlpha: 0.55, dark: 0xFFFFFF, darkAlpha: 0.08)
        /// The 1pt border on glass surfaces.
        static let glassBorder = Color(light: 0xFFFFFF, lightAlpha: 0.75, dark: 0xFFFFFF, darkAlpha: 0.18)
        static let divider = Color(light: 0x5B4CF5, lightAlpha: 0.12, dark: 0xFFFFFF, darkAlpha: 0.14)

        /// High-contrast fill, used by the Continue with Apple button.
        static let inverseFill = Color(light: 0x1B1A3A, dark: 0xF2F1FF)
        static let inverseText = Color(light: 0xF5F4FF, dark: 0x1B1A3A)

        static let gradientStart = Color(hex: 0x6D5BFF)
        static let gradientEnd = Color(hex: 0x9B5CF6)
        static let accentGradient = LinearGradient(
            colors: [gradientStart, gradientEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        /// Soft color blobs behind the glass.
        static let backdropViolet = Color(light: 0x7C6CFF, lightAlpha: 0.55, dark: 0x7C6CFF, darkAlpha: 0.35)
        static let backdropSky = Color(light: 0x38BDF8, lightAlpha: 0.42, dark: 0x38BDF8, darkAlpha: 0.20)
        static let backdropPink = Color(light: 0xF472B6, lightAlpha: 0.38, dark: 0xF472B6, darkAlpha: 0.18)
        static let backdropMint = Color(light: 0x34D399, lightAlpha: 0.35, dark: 0x34D399, darkAlpha: 0.16)
    }

    /// Spacing scale in points.
    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 6
        static let s: CGFloat = 8
        static let sm: CGFloat = 10
        static let m: CGFloat = 12
        static let ml: CGFloat = 14
        static let l: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let xxxl: CGFloat = 28
        /// Top inset of a full-screen form such as Log in.
        static let screenTop: CGFloat = 48
    }

    enum Radius {
        /// Text fields and small controls.
        static let control: CGFloat = 12
        /// Cards and buttons.
        static let card: CGFloat = 16
    }

    enum Size {
        /// Apple's minimum tap target.
        static let minTapTarget: CGFloat = 44
        static let fieldHeight: CGFloat = 50
        static let fieldInset: CGFloat = 14
        static let primaryButtonHeight: CGFloat = 54
        static let secondaryButtonHeight: CGFloat = 50
        static let logoBadge: CGFloat = 56
        static let logoGlyph: CGFloat = 26
        /// Caps form width on iPad and in landscape.
        static let readableContentWidth: CGFloat = 440
        /// Caps list and detail width on iPad.
        static let wideContentWidth: CGFloat = 720
        static let sparklineWidth: CGFloat = 64
        static let sparklineHeight: CGFloat = 28
        static let chartHeight: CGFloat = 180
        static let avatar: CGFloat = 40
        static let iconBadge: CGFloat = 36
        static let meterHeight: CGFloat = 6
        static let checkbox: CGFloat = 22
        static let statusDot: CGFloat = 8
        static let strengthSegmentHeight: CGFloat = 4
        /// Minimum width of a dashboard card column on iPad.
        /// Narrowest a stat tile gets before the grid drops a column.
        static let statTileMinWidth: CGFloat = 96
        static let dashboardColumnMin: CGFloat = 340
    }

    enum Opacity {
        /// Accent fill and border of a panel inside a card.
        static let panelFill: Double = 0.6
        static let panelBorder: Double = 0.3
    }

    enum Border {
        static let hairline: CGFloat = 1
    }

    /// Fonts built on text styles, so they all scale with Dynamic Type.
    enum Typography {
        static let screenTitle = Font.system(.title, weight: .bold)
        static let body = Font.callout
        static let fieldLabel = Font.footnote.weight(.medium)
        static let fieldInput = Font.callout
        static let link = Font.subheadline.weight(.medium)
        static let linkEmphasis = Font.subheadline.weight(.semibold)
        static let footer = Font.subheadline
        static let caption = Font.footnote
        static let primaryButton = Font.headline
        static let secondaryButton = Font.callout.weight(.semibold)
        /// Titles of tab screens, as "Watchlist".
        static let largeTitle = Font.largeTitle.bold()
        /// Section and card headings, as "My stocks".
        static let sectionTitle = Font.headline
        static let rowTitle = Font.callout.weight(.semibold)
        static let rowDetail = Font.footnote
        static let rowValue = Font.callout.weight(.semibold).monospacedDigit()
        /// The big price on Stock detail.
        static let priceHero = Font.system(.largeTitle, weight: .bold).monospacedDigit()
        static let numeric = Font.footnote.weight(.semibold).monospacedDigit()
        static let chip = Font.footnote.weight(.semibold)
        static let micro = Font.caption.weight(.medium)
    }

    enum Shadows {
        /// Colored glow under gradient buttons and the logo.
        static let glow = ShadowStyle(color: Color(hex: 0x6D5BFF, alpha: 0.35), radius: 12, y: 10)
        /// Soft lift under glass cards and buttons.
        static let soft = ShadowStyle(color: Color(hex: 0x3C28A0, alpha: 0.12), radius: 16, y: 8)
        static let none = ShadowStyle(color: .clear, radius: 0, y: 0)
    }

    enum Motion {
        static let press = Animation.spring(duration: 0.2, bounce: 0.3)
        /// Scale applied to a button while it is held down.
        static let pressedScale: CGFloat = 0.97
        /// Opacity of a disabled button.
        static let disabledOpacity: Double = 0.5
    }
}

/// A drop shadow described as data, so it can live in the tokens.
struct ShadowStyle: Equatable, Sendable {
    let color: Color
    let radius: CGFloat
    var x: CGFloat = 0
    let y: CGFloat
}

extension View {
    /// Applies a shadow from the design tokens.
    func shadow(_ style: ShadowStyle) -> some View {
        shadow(color: style.color, radius: style.radius, x: style.x, y: style.y)
    }
}

extension Color {
    /// A fixed color from a 0xRRGGBB value.
    nonisolated init(hex: UInt32, alpha: Double = 1) {
        self.init(uiColor: UIColor(hex: hex, alpha: alpha))
    }

    /// A color that switches between light and dark appearance.
    nonisolated init(light: UInt32, lightAlpha: Double = 1, dark: UInt32, darkAlpha: Double = 1) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: dark, alpha: darkAlpha)
                : UIColor(hex: light, alpha: lightAlpha)
        })
    }
}

extension UIColor {
    /// A color from a 0xRRGGBB value.
    nonisolated convenience init(hex: UInt32, alpha: Double = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
