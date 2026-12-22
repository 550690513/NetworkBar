import Charts
import SwiftUI

extension Color {
    /// 分类色板槽位 1/2（蓝/橙），明暗两套均通过 CVD 与对比度校验
    static let downSpeed = Color(lightHex: "#2a78d6", darkHex: "#3987e5")
    static let upSpeed = Color(lightHex: "#eb6834", darkHex: "#d95926")

    private init(lightHex: String, darkHex: String) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            NSColor(hex: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? darkHex : lightHex)
        })
    }
}

private extension NSColor {
    convenience init(hex: String) {
        var value: UInt64 = 0
        let scanner = Scanner(string: hex)
        scanner.charactersToBeSkipped = CharacterSet(charactersIn: "#")
        scanner.scanHexInt64(&value)
        self.init(
            red: CGFloat((value >> 16) & 0xff) / 255,
            green: CGFloat((value >> 8) & 0xff) / 255,
            blue: CGFloat(value & 0xff) / 255,
            alpha: 1
        )
    }
}

struct DashboardView: View {
    @ObservedObject var history: SpeedHistory

    @State private var hoverT: Double?

    /// 渲染前把 24h 样本按均值聚合到固定桶数（24h ÷ 200 ≈ 7.2 分钟一点），
    /// 避免把 8.6 万个原始样本直接喂给图表
    private static let bucketCount = 200

    private let tooltipWidth: CGFloat = 150

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                Text("仪表盘")
                    .font(.headline)
                Spacer()
                seriesLabel(color: .downSpeed, name: "下载", value: history.samples.last?.down ?? 0)
                seriesLabel(color: .upSpeed, name: "上传", value: history.samples.last?.up ?? 0)
            }
            chartCard
        }
    }

    private func seriesLabel(color: Color, name: String, value: Double) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(color)
                .frame(width: 14, height: 3)
            Text(name)
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(SpeedFormatter.string(value))
                .font(.callout.monospacedDigit())
        }
    }

    private var chartCard: some View {
        ZStack {
            chart
            if history.samples.isEmpty {
                Text("正在收集数据…")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(height: 190)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.08))
        )
    }

    /// 线与填充需要不同样式（实线 vs 渐变），拆成四个类别映射到各自样式；
    /// 图例已隐藏，类别名仅用于让 Charts 正确拆分系列（否则两条线会被串成一条）
    private enum Series {
        static let downLine = "下载"
        static let upLine = "上传"
        static let downArea = "下载·填充"
        static let upArea = "上传·填充"
    }

    private var chart: some View {
        let now = Date().timeIntervalSinceReferenceDate
        // 显示窗口：数据起点到现在，封顶 24h。起步阶段窗口随数据量放大，
        // 避免几分钟的样本在 24h 全窗里被压成右缘一个看不见的点
        let earliest = history.samples.first?.t ?? now
        let windowStart = min(max(now - SpeedHistory.retention, earliest - 5), now - 30)
        let span = now - windowStart
        let (pts, peak) = aggregate(windowStart: windowStart, span: span)
        return Chart {
            ForEach(pts, id: \.t) { p in
                AreaMark(x: .value("时间", p.t), y: .value("速度", p.down))
                    .foregroundStyle(by: .value("系列", Series.downArea))
                AreaMark(x: .value("时间", p.t), y: .value("速度", p.up))
                    .foregroundStyle(by: .value("系列", Series.upArea))
                LineMark(x: .value("时间", p.t), y: .value("速度", p.down))
                    .foregroundStyle(by: .value("系列", Series.downLine))
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                LineMark(x: .value("时间", p.t), y: .value("速度", p.up))
                    .foregroundStyle(by: .value("系列", Series.upLine))
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            if let hp = hoverPoint(in: pts) {
                RuleMark(x: .value("时间", hp.t))
                    .foregroundStyle(Color.primary.opacity(0.25))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                PointMark(x: .value("时间", hp.t), y: .value("速度", hp.down))
                    .symbolSize(88)
                    .foregroundStyle(Color(nsColor: .controlBackgroundColor))
                PointMark(x: .value("时间", hp.t), y: .value("速度", hp.down))
                    .symbolSize(48)
                    .foregroundStyle(Color.downSpeed)
                PointMark(x: .value("时间", hp.t), y: .value("速度", hp.up))
                    .symbolSize(88)
                    .foregroundStyle(Color(nsColor: .controlBackgroundColor))
                PointMark(x: .value("时间", hp.t), y: .value("速度", hp.up))
                    .symbolSize(48)
                    .foregroundStyle(Color.upSpeed)
            }
        }
        .chartForegroundStyleScale([
            Series.downArea: AnyShapeStyle(LinearGradient(
                colors: [Color.downSpeed.opacity(0.16), Color.downSpeed.opacity(0.01)],
                startPoint: .top, endPoint: .bottom
            )),
            Series.downLine: AnyShapeStyle(Color.downSpeed),
            Series.upArea: AnyShapeStyle(LinearGradient(
                colors: [Color.upSpeed.opacity(0.16), Color.upSpeed.opacity(0.01)],
                startPoint: .top, endPoint: .bottom
            )),
            Series.upLine: AnyShapeStyle(Color.upSpeed),
        ] as KeyValuePairs<String, AnyShapeStyle>)
        .chartXScale(domain: windowStart...now)
        .chartYScale(domain: 0...niceCeil(max(1024, peak)))
        .chartLegend(.hidden)
        .chartXAxis { xAxisMarks(span: span) }
        .chartYAxis { yAxisMarks }
        .chartOverlay { proxy in
            GeometryReader { geo in
                hoverLayer(proxy: proxy, geo: geo, pts: pts, span: span)
            }
        }
    }

    private func xAxisMarks(span: TimeInterval) -> some AxisContent {
        AxisMarks(values: .automatic(desiredCount: 4)) { value in
            AxisValueLabel {
                if let t = value.as(Double.self) {
                    Text(Date(timeIntervalSinceReferenceDate: t), format: timeFormat(span: span))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    /// 窗口较短时带上秒，否则分钟级的刻度会全部相同
    private func timeFormat(span: TimeInterval) -> Date.FormatStyle {
        span < 900 ? .dateTime.hour().minute().second() : .dateTime.hour().minute()
    }

    private var yAxisMarks: some AxisContent {
        AxisMarks(values: .automatic(desiredCount: 4)) { value in
            AxisGridLine()
                .foregroundStyle(Color.primary.opacity(0.08))
            AxisValueLabel {
                if let v = value.as(Double.self) {
                    Text(SpeedFormatter.short(v))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    @ViewBuilder
    private func hoverLayer(proxy: ChartProxy, geo: GeometryProxy, pts: [SpeedSample], span: TimeInterval) -> some View {
        Rectangle()
            .fill(Color.clear)
            .contentShape(Rectangle())
            .onContinuousHover(coordinateSpace: .local) { phase in
                switch phase {
                case .active(let location):
                    hoverT = proxy.value(atX: location.x, as: Double.self) ?? hoverT
                case .ended:
                    hoverT = nil
                @unknown default:
                    break
                }
            }
        if let hp = hoverPoint(in: pts),
           let pos = proxy.position(for: (x: hp.t, y: max(hp.down, hp.up))) {
            tooltip(pt: hp, span: span)
                .frame(width: tooltipWidth, alignment: .leading)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.primary.opacity(0.12))
                )
                .position(x: tooltipX(for: pos.x, in: geo), y: tooltipY(for: pos.y))
        }
    }

    private func tooltipX(for x: CGFloat, in geo: GeometryProxy) -> CGFloat {
        let half = tooltipWidth / 2
        // 靠近右缘时翻到十字线左侧，避免被裁掉
        return x + half + 14 > geo.size.width ? x - half - 14 : x + half + 14
    }

    private func tooltipY(for y: CGFloat) -> CGFloat {
        y > 96 ? y - 50 : y + 46
    }

    private func tooltip(pt: SpeedSample, span: TimeInterval) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(Date(timeIntervalSinceReferenceDate: pt.t), format: timeFormat(span: span))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            tooltipRow(color: .downSpeed, name: "下载", value: pt.down)
            tooltipRow(color: .upSpeed, name: "上传", value: pt.up)
        }
        .padding(8)
    }

    private func tooltipRow(color: Color, name: String, value: Double) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 1)
                .fill(color)
                .frame(width: 10, height: 2)
            Text(SpeedFormatter.string(value))
                .font(.caption.monospacedDigit())
                .fontWeight(.semibold)
            Text(name)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// 聚合步长 = 窗口宽度 ÷ 桶数：满 24h 时约 7.2 分钟/点，
    /// 数据不满时窗口自适应变小，步长随之缩短到接近原始 1s 采样
    private func aggregate(windowStart: TimeInterval, span: TimeInterval) -> (points: [SpeedSample], peak: Double) {
        let n = Self.bucketCount
        let width = span / Double(n)
        var sumDown = [Double](repeating: 0, count: n)
        var sumUp = [Double](repeating: 0, count: n)
        var count = [Double](repeating: 0, count: n)
        for s in history.samples where s.t >= windowStart {
            let i = min(n - 1, Int((s.t - windowStart) / width))
            sumDown[i] += s.down
            sumUp[i] += s.up
            count[i] += 1
        }
        var pts: [SpeedSample] = []
        var peak: Double = 0
        pts.reserveCapacity(n)
        for i in 0..<n where count[i] > 0 {
            let down = sumDown[i] / count[i]
            let up = sumUp[i] / count[i]
            pts.append(SpeedSample(t: windowStart + width * (Double(i) + 0.5), down: down, up: up))
            peak = max(peak, down, up)
        }
        return (pts, peak)
    }

    private func hoverPoint(in pts: [SpeedSample]) -> SpeedSample? {
        guard let hoverT, !pts.isEmpty else { return nil }
        return pts.min { abs($0.t - hoverT) < abs($1.t - hoverT) }
    }

    /// 把峰值抬升到 1/1.5/2/5×10ⁿ 这类整数刻度上，避免折线贴顶
    private func niceCeil(_ value: Double) -> Double {
        let base = pow(10, floor(log10(value)))
        let m = value / base
        let factor = [1, 1.2, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10].first { $0 >= m } ?? 10
        return factor * base
    }
}
