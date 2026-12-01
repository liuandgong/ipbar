import Foundation

public enum ClaudeEligibility: String, Codable, Sendable, Equatable {
    case supported
    case blocked
    case unreachable

    public var shortLabel: String {
        switch self {
        case .supported:
            return "合法可用"
        case .blocked:
            return "受限地区"
        case .unreachable:
            return "无法直连"
        }
    }

    public var badgeLabel: String {
        switch self {
        case .supported:
            return "Claude 合法"
        case .blocked:
            return "受限地区"
        case .unreachable:
            return "连接异常"
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .supported:
            return "checkmark.shield.fill"
        case .blocked:
            return "xmark.shield.fill"
        case .unreachable:
            return "exclamationmark.triangle.fill"
        }
    }
}

public enum PlatformStatus: String, Codable, Sendable, Equatable {
    case supported
    case blocked
    case unreachable

    public var sfSymbolName: String {
        switch self {
        case .supported:
            return "checkmark.circle.fill"
        case .blocked:
            return "xmark.circle.fill"
        case .unreachable:
            return "exclamationmark.triangle.fill"
        }
    }

    public var shortLabel: String {
        switch self {
        case .supported:
            return "可用"
        case .blocked:
            return "受限"
        case .unreachable:
            return "异常"
        }
    }
}

public struct PlatformCheckItem: Codable, Sendable, Equatable, Identifiable {
    public let name: String
    public let status: PlatformStatus
    public let exitIP: String?
    public let countryCode: String
    public let cfColo: String
    public let reachable: Bool
    public let detail: String

    public var id: String { name }

    public init(
        name: String,
        status: PlatformStatus,
        exitIP: String?,
        countryCode: String,
        cfColo: String,
        reachable: Bool,
        detail: String
    ) {
        self.name = name
        self.status = status
        self.exitIP = exitIP
        self.countryCode = countryCode
        self.cfColo = cfColo
        self.reachable = reachable
        self.detail = detail
    }

    public var compactWidgetName: String {
        switch name {
        case "OpenAI":
            return "GPT"
        default:
            return name
        }
    }
}

public enum OverallAIStatus: String, Codable, Sendable, Equatable {
    case allSupported
    case partial
    case blocked
    case unreachable

    public var badgeLabel: String {
        switch self {
        case .allSupported:
            return "AI 可用"
        case .partial:
            return "部分受限"
        case .blocked:
            return "受限地区"
        case .unreachable:
            return "连接异常"
        }
    }

    public var bannerTitle: String {
        switch self {
        case .allSupported:
            return "AI 环境可用"
        case .partial:
            return "部分 AI 受限"
        case .blocked:
            return "受限地区"
        case .unreachable:
            return "网络异常"
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .allSupported:
            return "checkmark.shield.fill"
        case .partial:
            return "exclamationmark.shield.fill"
        case .blocked:
            return "xmark.shield.fill"
        case .unreachable:
            return "exclamationmark.triangle.fill"
        }
    }
}

public enum IPNetworkType: String, Codable, Sendable, Equatable {
    case datacenter
    case standard
    case unknown

    public var label: String {
        switch self {
        case .datacenter:
            return "机房/云主机"
        case .standard:
            return "常规 ISP"
        case .unknown:
            return "未知类型"
        }
    }

    public var compactTag: String {
        switch self {
        case .datacenter:
            return "机房"
        case .standard:
            return "常规"
        case .unknown:
            return "未知"
        }
    }
}

public struct IPCheckResult: Codable, Sendable, Equatable {
    public let ip: String
    public let countryCode: String
    public let countryNameZh: String
    public let region: String
    public let city: String
    public let isp: String
    public let org: String
    public let asn: String
    public let cfColo: String
    public let claudeReachable: Bool
    public let eligibility: ClaudeEligibility
    public let eligibilityReason: String
    public let networkType: IPNetworkType
    public let checkedAt: Date
    public let errorMessage: String?

    public init(
        ip: String,
        countryCode: String,
        countryNameZh: String,
        region: String,
        city: String,
        isp: String,
        org: String,
        asn: String,
        cfColo: String,
        claudeReachable: Bool,
        eligibility: ClaudeEligibility,
        eligibilityReason: String,
        networkType: IPNetworkType,
        checkedAt: Date = Date(),
        errorMessage: String? = nil
    ) {
        self.ip = ip
        self.countryCode = countryCode
        self.countryNameZh = countryNameZh
        self.region = region
        self.city = city
        self.isp = isp
        self.org = org
        self.asn = asn
        self.cfColo = cfColo
        self.claudeReachable = claudeReachable
        self.eligibility = eligibility
        self.eligibilityReason = eligibilityReason
        self.networkType = networkType
        self.checkedAt = checkedAt
        self.errorMessage = errorMessage
    }

    public var shortCountryCode: String {
        let code = countryCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return code.isEmpty ? "--" : code
    }

    public var flagEmoji: String {
        let code = countryCode.uppercased()
        guard code.count == 2 else { return "🌐" }
        let base: UInt32 = 127397
        var scalars = String.UnicodeScalarView()
        for scalar in code.unicodeScalars {
            guard scalar.value >= 65 && scalar.value <= 90,
                  let regional = UnicodeScalar(base + scalar.value) else {
                return "🌐"
            }
            scalars.append(regional)
        }
        return String(scalars)
    }

    public var displayLocation: String {
        var parts: [String] = []
        if !countryNameZh.isEmpty {
            parts.append(countryNameZh)
        } else if !countryCode.isEmpty {
            parts.append(countryCode)
        }
        if !city.isEmpty {
            parts.append(city)
        } else if !region.isEmpty && region != countryNameZh {
            parts.append(region)
        }
        return parts.isEmpty ? "未知归属地" : parts.joined(separator: " · ")
    }

    public var displayRegionCity: String {
        let cleanedRegion = region.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedCity = city.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanedCity.isEmpty && !cleanedRegion.isEmpty && cleanedCity != cleanedRegion {
            return "\(cleanedCity), \(cleanedRegion)"
        }
        if !cleanedCity.isEmpty {
            return cleanedCity
        }
        if !cleanedRegion.isEmpty {
            return cleanedRegion
        }
        return countryCode.isEmpty ? "位置未知" : countryCode
    }

    public var providerDisplay: String {
        let candidate = !org.isEmpty ? org : isp
        if candidate.isEmpty {
            return asn.isEmpty ? "未知运营商" : asn
        }
        return candidate
    }

    public static let sampleSupported = IPCheckResult(
        ip: "198.51.100.24",
        countryCode: "US",
        countryNameZh: "美国",
        region: "California",
        city: "San Jose",
        isp: "Cloudflare, Inc.",
        org: "Cloudflare",
        asn: "AS13335",
        cfColo: "SJC",
        claudeReachable: true,
        eligibility: .supported,
        eligibilityReason: "美国属于官方支持区域",
        networkType: .datacenter,
        checkedAt: Date(),
        errorMessage: nil
    )
}

public struct DirectIPInfo: Codable, Sendable, Equatable {
    public let ip: String
    public let countryCode: String
    public let countryNameZh: String
    public let province: String
    public let city: String
    public let isp: String
    public let source: String
    public let errorMessage: String?

    public init(
        ip: String,
        countryCode: String,
        countryNameZh: String,
        province: String,
        city: String,
        isp: String,
        source: String,
        errorMessage: String? = nil
    ) {
        self.ip = ip
        self.countryCode = countryCode
        self.countryNameZh = countryNameZh
        self.province = province
        self.city = city
        self.isp = isp
        self.source = source
        self.errorMessage = errorMessage
    }

    public var shortCountryCode: String {
        let code = countryCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return code.isEmpty ? "--" : code
    }

    public var displayLocation: String {
        let cleanCity = city.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanProvince = province.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanISP = isp.trimmingCharacters(in: .whitespacesAndNewlines)

        if !cleanCity.isEmpty && !cleanISP.isEmpty {
            return "\(cleanCity) · \(cleanISP)"
        }
        if !cleanProvince.isEmpty && !cleanCity.isEmpty && cleanProvince != cleanCity {
            return "\(cleanProvince) \(cleanCity)"
        }
        if !cleanCity.isEmpty {
            return cleanCity
        }
        if !cleanProvince.isEmpty {
            return cleanProvince
        }
        if !cleanISP.isEmpty {
            return cleanISP
        }
        return countryNameZh.isEmpty ? "位置未知" : countryNameZh
    }

    public var fullLocationDisplay: String {
        var parts: [String] = []
        if !countryNameZh.isEmpty { parts.append(countryNameZh) }
        if !province.isEmpty && province != countryNameZh { parts.append(province) }
        if !city.isEmpty && city != province { parts.append(city) }
        let place = parts.isEmpty ? "未知归属地" : parts.joined(separator: " ")
        return isp.isEmpty ? place : "\(place) · \(isp)"
    }

    public static let sampleDirect = DirectIPInfo(
        ip: "203.0.113.42",
        countryCode: "CN",
        countryNameZh: "中国大陆",
        province: "北京市",
        city: "北京市",
        isp: "中国电信",
        source: "bilibili",
        errorMessage: nil
    )
}

public struct ProxyEnvironment: Codable, Sendable, Equatable {
    public let systemProxyEnabled: Bool
    public let systemProxyEndpoint: String?
    public let tunEnabled: Bool
    public let tunInterface: String?
    public let tunAddress: String?

    public init(
        systemProxyEnabled: Bool,
        systemProxyEndpoint: String?,
        tunEnabled: Bool,
        tunInterface: String?,
        tunAddress: String?
    ) {
        self.systemProxyEnabled = systemProxyEnabled
        self.systemProxyEndpoint = systemProxyEndpoint
        self.tunEnabled = tunEnabled
        self.tunInterface = tunInterface
        self.tunAddress = tunAddress
    }

    public func modeBadge(claudeIP: String, directIP: String) -> String {
        if tunEnabled {
            if !directIP.isEmpty && directIP != "--" && directIP == claudeIP {
                return "TUN · 全局"
            }
            return "TUN · 分流"
        }
        if systemProxyEnabled {
            return "仅系统代理"
        }
        return "直连模式"
    }

    public var compactModeTag: String {
        if tunEnabled { return "TUN" }
        if systemProxyEnabled { return "代理" }
        return "直连"
    }

    public func routeInsight(
        overallStatus: OverallAIStatus,
        claudeIP: String,
        directIP: String
    ) -> String {
        switch overallStatus {
        case .blocked:
            return "请切换合规节点"
        case .partial:
            return "部分 AI 受限"
        case .unreachable:
            return "网络探测异常"
        case .allSupported:
            if !directIP.isEmpty && directIP != "--" && directIP == claudeIP {
                return "全局已接管"
            }
            if tunEnabled {
                return "分流正常"
            }
            if systemProxyEnabled {
                return "终端未走代理"
            }
            return "直连可用"
        }
    }

    public static let sample = ProxyEnvironment(
        systemProxyEnabled: true,
        systemProxyEndpoint: "127.0.0.1:7897",
        tunEnabled: true,
        tunInterface: "utun7",
        tunAddress: "198.18.0.1"
    )
}

public struct DualIPCheckResult: Codable, Sendable, Equatable {
    public let claude: IPCheckResult
    public let direct: DirectIPInfo
    public let proxyEnv: ProxyEnvironment
    public let platforms: [PlatformCheckItem]
    public let overallStatus: OverallAIStatus
    public let checkedAt: Date

    public init(
        claude: IPCheckResult,
        direct: DirectIPInfo,
        proxyEnv: ProxyEnvironment,
        platforms: [PlatformCheckItem],
        overallStatus: OverallAIStatus,
        checkedAt: Date = Date()
    ) {
        self.claude = claude
        self.direct = direct
        self.proxyEnv = proxyEnv
        self.platforms = platforms
        self.overallStatus = overallStatus
        self.checkedAt = checkedAt
    }

    public var isSameExit: Bool {
        !direct.ip.isEmpty && direct.ip != "--" && direct.ip == claude.ip
    }

    public static let sample = DualIPCheckResult(
        claude: .sampleSupported,
        direct: .sampleDirect,
        proxyEnv: .sample,
        platforms: [
            PlatformCheckItem(
                name: "Claude",
                status: .supported,
                exitIP: "198.51.100.24",
                countryCode: "US",
                cfColo: "SJC",
                reachable: true,
                detail: "US · 官方支持"
            ),
            PlatformCheckItem(
                name: "Gemini",
                status: .supported,
                exitIP: "198.51.100.24",
                countryCode: "US",
                cfColo: "",
                reachable: true,
                detail: "API 可达 · US"
            ),
            PlatformCheckItem(
                name: "OpenAI",
                status: .supported,
                exitIP: "198.51.100.24",
                countryCode: "US",
                cfColo: "SJC",
                reachable: true,
                detail: "US · 官方支持"
            )
        ],
        overallStatus: .allSupported,
        checkedAt: Date()
    )
}
