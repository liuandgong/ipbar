import CFNetwork
import Darwin
import Foundation

public enum IPResultCache {
    private static let storageKey = "com.liugong.ipbar.lastDualCheckResult.v3"

    public static func save(_ result: DualIPCheckResult) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(result) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    public static func load() -> DualIPCheckResult? {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(DualIPCheckResult.self, from: data)
    }
}

public enum ProxyDetector {
    public static func detect() -> ProxyEnvironment {
        let sysProxy = detectSystemProxy()
        let tun = detectTunInterface()
        return ProxyEnvironment(
            systemProxyEnabled: sysProxy.enabled,
            systemProxyEndpoint: sysProxy.endpoint,
            tunEnabled: tun.enabled,
            tunInterface: tun.interfaceName,
            tunAddress: tun.address
        )
    }

    private static func detectSystemProxy() -> (enabled: Bool, endpoint: String?) {
        guard let settings = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any] else {
            return (false, nil)
        }

        let candidates: [(enableKey: String, hostKey: String, portKey: String)] = [
            (kCFNetworkProxiesHTTPSEnable as String, kCFNetworkProxiesHTTPSProxy as String, kCFNetworkProxiesHTTPSPort as String),
            (kCFNetworkProxiesHTTPEnable as String, kCFNetworkProxiesHTTPProxy as String, kCFNetworkProxiesHTTPPort as String),
            (kCFNetworkProxiesSOCKSEnable as String, kCFNetworkProxiesSOCKSProxy as String, kCFNetworkProxiesSOCKSPort as String)
        ]

        for item in candidates {
            if let enabledNum = settings[item.enableKey] as? NSNumber, enabledNum.boolValue {
                let host = (settings[item.hostKey] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let port = (settings[item.portKey] as? NSNumber)?.intValue ?? 0
                if !host.isEmpty && port > 0 {
                    return (true, "\(host):\(port)")
                }
                return (true, nil)
            }
        }

        if let pacNum = settings[kCFNetworkProxiesProxyAutoConfigEnable as String] as? NSNumber, pacNum.boolValue {
            let pacURL = settings[kCFNetworkProxiesProxyAutoConfigURLString as String] as? String
            return (true, pacURL)
        }

        return (false, nil)
    }

    private static func detectTunInterface() -> (enabled: Bool, interfaceName: String?, address: String?) {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else {
            return (false, nil, nil)
        }
        defer { freeifaddrs(ifaddrPtr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            let interface = current.pointee
            let flags = Int32(interface.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0

            if isUp && isRunning, let addr = interface.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if name.hasPrefix("utun") {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    let result = getnameinfo(
                        addr,
                        socklen_t(addr.pointee.sa_len),
                        &hostname,
                        socklen_t(hostname.count),
                        nil,
                        0,
                        NI_NUMERICHOST
                    )
                    if result == 0 {
                        let ipString = String(cString: hostname)
                        if ipString.hasPrefix("198.18.") || ipString.hasPrefix("198.19.") {
                            return (true, name, ipString)
                        }
                    }
                }
            }
            ptr = interface.ifa_next
        }
        return (false, nil, nil)
    }
}

private struct CloudflareTrace: Sendable {
    let ip: String
    let loc: String
    let colo: String
}

private struct GeoEnrichment {
    let countryCode: String
    let region: String
    let city: String
    let isp: String
    let org: String
    let asn: String
}

private struct IPWhoIsResponse: Decodable {
    struct Connection: Decodable {
        let asn: Int?
        let org: String?
        let isp: String?
    }

    let success: Bool?
    let country_code: String?
    let region: String?
    let city: String?
    let connection: Connection?
}

private struct IPInfoResponse: Decodable {
    let country: String?
    let region: String?
    let city: String?
    let org: String?
}

private struct GeoJSResponse: Decodable {
    let country_code: String?
    let region: String?
    let city: String?
    let organization_name: String?
    let asn: Int?
}

private struct BilibiliIPResponse: Decodable {
    struct DataPayload: Decodable {
        let addr: String?
        let country: String?
        let province: String?
        let city: String?
        let isp: String?
    }

    let code: Int?
    let data: DataPayload?
}

private struct IPSBResponse: Decodable {
    let ip: String?
    let country_code: String?
    let country: String?
    let region: String?
    let city: String?
    let isp: String?
    let organization: String?
}

public enum IPChecker {
    private static func makeSession(bypassSystemProxy: Bool, timeout: TimeInterval = 5) -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout + 3
        if bypassSystemProxy {
            config.connectionProxyDictionary = [:]
        }
        return URLSession(configuration: config)
    }

    public static func checkAll() async -> DualIPCheckResult {
        let proxyEnv = ProxyDetector.detect()
        async let claudeResult = checkClaude()
        async let openAITraceResult = checkOpenAITrace()
        async let geminiReachableResult = checkGeminiReachability()
        async let directResult = checkDirect()

        let claude = await claudeResult
        let openAITrace = await openAITraceResult
        let geminiReachable = await geminiReachableResult
        var direct = await directResult

        if direct.countryCode.isEmpty && !direct.ip.isEmpty && direct.ip != "--" && direct.ip == claude.ip {
            direct = DirectIPInfo(
                ip: direct.ip,
                countryCode: claude.countryCode,
                countryNameZh: claude.countryNameZh,
                province: claude.region,
                city: claude.city,
                isp: claude.providerDisplay,
                source: direct.source,
                errorMessage: direct.errorMessage
            )
        }

        let claudeEval = ClaudeRegionPolicy.evaluatePlatform(
            name: "Claude",
            countryCode: claude.countryCode,
            reachable: claude.claudeReachable
        )
        let claudeItem = PlatformCheckItem(
            name: "Claude",
            status: claudeEval.status,
            exitIP: claude.ip == "--" ? nil : claude.ip,
            countryCode: claude.shortCountryCode,
            cfColo: claude.cfColo,
            reachable: claude.claudeReachable,
            detail: claudeEval.detail
        )

        let geminiCountry = !claude.countryCode.isEmpty ? claude.countryCode : (openAITrace?.loc ?? "")
        let geminiEval = ClaudeRegionPolicy.evaluatePlatform(
            name: "Gemini",
            countryCode: geminiCountry,
            reachable: geminiReachable
        )
        let geminiItem = PlatformCheckItem(
            name: "Gemini",
            status: geminiEval.status,
            exitIP: claude.ip == "--" ? openAITrace?.ip : claude.ip,
            countryCode: geminiCountry.isEmpty ? "--" : geminiCountry.uppercased(),
            cfColo: "",
            reachable: geminiReachable,
            detail: geminiEval.detail
        )

        let openAICountry = (openAITrace?.loc.isEmpty == false ? openAITrace?.loc : nil) ?? claude.countryCode
        let openAIIP = openAITrace?.ip ?? (claude.ip == "--" ? nil : claude.ip)
        let openAIReachable = openAITrace != nil
        let openAIEval = ClaudeRegionPolicy.evaluatePlatform(
            name: "OpenAI",
            countryCode: openAICountry,
            reachable: openAIReachable
        )
        let openAIItem = PlatformCheckItem(
            name: "OpenAI",
            status: openAIEval.status,
            exitIP: openAIIP,
            countryCode: openAICountry.isEmpty ? "--" : openAICountry.uppercased(),
            cfColo: openAITrace?.colo ?? "",
            reachable: openAIReachable,
            detail: openAIEval.detail
        )

        let platforms = [claudeItem, geminiItem, openAIItem]
        let overallStatus = ClaudeRegionPolicy.evaluateOverall(platforms: platforms)

        return DualIPCheckResult(
            claude: claude,
            direct: direct,
            proxyEnv: proxyEnv,
            platforms: platforms,
            overallStatus: overallStatus,
            checkedAt: Date()
        )
    }

    public static func check() async -> IPCheckResult {
        await checkClaude()
    }

    private static func checkOpenAITrace() async -> CloudflareTrace? {
        let session = makeSession(bypassSystemProxy: false, timeout: 4.5)
        defer { session.invalidateAndCancel() }
        return try? await fetchTrace(urlString: "https://chatgpt.com/cdn-cgi/trace", session: session)
    }

    private static func checkGeminiReachability() async -> Bool {
        let session = makeSession(bypassSystemProxy: false, timeout: 4.5)
        defer { session.invalidateAndCancel() }

        let urls = [
            "https://generativelanguage.googleapis.com/",
            "https://gemini.google.com/app"
        ]
        for urlString in urls {
            guard let url = URL(string: urlString) else { continue }
            var request = URLRequest(url: url)
            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
            do {
                let (_, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse, (200...499).contains(http.statusCode) {
                    return true
                }
            } catch {
                continue
            }
        }
        return false
    }

    public static func checkClaude() async -> IPCheckResult {
        let session = makeSession(bypassSystemProxy: false)
        defer { session.invalidateAndCancel() }

        var trace: CloudflareTrace?
        var claudeReachable = false
        var lastError: String?

        do {
            trace = try await fetchTrace(urlString: "https://claude.ai/cdn-cgi/trace", session: session)
            claudeReachable = true
        } catch {
            lastError = "claude.ai 探测失败: \(error.localizedDescription)"
        }

        if trace == nil {
            do {
                trace = try await fetchTrace(urlString: "https://www.cloudflare.com/cdn-cgi/trace", session: session)
            } catch {
                let message = lastError ?? error.localizedDescription
                return IPCheckResult(
                    ip: "--",
                    countryCode: "",
                    countryNameZh: "连接失败",
                    region: "",
                    city: "",
                    isp: "",
                    org: "",
                    asn: "",
                    cfColo: "",
                    claudeReachable: false,
                    eligibility: .unreachable,
                    eligibilityReason: "无法连接海外出口与网络探测节点",
                    networkType: .unknown,
                    checkedAt: Date(),
                    errorMessage: message
                )
            }
        }

        guard let resolvedTrace = trace else {
            return IPCheckResult(
                ip: "--",
                countryCode: "",
                countryNameZh: "连接失败",
                region: "",
                city: "",
                isp: "",
                org: "",
                asn: "",
                cfColo: "",
                claudeReachable: false,
                eligibility: .unreachable,
                eligibilityReason: "未获取到出口 IP",
                networkType: .unknown,
                checkedAt: Date(),
                errorMessage: lastError
            )
        }

        let geo = await fetchGeoEnrichment(for: resolvedTrace.ip, session: session)

        let countryCode = (geo?.countryCode.isEmpty == false ? geo?.countryCode : resolvedTrace.loc) ?? resolvedTrace.loc
        let upperCode = countryCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let countryNameZh = ClaudeRegionPolicy.chineseCountryName(for: upperCode)
        let evaluation = ClaudeRegionPolicy.evaluateEligibility(
            countryCode: upperCode,
            claudeReachable: claudeReachable
        )
        let org = geo?.org ?? ""
        let isp = geo?.isp ?? ""
        let networkType = ClaudeRegionPolicy.detectNetworkType(org: org, isp: isp)

        return IPCheckResult(
            ip: resolvedTrace.ip,
            countryCode: upperCode,
            countryNameZh: countryNameZh,
            region: geo?.region ?? "",
            city: geo?.city ?? "",
            isp: isp,
            org: org,
            asn: geo?.asn ?? "",
            cfColo: resolvedTrace.colo,
            claudeReachable: claudeReachable,
            eligibility: evaluation.eligibility,
            eligibilityReason: evaluation.reason,
            networkType: networkType,
            checkedAt: Date(),
            errorMessage: claudeReachable ? nil : lastError
        )
    }

    public static func checkDirect() async -> DirectIPInfo {
        let session = makeSession(bypassSystemProxy: true)
        defer { session.invalidateAndCancel() }

        if let bili = await fetchBilibiliDirect(session: session) {
            return bili
        }
        if let ctrip = await fetchCtripDirect(session: session) {
            return ctrip
        }
        if let ipsb = await fetchIPSBDirect(session: session) {
            return ipsb
        }

        return DirectIPInfo(
            ip: "--",
            countryCode: "",
            countryNameZh: "直连检测失败",
            province: "",
            city: "",
            isp: "",
            source: "none",
            errorMessage: "所有直连探测接口均未返回有效 IP"
        )
    }

    private static func fetchBilibiliDirect(session: URLSession) async -> DirectIPInfo? {
        guard let url = URL(string: "https://api.live.bilibili.com/xlive/web-room/v1/index/getIpInfo") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(BilibiliIPResponse.self, from: data)
            guard decoded.code == 0, let payload = decoded.data,
                  let ip = payload.addr?.trimmingCharacters(in: .whitespacesAndNewlines), !ip.isEmpty else {
                return nil
            }
            let rawCountry = payload.country?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let code = mapChineseCountryToCode(rawCountry)
            let zhName = code.isEmpty ? (rawCountry.isEmpty ? "未知地区" : rawCountry) : ClaudeRegionPolicy.chineseCountryName(for: code)
            let rawISP = payload.isp?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return DirectIPInfo(
                ip: ip,
                countryCode: code,
                countryNameZh: zhName,
                province: payload.province?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                city: payload.city?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                isp: normalizeISP(rawISP),
                source: "bilibili",
                errorMessage: nil
            )
        } catch {
            return nil
        }
    }

    private static func fetchCtripDirect(session: URLSession) async -> DirectIPInfo? {
        guard let url = URL(string: "https://cdid.c-ctrip.com/model-poc2/h") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let raw = String(data: data, encoding: .utf8) else {
                return nil
            }
            let ip = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ip.isEmpty, ip.contains(".") || ip.contains(":") else {
                return nil
            }
            let geo = await fetchGeoEnrichment(for: ip, session: session)
            let code = geo?.countryCode.uppercased() ?? ""
            let zhName = code.isEmpty ? "未知地区" : ClaudeRegionPolicy.chineseCountryName(for: code)
            let rawISP = (geo?.org.isEmpty == false ? geo?.org : geo?.isp) ?? ""
            return DirectIPInfo(
                ip: ip,
                countryCode: code,
                countryNameZh: zhName,
                province: geo?.region ?? "",
                city: geo?.city ?? "",
                isp: normalizeISP(rawISP),
                source: "ctrip",
                errorMessage: nil
            )
        } catch {
            return nil
        }
    }

    private static func fetchIPSBDirect(session: URLSession) async -> DirectIPInfo? {
        guard let url = URL(string: "https://api.ip.sb/geoip") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(IPSBResponse.self, from: data)
            guard let ip = decoded.ip?.trimmingCharacters(in: .whitespacesAndNewlines), !ip.isEmpty else {
                return nil
            }
            let code = (decoded.country_code ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let zhName = code.isEmpty ? (decoded.country ?? "未知地区") : ClaudeRegionPolicy.chineseCountryName(for: code)
            let rawISP = decoded.isp ?? decoded.organization ?? ""
            return DirectIPInfo(
                ip: ip,
                countryCode: code,
                countryNameZh: zhName,
                province: decoded.region ?? "",
                city: decoded.city ?? "",
                isp: normalizeISP(rawISP),
                source: "ip.sb",
                errorMessage: nil
            )
        } catch {
            return nil
        }
    }

    private static func mapChineseCountryToCode(_ name: String) -> String {
        switch name {
        case "中国", "中国大陆": return "CN"
        case "香港", "中国香港": return "HK"
        case "台湾", "中国台湾": return "TW"
        case "澳门", "中国澳门": return "MO"
        case "美国": return "US"
        case "日本": return "JP"
        case "新加坡": return "SG"
        case "韩国": return "KR"
        case "英国": return "GB"
        case "德国": return "DE"
        case "荷兰": return "NL"
        case "加拿大": return "CA"
        case "澳大利亚": return "AU"
        case "法国": return "FR"
        case "俄罗斯": return "RU"
        default: return ""
        }
    }

    private static func normalizeISP(_ raw: String) -> String {
        let lower = raw.lowercased()
        if lower.contains("chinanet") || raw == "电信" || raw.contains("中国电信") {
            return "中国电信"
        }
        if lower.contains("unicom") || raw == "联通" || raw.contains("中国联通") {
            return "中国联通"
        }
        if lower.contains("cmcc") || lower.contains("china mobile") || raw == "移动" || raw.contains("中国移动") {
            return "中国移动"
        }
        return raw
    }

    private static func fetchTrace(urlString: String, session: URLSession) async throws -> CloudflareTrace {
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("IPBar/1.1", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        guard let text = String(data: data, encoding: .utf8) else {
            throw URLError(.cannotDecodeContentData)
        }

        var fields: [String: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: "=", maxSplits: 1)
            if parts.count == 2 {
                fields[String(parts[0]).trimmingCharacters(in: .whitespaces)] =
                    String(parts[1]).trimmingCharacters(in: .whitespaces)
            }
        }

        guard let ip = fields["ip"], !ip.isEmpty else {
            throw URLError(.cannotParseResponse)
        }

        return CloudflareTrace(
            ip: ip,
            loc: fields["loc"] ?? "",
            colo: fields["colo"] ?? ""
        )
    }

    private static func fetchGeoEnrichment(for ip: String, session: URLSession) async -> GeoEnrichment? {
        if let whoIs = await fetchIPWhoIs(ip: ip, session: session) {
            return whoIs
        }
        if let ipInfo = await fetchIPInfo(ip: ip, session: session) {
            return ipInfo
        }
        if let geoJS = await fetchGeoJS(ip: ip, session: session) {
            return geoJS
        }
        return nil
    }

    private static func fetchIPWhoIs(ip: String, session: URLSession) async -> GeoEnrichment? {
        guard let encodedIP = ip.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://ipwho.is/\(encodedIP)") else {
            return nil
        }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(IPWhoIsResponse.self, from: data)
            if decoded.success == false {
                return nil
            }
            let asnStr = decoded.connection?.asn.map { "AS\($0)" } ?? ""
            return GeoEnrichment(
                countryCode: decoded.country_code ?? "",
                region: decoded.region ?? "",
                city: decoded.city ?? "",
                isp: decoded.connection?.isp ?? "",
                org: decoded.connection?.org ?? "",
                asn: asnStr
            )
        } catch {
            return nil
        }
    }

    private static func fetchIPInfo(ip: String, session: URLSession) async -> GeoEnrichment? {
        guard let encodedIP = ip.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://ipinfo.io/\(encodedIP)/json") else {
            return nil
        }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(IPInfoResponse.self, from: data)
            var asn = ""
            var orgName = decoded.org ?? ""
            if orgName.hasPrefix("AS") {
                let comps = orgName.split(separator: " ", maxSplits: 1)
                if comps.count == 2 {
                    asn = String(comps[0])
                    orgName = String(comps[1])
                }
            }
            return GeoEnrichment(
                countryCode: decoded.country ?? "",
                region: decoded.region ?? "",
                city: decoded.city ?? "",
                isp: orgName,
                org: orgName,
                asn: asn
            )
        } catch {
            return nil
        }
    }

    private static func fetchGeoJS(ip: String, session: URLSession) async -> GeoEnrichment? {
        guard let encodedIP = ip.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://get.geojs.io/v1/ip/geo/\(encodedIP).json") else {
            return nil
        }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(GeoJSResponse.self, from: data)
            let asnStr = decoded.asn.map { "AS\($0)" } ?? ""
            return GeoEnrichment(
                countryCode: decoded.country_code ?? "",
                region: decoded.region ?? "",
                city: decoded.city ?? "",
                isp: decoded.organization_name ?? "",
                org: decoded.organization_name ?? "",
                asn: asnStr
            )
        } catch {
            return nil
        }
    }
}
