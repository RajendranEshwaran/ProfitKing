import Charts
import SwiftUI

/// A price chart with a soft area fill and an optional dashed alert line.
struct PriceChartView: View {
    private let points: [PricePoint]
    private let alertLevel: Double?
    private let alertLabel: String?

    /// - Parameters:
    ///   - points: Prices, oldest first.
    ///   - alertLevel: Price of an alert to mark with a dashed line.
    ///   - alertLabel: Caption on the alert line, as "Alert ≥ $145.00".
    init(points: [PricePoint], alertLevel: Double? = nil, alertLabel: String? = nil) {
        self.points = points
        self.alertLevel = alertLevel
        self.alertLabel = alertLabel
    }

    private var isUp: Bool {
        guard let first = points.first?.price, let last = points.last?.price else { return true }
        return last >= first
    }

    private var lineColor: Color { isUp ? DesignTokens.Colors.gain : DesignTokens.Colors.loss }

    private var yDomain: ClosedRange<Double> {
        var values = points.map(\.price)
        if let alertLevel { values.append(alertLevel) }
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let pad = max((high - low) * 0.12, high * 0.002)
        return (low - pad)...(high + pad)
    }

    var body: some View {
        Chart {
            ForEach(points) { point in
                AreaMark(
                    x: .value("Time", point.date),
                    yStart: .value("Base", yDomain.lowerBound),
                    yEnd: .value("Price", point.price)
                )
                .foregroundStyle(LinearGradient(
                    colors: [lineColor.opacity(0.25), lineColor.opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                LineMark(x: .value("Time", point.date), y: .value("Price", point.price))
                    .foregroundStyle(lineColor)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            if let alertLevel {
                RuleMark(y: .value("Alert", alertLevel))
                    .foregroundStyle(DesignTokens.Colors.accent)
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                    .annotation(position: .top, alignment: .trailing) {
                        if let alertLabel {
                            Text(alertLabel)
                                .font(DesignTokens.Typography.micro)
                                .foregroundStyle(DesignTokens.Colors.accent)
                        }
                    }
            }
        }
        .chartYScale(domain: yDomain)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: DesignTokens.Size.chartHeight)
        .accessibilityElement()
        .accessibilityLabel(Text(accessibilitySummary))
    }

    private var accessibilitySummary: String {
        guard let first = points.first?.price, let last = points.last?.price else {
            return String(localized: "Price chart, no data")
        }
        let direction = isUp ? String(localized: "trending up") : String(localized: "trending down")
        var summary = String(localized: "Price chart, \(direction), from \(PriceFormat.price(first)) to \(PriceFormat.price(last))")
        if let alertLabel {
            summary += ". " + alertLabel
        }
        return summary
    }
}

#if DEBUG
private struct PriceChartPreview: View {
    private var points: [PricePoint] {
        (0..<40).map { index in
            PricePoint(date: .now.addingTimeInterval(Double(index) * 300), price: 138 + Double(index) * 0.1 + sin(Double(index) / 3))
        }
    }

    var body: some View {
        PreviewSurface {
            GlassCard {
                PriceChartView(points: points, alertLevel: 145, alertLabel: "Alert ≥ $145.00")
            }
        }
    }
}

#Preview("Light") { PriceChartPreview() }
#Preview("Dark") { PriceChartPreview().preferredColorScheme(.dark) }
#Preview("Large text") { PriceChartPreview().dynamicTypeSize(.accessibility3) }
#endif
