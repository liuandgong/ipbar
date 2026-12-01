import Foundation

public enum ClaudeRegionPolicy {
    /// Anthropic (Claude) official supported countries & territories (ISO 3166-1 alpha-2).
    /// Explicitly excludes CN, HK, MO, RU, BY, KP, IR, SY, CU, VE, AF, MM, SD, SS, YE, CF, CD, ER, LY, SO, NI, ZW.
    public static let supportedCountryCodes: Set<String> = [
        // North America & Caribbean
        "US", "CA", "MX", "AG", "AI", "AW", "BB", "BM", "BQ", "BS", "BZ",
        "CR", "CW", "DM", "DO", "GD", "GT", "HN", "HT", "JM", "KN", "KY",
        "LC", "MS", "PA", "PR", "SV", "SX", "TC", "TT", "VC", "VG", "VI",
        // South America
        "AR", "BO", "BR", "CL", "CO", "EC", "FK", "GF", "GY", "PE", "PY",
        "SR", "UY",
        // Europe (EU/EEA/UK/etc.)
        "AD", "AL", "AT", "AX", "BA", "BE", "BG", "CH", "CY", "CZ", "DE",
        "DK", "EE", "ES", "FI", "FO", "FR", "GB", "GG", "GI", "GL", "GR",
        "HR", "HU", "IE", "IM", "IS", "IT", "JE", "LI", "LT", "LU", "LV",
        "MC", "MD", "ME", "MK", "MT", "NL", "NO", "PL", "PT", "RO", "RS",
        "SE", "SI", "SJ", "SK", "SM", "UA", "VA", "XK",
        // Asia-Pacific (excluding CN, HK, MO, KP, MM, AF)
        "AS", "AU", "BD", "BN", "BT", "CK", "FJ", "FM", "GU", "ID", "IN",
        "JP", "KH", "KI", "KR", "LA", "LK", "MH", "MN", "MP", "MV", "MY",
        "NC", "NF", "NP", "NR", "NU", "NZ", "PF", "PG", "PH", "PK", "PW",
        "SB", "SG", "TH", "TK", "TL", "TO", "TV", "TW", "VN", "VU", "WF",
        "WS",
        // Middle East, Caucasus & Central Asia (excluding IR, SY, YE)
        "AE", "AM", "AZ", "BH", "GE", "IL", "IQ", "JO", "KG", "KW", "KZ",
        "LB", "OM", "PS", "QA", "SA", "TJ", "TM", "TR", "UZ",
        // Africa (excluding SD, SS, CF, CD, ER, LY, SO, ZW)
        "AO", "BF", "BI", "BJ", "BW", "CG", "CI", "CM", "CV", "DJ", "DZ",
        "EG", "EH", "ET", "GA", "GH", "GM", "GN", "GQ", "GW", "KE", "KM",
        "LR", "LS", "MA", "MG", "ML", "MR", "MU", "MW", "MZ", "NA", "NE",
        "NG", "RE", "RW", "SC", "SL", "SN", "ST", "SZ", "TD", "TG", "TN",
        "TZ", "UG", "YT", "ZA", "ZM"
    ]

    /// OpenAI unsupported / blocked country codes.
    private static let openAIBlockedCodes: Set<String> = [
        "CN", "HK", "MO", "RU", "BY", "KP", "IR", "SY", "CU", "VE",
        "AF", "CF", "CD", "ER", "LY", "SO", "SS", "SD", "YE"
    ]

    /// Google Gemini unsupported / blocked country codes.
    private static let geminiBlockedCodes: Set<String> = [
        "CN", "HK", "MO", "RU", "BY", "KP", "IR", "SY", "CU"
    ]

    public static let highRiskBlockedReasons: [String: String] = [
        "CN": "中国大陆 — 主流海外 AI 不支持区域（高封号风险）",
        "HK": "中国香港 — Claude / Gemini / OpenAI 均不支持（高封号风险）",
        "MO": "中国澳门 — Claude / Gemini / OpenAI 均不支持（高封号风险）",
        "RU": "俄罗斯 — 主流海外 AI 不支持区域（高封号风险）",
        "BY": "白俄罗斯 — 主流海外 AI 不支持区域（高封号风险）",
        "KP": "朝鲜 — 禁运与不支持区域",
        "IR": "伊朗 — 禁运与不支持区域",
        "SY": "叙利亚 — 禁运与不支持区域",
        "CU": "古巴 — 禁运与不支持区域",
        "VE": "委内瑞拉 — 部分 AI 平台不支持区域"
    ]

    private static let zhCountryNames: [String: String] = [
        "US": "美国",
        "JP": "日本",
        "SG": "新加坡",
        "TW": "中国台湾",
        "HK": "中国香港",
        "CN": "中国大陆",
        "MO": "中国澳门",
        "GB": "英国",
        "DE": "德国",
        "NL": "荷兰",
        "KR": "韩国",
        "CA": "加拿大",
        "AU": "澳大利亚",
        "FR": "法国",
        "RU": "俄罗斯",
        "IE": "爱尔兰",
        "CH": "瑞士",
        "SE": "瑞典",
        "NO": "挪威",
        "FI": "芬兰",
        "DK": "丹麦",
        "IT": "意大利",
        "ES": "西班牙",
        "PT": "葡萄牙",
        "PL": "波兰",
        "IN": "印度",
        "ID": "印度尼西亚",
        "MY": "马来西亚",
        "TH": "泰国",
        "VN": "越南",
        "PH": "菲律宾",
        "BR": "巴西",
        "MX": "墨西哥",
        "AR": "阿根廷",
        "CL": "智利",
        "CO": "哥伦比亚",
        "TR": "土耳其",
        "AE": "阿联酋",
        "IL": "以色列",
        "ZA": "南非",
        "NZ": "新西兰",
        "UA": "乌克兰",
        "BY": "白俄罗斯",
        "KP": "朝鲜",
        "IR": "伊朗",
        "SY": "叙利亚",
        "CU": "古巴",
        "VE": "委内瑞拉"
    ]

    private static let datacenterKeywords: [String] = [
        "amazon", "aws", "google cloud", "google llc", "microsoft", "azure",
        "digitalocean", "vultr", "linode", "akamai", "hetzner", "ovh",
        "oracle", "alibaba", "aliyun", "tencent", "cloudflare", "choopa",
        "leaseweb", "m247", "datacamp", "packethub", "zenlayer", "dmit",
        "bandwagon", "it7", "contabo", "scaleway", "upcloud", "kamatera",
        "racknerd", "colocrossing", "quadranet", "psychz", "cogent", "xtom",
        "misaka", "gcore", "cdn77", "fastly", "hosting", "datacenter",
        "data center", "server", "vps", "cloud"
    ]

    public static func chineseCountryName(for code: String) -> String {
        let upper = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !upper.isEmpty else { return "未知地区" }
        if let mapped = zhCountryNames[upper] {
            return mapped
        }
        let locale = Locale(identifier: "zh_CN")
        return locale.localizedString(forRegionCode: upper) ?? upper
    }

    public static func isClaudeSupported(_ code: String) -> Bool {
        let upper = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return !upper.isEmpty && supportedCountryCodes.contains(upper)
    }

    public static func isOpenAISupported(_ code: String) -> Bool {
        let upper = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !upper.isEmpty else { return false }
        if openAIBlockedCodes.contains(upper) { return false }
        return supportedCountryCodes.contains(upper)
    }

    public static func isGeminiSupported(_ code: String) -> Bool {
        let upper = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !upper.isEmpty else { return false }
        if geminiBlockedCodes.contains(upper) { return false }
        return supportedCountryCodes.contains(upper) || upper == "VE"
    }

    public static func evaluatePlatform(
        name: String,
        countryCode: String,
        reachable: Bool
    ) -> (status: PlatformStatus, detail: String) {
        let code = countryCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let supported: Bool
        switch name {
        case "Claude":
            supported = isClaudeSupported(code)
        case "Gemini":
            supported = isGeminiSupported(code)
        case "OpenAI":
            supported = isOpenAISupported(code)
        default:
            supported = isClaudeSupported(code)
        }

        if !code.isEmpty && !supported {
            return (.blocked, "\(code) · 不支持地区")
        }
        if !reachable {
            return (.unreachable, code.isEmpty ? "连接超时" : "\(code) · 连接超时")
        }
        if code.isEmpty {
            return (.unreachable, "地区未知")
        }
        if name == "Gemini" {
            return (.supported, "API 可达 · \(code)")
        }
        return (.supported, "\(code) · 官方支持")
    }

    public static func evaluateOverall(platforms: [PlatformCheckItem]) -> OverallAIStatus {
        guard !platforms.isEmpty else { return .unreachable }
        let supportedCount = platforms.filter { $0.status == .supported }.count
        let blockedCount = platforms.filter { $0.status == .blocked }.count

        if supportedCount == platforms.count {
            return .allSupported
        }
        if supportedCount > 0 {
            return .partial
        }
        if blockedCount > 0 {
            return .blocked
        }
        return .unreachable
    }

    public static func evaluateEligibility(
        countryCode: String,
        claudeReachable: Bool
    ) -> (eligibility: ClaudeEligibility, reason: String) {
        let code = countryCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let zhName = chineseCountryName(for: code)

        if !claudeReachable {
            if let blockedReason = highRiskBlockedReasons[code] {
                return (.blocked, blockedReason)
            }
            if !code.isEmpty && !supportedCountryCodes.contains(code) {
                return (.blocked, "\(zhName) — 不在官方支持列表中")
            }
            return (.unreachable, "无法连接探测目标（请检查代理或网络）")
        }

        if let blockedReason = highRiskBlockedReasons[code] {
            return (.blocked, blockedReason)
        }

        if supportedCountryCodes.contains(code) {
            return (.supported, "\(zhName)属于主流海外 AI 官方支持区域")
        }

        if code.isEmpty {
            return (.unreachable, "未能识别出口国家/地区")
        }

        return (.blocked, "\(zhName) — 不在官方支持列表中")
    }

    public static func detectNetworkType(org: String, isp: String) -> IPNetworkType {
        let combined = "\(org) \(isp)".lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !combined.isEmpty else { return .unknown }
        for keyword in datacenterKeywords {
            if combined.contains(keyword) {
                return .datacenter
            }
        }
        return .standard
    }
}
