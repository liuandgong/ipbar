import WidgetKit
import SwiftUI

struct IPBarEntry: TimelineEntry {
    let date: Date
    let result: DualIPCheckResult
}

struct IPBarProvider: TimelineProvider {
    func placeholder(in context: Context) -> IPBarEntry {
        IPBarEntry(date: Date(), result: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (IPBarEntry) -> Void) {
        if context.isPreview, let cached = IPResultCache.load() {
            completion(IPBarEntry(date: Date(), result: cached))
            return
        }
        if context.isPreview {
            completion(IPBarEntry(date: Date(), result: .sample))
            return
        }
        Task {
            let result = await IPChecker.checkAll()
            IPResultCache.save(result)
            completion(IPBarEntry(date: Date(), result: result))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<IPBarEntry>) -> Void) {
        Task {
            let result = await IPChecker.checkAll()
            IPResultCache.save(result)
            let now = Date()
            let nextRefresh = Calendar.current.date(byAdding: .minute, value: 10, to: now)
                ?? now.addingTimeInterval(600)
            let entry = IPBarEntry(date: now, result: result)
            completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
        }
    }
}

private let refreshURL = URL(string: "ipbar://refresh")!

struct IPBarWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    let entry: IPBarEntry

    private func color(for status: PlatformStatus) -> Color {
        switch status {
        case .supported:
            return Color(red: 0.20, green: 0.84, blue: 0.48)
        case .blocked:
            return Color(red: 1.00, green: 0.34, blue: 0.34)
        case .unreachable:
            return Color(red: 1.00, green: 0.72, blue: 0.22)
        }
    }

    private var overallColor: Color {
        switch entry.result.overallStatus {
        case .allSupported:
            return Color(red: 0.20, green: 0.84, blue: 0.48)
        case .partial:
            return Color(red: 1.00, green: 0.72, blue: 0.22)
        case .blocked:
            return Color(red: 1.00, green: 0.34, blue: 0.34)
        case .unreachable:
            return Color(red: 1.00, green: 0.72, blue: 0.22)
        }
    }

    private var timeText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: entry.result.checkedAt)
    }

    private var modeBadgeText: String {
        entry.result.proxyEnv.modeBadge(
            claudeIP: entry.result.claude.ip,
            directIP: entry.result.direct.ip
        )
    }

    private var routeInsightText: String {
        entry.result.proxyEnv.routeInsight(
            overallStatus: entry.result.overallStatus,
            claudeIP: entry.result.claude.ip,
            directIP: entry.result.direct.ip
        )
    }

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                mediumView
            default:
                smallView
            }
        }
        .widgetURL(refreshURL)
        .containerBackground(.fill.tertiary, for: .widget)
    }

    // MARK: - Small Widget (Compact Dual + 3 Platforms)

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: entry.result.overallStatus.sfSymbolName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(overallColor)
                    .widgetAccentable()

                Text("IP 核查")
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)

                Spacer(minLength: 2)

                Text(timeText)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.primary.opacity(0.78))
            }

            Spacer(minLength: 1)

            HStack(alignment: .center, spacing: 6) {
                countryCodePill(
                    entry.result.claude.shortCountryCode,
                    highlighted: true
                )

                Text(entry.result.claude.countryNameZh.isEmpty
                    ? entry.result.claude.shortCountryCode
                    : entry.result.claude.countryNameZh)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }

            HStack(spacing: 3) {
                Text(entry.result.claude.displayRegionCity)
                    .lineLimit(1)
                if !entry.result.claude.cfColo.isEmpty {
                    Text("· \(entry.result.claude.cfColo)")
                }
            }
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.secondary)

            Text(entry.result.claude.ip)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .minimumScaleFactor(0.78)
                .lineLimit(1)

            // Compact 3-Platform Row
            HStack(spacing: 5) {
                ForEach(entry.result.platforms) { item in
                    HStack(spacing: 2) {
                        Image(systemName: item.status.sfSymbolName)
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(color(for: item.status))
                            .widgetAccentable()
                        Text(item.compactWidgetName)
                            .font(.system(size: 8.5, weight: .semibold))
                            .lineLimit(1)
                    }
                }
            }
            .minimumScaleFactor(0.75)

            Rectangle()
                .fill(.primary.opacity(0.14))
                .frame(height: 0.5)

            HStack(spacing: 3) {
                Text("直连")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .fixedSize()

                countryCodePill(
                    entry.result.direct.shortCountryCode,
                    highlighted: false,
                    compact: true
                )
                .fixedSize()

                Text(entry.result.isSameExit ? "同出口" : entry.result.direct.ip)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .allowsTightening(true)

                Spacer(minLength: 1)

                Text(entry.result.proxyEnv.compactModeTag)
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - Medium Widget (3-Band Dual + AI Platforms)

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Band 1: Top Header Bar
            HStack(spacing: 6) {
                Image(systemName: entry.result.overallStatus.sfSymbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(overallColor)
                    .widgetAccentable()

                Text("IP 核查")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.primary)

                Text(entry.result.overallStatus.badgeLabel)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        overallColor.opacity(renderingMode == .fullColor ? 0.22 : 0.16),
                        in: Capsule()
                    )
                    .foregroundStyle(renderingMode == .fullColor ? overallColor : .primary)
                    .widgetAccentable()

                Spacer(minLength: 4)

                Text(modeBadgeText)
                    .font(.system(size: 10, weight: .semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.primary.opacity(0.10), in: Capsule())
                    .foregroundStyle(.primary.opacity(0.92))

                Link(destination: refreshURL) {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10, weight: .semibold))
                        Text(timeText)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                    }
                    .foregroundStyle(.primary.opacity(0.88))
                }
            }

            // Band 2: Two Side-by-Side IP Cards
            HStack(spacing: 8) {
                proxyExitCard
                directExitCard
            }
            .frame(maxHeight: .infinity)

            // Band 3: Bottom AI Platform Strip
            HStack(spacing: 8) {
                ForEach(entry.result.platforms) { item in
                    HStack(spacing: 3) {
                        Image(systemName: item.status.sfSymbolName)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(color(for: item.status))
                            .widgetAccentable()
                        Text(item.name)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.primary.opacity(0.95))
                    }
                }

                Spacer(minLength: 4)

                Text(routeInsightText)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.75))
                    .lineLimit(1)
            }
            .padding(.horizontal, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var proxyExitCard: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("代理出口")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(entry.result.claude.cfColo.isEmpty
                    ? (entry.result.claude.claudeReachable ? "可达" : "异常")
                    : "CF · \(entry.result.claude.cfColo)")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.primary.opacity(0.82))
            }

            HStack(alignment: .center, spacing: 6) {
                countryCodePill(entry.result.claude.shortCountryCode, highlighted: true)
                Text(entry.result.claude.countryNameZh.isEmpty
                    ? entry.result.claude.shortCountryCode
                    : entry.result.claude.countryNameZh)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Text("\(entry.result.claude.displayRegionCity) · \(entry.result.claude.networkType.compactTag)")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 0)

            Text(entry.result.claude.ip)
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var directExitCard: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("本机直连")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(entry.result.isSameExit ? "同出口" : "直连")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.82))
            }

            HStack(alignment: .center, spacing: 6) {
                countryCodePill(entry.result.direct.shortCountryCode, highlighted: false)
                Text(entry.result.direct.countryNameZh.isEmpty
                    ? entry.result.direct.shortCountryCode
                    : entry.result.direct.countryNameZh)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Text(entry.result.direct.displayLocation)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 0)

            Text(entry.result.direct.ip)
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func countryCodePill(
        _ code: String,
        highlighted: Bool,
        compact: Bool = false
    ) -> some View {
        Text(code)
            .font(.system(size: compact ? 8.5 : 10, weight: .heavy, design: .rounded))
            .monospaced()
            .padding(.horizontal, compact ? 4 : 5.5)
            .padding(.vertical, compact ? 1.5 : 2)
            .background(
                (highlighted && renderingMode == .fullColor
                    ? overallColor.opacity(0.24)
                    : Color.primary.opacity(0.14)),
                in: RoundedRectangle(cornerRadius: compact ? 4 : 5.5, style: .continuous)
            )
            .foregroundStyle(
                highlighted && renderingMode == .fullColor ? overallColor : .primary
            )
            .widgetAccentable()
    }
}

@main
struct IPBarWidget: Widget {
    let kind: String = "com.liugong.ipbar.widget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: IPBarProvider()) { entry in
            IPBarWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("IP 核查")
        .description("双路显示代理与本机 IP，核查 Claude / Gemini / OpenAI 环境")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
