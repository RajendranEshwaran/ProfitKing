import SwiftUI

/// One stock in a list: ticker and name, a sparkline, the price and its change.
struct StockRow: View {
    private let symbol: String
    private let name: String
    private let price: String
    private let changePercent: Double?
    private let sparkline: [Double]
    private let hasAlert: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// - Parameters:
    ///   - symbol: Ticker, as "NVDA".
    ///   - name: Company name.
    ///   - price: Formatted price, or a placeholder while loading.
    ///   - changePercent: Today's change in percent; nil while loading.
    ///   - sparkline: Recent prices for the trend line, oldest first.
    ///   - hasAlert: Shows a small bell after the ticker.
    init(
        symbol: String,
        name: String,
        price: String,
        changePercent: Double?,
        sparkline: [Double] = [],
        hasAlert: Bool = false
    ) {
        self.symbol = symbol
        self.name = name
        self.price = price
        self.changePercent = changePercent
        self.sparkline = sparkline
        self.hasAlert = hasAlert
    }

    private var trendColor: Color {
        (changePercent ?? 0) >= 0 ? DesignTokens.Colors.gain : DesignTokens.Colors.loss
    }

    var body: some View {
        // At accessibility text sizes the price moves under the name instead of squeezing it.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.s))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.m))
        layout {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                HStack(spacing: DesignTokens.Spacing.xxs) {
                    Text(symbol)
                        .font(DesignTokens.Typography.rowTitle)
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    if hasAlert {
                        Image(systemName: "bell.fill")
                            .font(DesignTokens.Typography.micro)
                            .foregroundStyle(DesignTokens.Colors.accent)
                    }
                }
                Text(name)
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: DesignTokens.Spacing.m) {
                    SparklineView(values: sparkline, color: trendColor)
                    priceColumn
                }
                priceColumn
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.l)
        .padding(.vertical, DesignTokens.Spacing.m)
        .frame(minHeight: DesignTokens.Size.minTapTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilitySummary))
    }

    private var priceColumn: some View {
        VStack(alignment: .trailing, spacing: DesignTokens.Spacing.xxs) {
            Text(price)
                .font(DesignTokens.Typography.rowValue)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .contentTransition(.numericText())
            if let changePercent {
                PricePill(percent: changePercent)
            }
        }
    }

    private var accessibilitySummary: String {
        var parts = [symbol, name, price]
        if let changePercent {
            let amount = PriceFormat.unsignedPercent(abs(changePercent), fractionDigits: 2)
            parts.append(changePercent >= 0 ? String(localized: "up \(amount)") : String(localized: "down \(amount)"))
        }
        if hasAlert {
            parts.append(String(localized: "alert set"))
        }
        return parts.joined(separator: ", ")
    }
}

#if DEBUG
private struct StockRowPreview: View {
    var body: some View {
        PreviewSurface {
            GlassRowGroup {
                StockRow(symbol: "NVDA", name: "NVIDIA Corp", price: "$142.18", changePercent: 3.42,
                         sparkline: [8, 10, 9, 13, 15, 14, 19, 22, 24], hasAlert: true)
                StockRow(symbol: "TSLA", name: "Tesla Inc", price: "$318.64", changePercent: -2.87,
                         sparkline: [24, 22, 23, 19, 17, 18, 13, 10, 7])
                StockRow(symbol: "AAPL", name: "Apple Inc", price: "—", changePercent: nil)
            }
        }
    }
}

#Preview("Light") { StockRowPreview() }
#Preview("Dark") { StockRowPreview().preferredColorScheme(.dark) }
#Preview("Large text") { StockRowPreview().dynamicTypeSize(.accessibility3) }
#endif
