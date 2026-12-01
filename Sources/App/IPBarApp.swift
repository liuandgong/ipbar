import AppKit
import Network
import SwiftUI
import WidgetKit

@main
struct IPBarLauncher {
    static func main() {
        if CommandLine.arguments.contains("--check") {
            runCLICheck()
            return
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }

    private static func runCLICheck() {
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            let result = await IPChecker.checkAll()
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            if let data = try? encoder.encode(result),
               let json = String(data: data, encoding: .utf8) {
                print(json)
            } else {
                print("Proxy: \(result.claude.ip) (\(result.claude.countryCode)) | Direct: \(result.direct.ip) (\(result.direct.countryCode)) | Overall: \(result.overallStatus.rawValue)")
            }
            semaphore.signal()
        }
        semaphore.wait()
    }
}

@MainActor
final class IPMonitorStore: ObservableObject {
    @Published var result: DualIPCheckResult?
    @Published var isChecking: Bool = false
    @Published var copiedTarget: String?
    @Published var launchAtLogin: Bool = LaunchAgentManager.isEnabled()

    private var pathMonitor: NWPathMonitor?
    private let monitorQueue = DispatchQueue(label: "com.liugong.ipbar.nwmonitor")
    private var debounceWorkItem: DispatchWorkItem?
    private var periodicTimer: Timer?
    private var lastSignature: String?

    var onStatusUpdate: ((DualIPCheckResult?, Bool) -> Void)?

    init() {
        if let cached = IPResultCache.load() {
            self.result = cached
            self.lastSignature = Self.signature(for: cached)
        }
    }

    func start() {
        refresh(forceReloadWidgets: true)

        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.scheduleDebouncedRefresh()
            }
        }
        monitor.start(queue: monitorQueue)
        self.pathMonitor = monitor

        periodicTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh(forceReloadWidgets: false)
            }
        }
    }

    func stop() {
        debounceWorkItem?.cancel()
        periodicTimer?.invalidate()
        periodicTimer = nil
        pathMonitor?.cancel()
        pathMonitor = nil
    }

    func refresh(forceReloadWidgets: Bool) {
        guard !isChecking else { return }
        isChecking = true
        onStatusUpdate?(result, true)

        Task {
            let fresh = await IPChecker.checkAll()
            IPResultCache.save(fresh)

            let newSig = Self.signature(for: fresh)
            let changed = newSig != self.lastSignature
            self.lastSignature = newSig
            self.result = fresh
            self.isChecking = false
            self.onStatusUpdate?(fresh, false)

            if forceReloadWidgets || changed {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    func copyIP(_ ip: String, target: String) {
        guard !ip.isEmpty, ip != "--" else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ip, forType: .string)
        copiedTarget = target
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if self.copiedTarget == target {
                self.copiedTarget = nil
            }
        }
    }

    func toggleLaunchAtLogin() {
        let target = !launchAtLogin
        if LaunchAgentManager.setEnabled(target) {
            launchAtLogin = target
        } else {
            launchAtLogin = LaunchAgentManager.isEnabled()
        }
    }

    private func scheduleDebouncedRefresh() {
        debounceWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                self?.refresh(forceReloadWidgets: true)
            }
        }
        debounceWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: item)
    }

    private static func signature(for result: DualIPCheckResult) -> String {
        let platformSig = result.platforms.map { "\($0.name):\($0.status.rawValue):\($0.countryCode)" }.joined(separator: ",")
        return [
            result.claude.ip,
            result.claude.countryCode,
            result.overallStatus.rawValue,
            result.direct.ip,
            result.direct.countryCode,
            platformSig,
            String(result.proxyEnv.systemProxyEnabled),
            String(result.proxyEnv.tunEnabled)
        ].joined(separator: "|")
    }
}

enum LaunchAgentManager {
    private static let label = "com.liugong.ipbar"

    private static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    static func isEnabled() -> Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    static func setEnabled(_ enabled: Bool) -> Bool {
        let fm = FileManager.default
        if enabled {
            let execPath = Bundle.main.executablePath ?? "/Applications/IPBar.app/Contents/MacOS/IPBar"
            let dict: [String: Any] = [
                "Label": label,
                "ProgramArguments": [execPath],
                "RunAtLoad": true,
                "KeepAlive": false
            ]
            do {
                try fm.createDirectory(
                    at: plistURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                let data = try PropertyListSerialization.data(
                    fromPropertyList: dict,
                    format: .xml,
                    options: 0
                )
                try data.write(to: plistURL, options: .atomic)
                return true
            } catch {
                return false
            }
        } else {
            if fm.fileExists(atPath: plistURL.path) {
                try? fm.removeItem(at: plistURL)
            }
            return true
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let store = IPMonitorStore()
    private var eventMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.imagePosition = .imageLeft
        }

        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 356, height: 536)
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView(store: store)
        )
        self.popover = popover

        store.onStatusUpdate = { [weak self] result, isChecking in
            self?.updateStatusButton(result: result, isChecking: isChecking)
        }
        updateStatusButton(result: store.result, isChecking: false)
        store.start()

        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            if let pop = self?.popover, pop.isShown {
                pop.performClose(nil)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.stop()
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme?.lowercased() == "ipbar" {
            if url.host == "refresh" || url.path == "/refresh" {
                store.refresh(forceReloadWidgets: true)
            }
        }
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func updateStatusButton(result: DualIPCheckResult?, isChecking: Bool) {
        guard let button = statusItem.button else { return }

        let symbolName: String
        let title: String

        if let result = result {
            symbolName = result.overallStatus.sfSymbolName
            let proxyCode = result.claude.shortCountryCode
            let directCode = result.direct.shortCountryCode
            if isChecking {
                title = " \(proxyCode)..."
            } else if result.isSameExit || directCode == "--" {
                title = " \(proxyCode)"
            } else {
                title = " \(proxyCode) | \(directCode)"
            }
        } else {
            symbolName = "globe"
            title = isChecking ? " ..." : " IP"
        }

        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "IPBar")?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        button.image = image
        button.title = title
    }
}

struct MenuBarPopoverView: View {
    @ObservedObject var store: IPMonitorStore

    private var bannerColor: Color {
        guard let result = store.result else { return .secondary }
        switch result.overallStatus {
        case .allSupported:
            return Color(red: 0.16, green: 0.78, blue: 0.44)
        case .partial, .unreachable:
            return Color(red: 0.96, green: 0.64, blue: 0.16)
        case .blocked:
            return Color(red: 0.94, green: 0.28, blue: 0.28)
        }
    }

    private func color(for status: PlatformStatus) -> Color {
        switch status {
        case .supported:
            return Color(red: 0.16, green: 0.78, blue: 0.44)
        case .blocked:
            return Color(red: 0.94, green: 0.28, blue: 0.28)
        case .unreachable:
            return Color(red: 0.96, green: 0.64, blue: 0.16)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let result = store.result {
                // Top Banner
                HStack(spacing: 10) {
                    Image(systemName: result.overallStatus.sfSymbolName)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(bannerColor)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("IP 核查 · \(result.overallStatus.bannerTitle)")
                                .font(.system(size: 13.5, weight: .bold))
                            Text(result.proxyEnv.modeBadge(
                                claudeIP: result.claude.ip,
                                directIP: result.direct.ip
                            ))
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.primary.opacity(0.10), in: Capsule())
                        }
                        Text(result.claude.eligibilityReason)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    Spacer()

                    Text(result.claude.shortCountryCode)
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(bannerColor.opacity(0.22), in: RoundedRectangle(cornerRadius: 7))
                        .foregroundStyle(bannerColor)
                }
                .padding(10)
                .background(bannerColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))

                // Card 1: AI Platforms Verification
                VStack(alignment: .leading, spacing: 6) {
                    Text("AI 平台实测（Claude / Gemini / OpenAI）")
                        .font(.system(size: 11, weight: .bold))

                    ForEach(result.platforms) { item in
                        HStack(spacing: 6) {
                            Image(systemName: item.status.sfSymbolName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(color(for: item.status))

                            Text(item.name)
                                .font(.system(size: 11.5, weight: .semibold))
                                .frame(width: 54, alignment: .leading)

                            Text(item.detail)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)

                            Spacer()

                            if let exitIP = item.exitIP, !exitIP.isEmpty {
                                Text(exitIP)
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(10)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))

                // Card 2: Proxy Exit IP
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("代理出口")
                            .font(.system(size: 11, weight: .bold))
                        Spacer()
                        copyButton(ip: result.claude.ip, target: "claude")
                    }

                    detailRow(title: "归属地", value: "\(result.claude.displayLocation) (\(result.claude.displayRegionCity))")
                    detailRow(
                        title: "运营商",
                        value: result.claude.asn.isEmpty
                            ? result.claude.providerDisplay
                            : "\(result.claude.providerDisplay) (\(result.claude.asn))"
                    )
                    detailRow(
                        title: "节点 / 属性",
                        value: "\(result.claude.cfColo.isEmpty ? "未知" : "CF · \(result.claude.cfColo)") · \(result.claude.networkType.label)"
                    )
                }
                .padding(10)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))

                // Card 3: Local Direct IP
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("本机直连（绕过系统代理）")
                            .font(.system(size: 11, weight: .bold))
                        Spacer()
                        copyButton(ip: result.direct.ip, target: "direct")
                    }

                    detailRow(title: "归属地", value: result.direct.fullLocationDisplay)
                    detailRow(title: "探测源", value: result.direct.source)
                }
                .padding(10)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))

                // Card 4: Proxy / TUN Status
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("网络接管状态")
                            .font(.system(size: 11, weight: .bold))
                        Spacer()
                        Text(result.proxyEnv.routeInsight(
                            overallStatus: result.overallStatus,
                            claudeIP: result.claude.ip,
                            directIP: result.direct.ip
                        ))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    }

                    detailRow(
                        title: "系统代理",
                        value: result.proxyEnv.systemProxyEnabled
                            ? (result.proxyEnv.systemProxyEndpoint ?? "已开启")
                            : "未开启"
                    )
                    detailRow(
                        title: "TUN 虚拟网卡",
                        value: result.proxyEnv.tunEnabled
                            ? "\(result.proxyEnv.tunInterface ?? "utun") (\(result.proxyEnv.tunAddress ?? "198.18.0.1"))"
                            : "未检测到"
                    )
                    detailRow(title: "检测时间", value: formattedTime(result.checkedAt))
                }
                .padding(10)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在探测 Claude / Gemini / OpenAI 与本机 IP...")
                        .font(.system(size: 13, weight: .medium))
                }
                .frame(maxWidth: .infinity, minHeight: 280)
            }

            // Action Controls
            HStack(spacing: 8) {
                Button {
                    store.refresh(forceReloadWidgets: true)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                        Text(store.isChecking ? "检测中..." : "立即刷新")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.isChecking)

                Button {
                    store.toggleLaunchAtLogin()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: store.launchAtLogin ? "checkmark.circle.fill" : "circle")
                        Text("开机自启")
                    }
                }
                .buttonStyle(.bordered)

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .buttonStyle(.bordered)
                .help("退出 IPBar")
            }

            Text("桌面添加：桌面右键 → 编辑小组件 → 搜索「IP 核查」拖到桌面")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(width: 356)
    }

    private func copyButton(ip: String, target: String) -> some View {
        Button {
            store.copyIP(ip, target: target)
        } label: {
            HStack(spacing: 4) {
                Text(ip)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                Image(systemName: store.copiedTarget == target ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 10))
                    .foregroundStyle(store.copiedTarget == target ? .green : .secondary)
            }
        }
        .buttonStyle(.plain)
    }

    private func detailRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.system(size: 11, weight: .medium))
                .multilineTextAlignment(.trailing)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}
