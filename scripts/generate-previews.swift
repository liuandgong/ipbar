import AppKit
import SwiftUI

@main
struct PreviewGenerator {
    @MainActor
    static func main() throws {
        _ = NSApplication.shared

        let docsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("docs", isDirectory: true)
        try FileManager.default.createDirectory(at: docsDir, withIntermediateDirectories: true)

        try render(
            view: DesktopShowcaseView(),
            to: docsDir.appendingPathComponent("preview-desktop.png")
        )
        try render(
            view: MenuBarShowcaseView(),
            to: docsDir.appendingPathComponent("preview-menubar.png")
        )
        try render(
            view: SocialPreviewShowcaseView(),
            to: docsDir.appendingPathComponent("social-preview.png")
        )
        print("Generated docs/preview-desktop.png, docs/preview-menubar.png, and docs/social-preview.png")
    }

    @MainActor
    private static func render<V: View>(view: V, to url: URL) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0
        guard let nsImage = renderer.nsImage,
              let tiffData = nsImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "PreviewGenerator", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to render PNG"])
        }
        try pngData.write(to: url, options: .atomic)
    }
}

// MARK: - Sample Payloads (RFC 5737 Documentation IPs)

private let supportedSample = DualIPCheckResult.sample

private let blockedSample = DualIPCheckResult(
    claude: IPCheckResult(
        ip: "198.51.100.88",
        countryCode: "HK",
        countryNameZh: "中国香港",
        region: "Hong Kong",
        city: "Central",
        isp: "Cloudflare",
        org: "Cloudflare",
        asn: "AS13335",
        cfColo: "HKG",
        claudeReachable: true,
        eligibility: .blocked,
        eligibilityReason: "中国香港 — Claude / Gemini / OpenAI 均不支持（高封号风险）",
        networkType: .datacenter,
        checkedAt: Date()
    ),
    direct: DirectIPInfo(
        ip: "203.0.113.42",
        countryCode: "CN",
        countryNameZh: "中国大陆",
        province: "北京市",
        city: "北京市",
        isp: "中国电信",
        source: "bilibili"
    ),
    proxyEnv: ProxyEnvironment(
        systemProxyEnabled: true,
        systemProxyEndpoint: "127.0.0.1:7897",
        tunEnabled: true,
        tunInterface: "utun7",
        tunAddress: "198.18.0.1"
    ),
    platforms: [
        PlatformCheckItem(name: "Claude", status: .blocked, exitIP: "198.51.100.88", countryCode: "HK", cfColo: "HKG", reachable: true, detail: "HK · 不支持地区"),
        PlatformCheckItem(name: "Gemini", status: .blocked, exitIP: "198.51.100.88", countryCode: "HK", cfColo: "", reachable: true, detail: "HK · 不支持地区"),
        PlatformCheckItem(name: "OpenAI", status: .blocked, exitIP: "198.51.100.88", countryCode: "HK", cfColo: "HKG", reachable: true, detail: "HK · 不支持地区")
    ],
    overallStatus: .blocked,
    checkedAt: Date()
)

// MARK: - Desktop Showcase

struct DesktopShowcaseView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.24, green: 0.22, blue: 0.68),
                    Color(red: 0.44, green: 0.25, blue: 0.72),
                    Color(red: 0.14, green: 0.34, blue: 0.80)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [
                    Color(red: 0.96, green: 0.48, blue: 0.66).opacity(0.45),
                    .clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 340
            )

            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("默认毛玻璃模式 · AI 环境可用（分流正常）")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.88))

                    HStack(spacing: 18) {
                        PreviewMediumWidget(result: supportedSample, tinted: false)
                        PreviewSmallWidget(result: supportedSample, tinted: false)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("着色（Tinted）模式 · 受限节点预警示例")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.88))

                    HStack(spacing: 18) {
                        PreviewMediumWidget(result: blockedSample, tinted: true)
                        PreviewSmallWidget(result: supportedSample, tinted: true)
                    }
                }
            }
            .padding(26)
        }
        .frame(width: 580, height: 444)
    }
}

struct PreviewMediumWidget: View {
    let result: DualIPCheckResult
    let tinted: Bool

    private var overallColor: Color {
        if tinted { return .white }
        switch result.overallStatus {
        case .allSupported: return Color(red: 0.24, green: 0.90, blue: 0.56)
        case .partial, .unreachable: return Color(red: 1.00, green: 0.75, blue: 0.28)
        case .blocked: return Color(red: 1.00, green: 0.40, blue: 0.40)
        }
    }

    private func statusColor(_ status: PlatformStatus) -> Color {
        if tinted { return .white }
        switch status {
        case .supported: return Color(red: 0.24, green: 0.90, blue: 0.56)
        case .blocked: return Color(red: 1.00, green: 0.40, blue: 0.40)
        case .unreachable: return Color(red: 1.00, green: 0.75, blue: 0.28)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: result.overallStatus.sfSymbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(overallColor)

                Text("IP 核查")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.white)

                Text(result.overallStatus.badgeLabel)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(overallColor.opacity(tinted ? 0.20 : 0.22), in: Capsule())
                    .foregroundStyle(tinted ? .white : overallColor)

                Spacer()

                Text(result.proxyEnv.modeBadge(claudeIP: result.claude.ip, directIP: result.direct.ip))
                    .font(.system(size: 10, weight: .semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.white.opacity(0.14), in: Capsule())
                    .foregroundStyle(.white.opacity(0.95))

                HStack(spacing: 3) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10, weight: .semibold))
                    Text("11:25")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                }
                .foregroundStyle(.white.opacity(0.88))
            }

            HStack(spacing: 8) {
                // Left Card
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("代理出口")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.72))
                        Spacer()
                        Text("CF · \(result.claude.cfColo)")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.82))
                    }
                    HStack(spacing: 6) {
                        Text(result.claude.shortCountryCode)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 2)
                            .background((tinted ? Color.white : overallColor).opacity(0.24), in: RoundedRectangle(cornerRadius: 5.5))
                            .foregroundStyle(tinted ? .white : overallColor)
                        Text(result.claude.countryNameZh)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    Text("\(result.claude.displayRegionCity) · \(result.claude.networkType.compactTag)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(result.claude.ip)
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                // Right Card
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("本机直连")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.72))
                        Spacer()
                        Text("直连")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.82))
                    }
                    HStack(spacing: 6) {
                        Text(result.direct.shortCountryCode)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 2)
                            .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 5.5))
                            .foregroundStyle(.white)
                        Text(result.direct.countryNameZh)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    Text(result.direct.displayLocation)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(result.direct.ip)
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .frame(maxHeight: .infinity)

            HStack(spacing: 8) {
                ForEach(result.platforms) { item in
                    HStack(spacing: 3) {
                        Image(systemName: item.status.sfSymbolName)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(statusColor(item.status))
                        Text(item.name)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.95))
                    }
                }
                Spacer()
                Text(result.proxyEnv.routeInsight(overallStatus: result.overallStatus, claudeIP: result.claude.ip, directIP: result.direct.ip))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.78))
            }
            .padding(.horizontal, 2)
        }
        .padding(13)
        .frame(width: 344, height: 164)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(tinted ? Color(red: 0.16, green: 0.30, blue: 0.82).opacity(0.55) : Color.white.opacity(0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(.white.opacity(0.28), lineWidth: 0.8)
                )
        )
        .shadow(color: .black.opacity(0.24), radius: 14, y: 6)
    }
}

struct PreviewSmallWidget: View {
    let result: DualIPCheckResult
    let tinted: Bool

    private var overallColor: Color {
        tinted ? .white : Color(red: 0.24, green: 0.90, blue: 0.56)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: result.overallStatus.sfSymbolName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(overallColor)
                Text("IP 核查")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("11:25")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.82))
            }

            Spacer(minLength: 1)

            HStack(spacing: 6) {
                Text(result.claude.shortCountryCode)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(overallColor.opacity(0.24), in: RoundedRectangle(cornerRadius: 5.5))
                    .foregroundStyle(overallColor)
                Text(result.claude.countryNameZh)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }

            Text("\(result.claude.displayRegionCity) · \(result.claude.cfColo)")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)

            Text(result.claude.ip)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)

            HStack(spacing: 5) {
                ForEach(result.platforms) { item in
                    HStack(spacing: 2) {
                        Image(systemName: item.status.sfSymbolName)
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(overallColor)
                        Text(item.compactWidgetName)
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                }
            }

            Rectangle()
                .fill(.white.opacity(0.18))
                .frame(height: 0.5)

            HStack(spacing: 3) {
                Text("直连")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .fixedSize()
                Text(result.direct.shortCountryCode)
                    .font(.system(size: 8, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 3.5)
                    .padding(.vertical, 1.5)
                    .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 4))
                    .foregroundStyle(.white)
                    .fixedSize()
                Text(result.direct.ip)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .allowsTightening(true)
                Spacer(minLength: 1)
                Text(result.proxyEnv.compactModeTag)
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize()
            }
        }
        .padding(13)
        .frame(width: 164, height: 164)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(tinted ? Color(red: 0.16, green: 0.30, blue: 0.82).opacity(0.55) : Color.white.opacity(0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(.white.opacity(0.28), lineWidth: 0.8)
                )
        )
        .shadow(color: .black.opacity(0.24), radius: 14, y: 6)
    }
}

// MARK: - Menu Bar Popover Showcase

struct MenuBarShowcaseView: View {
    private let result = supportedSample

    var body: some View {
        ZStack(alignment: .topTrailing) {
            LinearGradient(
                colors: [
                    Color(red: 0.13, green: 0.16, blue: 0.30),
                    Color(red: 0.22, green: 0.24, blue: 0.45)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .trailing, spacing: 10) {
                // Simulated macOS menu bar pill
                HStack(spacing: 14) {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 12, weight: .semibold))
                        Text("US | CN")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(.white)

                    Text("12月1日 周二 11:25")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .background(.black.opacity(0.25))

                // Popover Window
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(Color(red: 0.16, green: 0.78, blue: 0.44))

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("IP 核查 · AI 环境可用")
                                    .font(.system(size: 13.5, weight: .bold))
                                Text("TUN · 分流")
                                    .font(.system(size: 10, weight: .semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.black.opacity(0.08), in: Capsule())
                            }
                            Text(result.claude.eligibilityReason)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("US")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(red: 0.16, green: 0.78, blue: 0.44).opacity(0.20), in: RoundedRectangle(cornerRadius: 7))
                            .foregroundStyle(Color(red: 0.12, green: 0.64, blue: 0.36))
                    }
                    .padding(10)
                    .background(Color(red: 0.16, green: 0.78, blue: 0.44).opacity(0.12), in: RoundedRectangle(cornerRadius: 10))

                    // Platforms
                    VStack(alignment: .leading, spacing: 6) {
                        Text("AI 平台实测（Claude / Gemini / OpenAI）")
                            .font(.system(size: 11, weight: .bold))
                        ForEach(result.platforms) { item in
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Color(red: 0.16, green: 0.78, blue: 0.44))
                                Text(item.name)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .frame(width: 54, alignment: .leading)
                                Text(item.detail)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if let ip = item.exitIP {
                                    Text(ip)
                                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .padding(10)
                    .background(.black.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))

                    // Proxy Exit
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("代理出口").font(.system(size: 11, weight: .bold))
                            Spacer()
                            Text(result.claude.ip).font(.system(size: 12, weight: .semibold, design: .monospaced))
                        }
                        popRow("归属地", "美国 · San Jose (San Jose, California)")
                        popRow("运营商", "Cloudflare (AS13335)")
                        popRow("节点 / 属性", "CF · SJC · 机房/云主机")
                    }
                    .padding(10)
                    .background(.black.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))

                    // Direct
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("本机直连（绕过系统代理）").font(.system(size: 11, weight: .bold))
                            Spacer()
                            Text(result.direct.ip).font(.system(size: 12, weight: .semibold, design: .monospaced))
                        }
                        popRow("归属地", result.direct.fullLocationDisplay)
                        popRow("探测源", "bilibili")
                    }
                    .padding(10)
                    .background(.black.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))

                    // Network Env
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("网络接管状态").font(.system(size: 11, weight: .bold))
                            Spacer()
                            Text("分流正常").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.secondary)
                        }
                        popRow("系统代理", "127.0.0.1:7897")
                        popRow("TUN 虚拟网卡", "utun7 (198.18.0.1)")
                    }
                    .padding(10)
                    .background(.black.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))

                    HStack(spacing: 8) {
                        Text("立即刷新")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 7))
                        Text("开机自启")
                            .font(.system(size: 12, weight: .medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(.black.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
                    }
                }
                .padding(14)
                .frame(width: 356)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .environment(\.colorScheme, .light)
                .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
                .padding(.trailing, 24)
            }
        }
        .frame(width: 420, height: 540)
    }

    private func popRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.system(size: 11, weight: .medium))
        }
    }
}

// MARK: - GitHub Social Preview (1280x640 @2x)

struct SocialPreviewShowcaseView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.15, blue: 0.48),
                    Color(red: 0.34, green: 0.18, blue: 0.62),
                    Color(red: 0.12, green: 0.28, blue: 0.72)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [
                    Color(red: 0.94, green: 0.42, blue: 0.64).opacity(0.45),
                    .clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 400
            )

            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(Color(red: 0.24, green: 0.90, blue: 0.56))
                        Text("IPBar")
                            .font(.system(size: 32, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                    }

                    Text("macOS 原生桌面\n「IP 核查」小组件")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineSpacing(4)

                    VStack(alignment: .leading, spacing: 6) {
                        featurePill("双路 IP 对比 · 代理 & 直连")
                        featurePill("Claude / Gemini / OpenAI 实测")
                        featurePill("macOS 14+ · Apple Silicon & Intel")
                    }
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                PreviewMediumWidget(result: supportedSample, tinted: false)
            }
            .padding(.horizontal, 34)
            .padding(.vertical, 28)
        }
        .frame(width: 640, height: 320)
    }

    private func featurePill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white.opacity(0.92))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.white.opacity(0.14), in: Capsule())
    }
}
