import Foundation

/// Bundled CursorBench full-list fixture (`cursorbench-top80.json`).
public struct CursorBenchFixture: Codable, Equatable, Sendable {
    public var source: String
    public var benchmark: String
    public var asOf: String
    /// Cost/task ceiling used when a filtered projection was built (USD). Nil for the full list.
    public var maxCostPerTask: Double?
    public var models: [CursorBenchModel]

    public init(
        source: String,
        benchmark: String,
        asOf: String,
        maxCostPerTask: Double? = nil,
        models: [CursorBenchModel]
    ) {
        self.source = source
        self.benchmark = benchmark
        self.asOf = asOf
        self.maxCostPerTask = maxCostPerTask
        self.models = models
    }

    public static func decode(from data: Data) throws -> CursorBenchFixture {
        try JSONDecoder().decode(CursorBenchFixture.self, from: data)
    }

    public static func load(
        from bundle: Bundle,
        resource: String = CursorBenchCatalogStore.bundledResourceName
    ) -> CursorBenchFixture? {
        guard let url = bundle.url(forResource: resource, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let fixture = try? decode(from: data)
        else { return nil }
        return fixture
    }
}

public struct CursorBenchModel: Codable, Equatable, Identifiable, Sendable {
    public var rank: Int?
    public var model: String
    public var score: Double
    public var costPerTask: Double
    public var tokensPerTask: Int?
    public var stepsPerTask: Int?

    public var id: String { "\(rank.map(String.init) ?? "x")-\(model)" }

    public init(
        rank: Int? = nil,
        model: String,
        score: Double,
        costPerTask: Double,
        tokensPerTask: Int? = nil,
        stepsPerTask: Int? = nil
    ) {
        self.rank = rank
        self.model = model
        self.score = score
        self.costPerTask = costPerTask
        self.tokensPerTask = tokensPerTask
        self.stepsPerTask = stepsPerTask
    }
}

/// Vendor family for Rankings point color + legend.
public enum CursorBenchModelFamily: String, CaseIterable, Sendable, Equatable {
    case claude
    case gemini
    case gpt
    case grok
    case meta
    case nonUS
    case other

    public var label: String {
        switch self {
        case .claude: return "Claude"
        case .gemini: return "Gemini"
        case .gpt: return "GPT"
        case .grok: return "Grok"
        case .meta: return "Meta"
        case .nonUS: return "Non-US"
        case .other: return "Other"
        }
    }

    /// Legend order matching the HTML experiment.
    public static let legendOrder: [CursorBenchModelFamily] = [
        .claude, .gemini, .gpt, .grok, .meta, .nonUS, .other
    ]

    /// sRGB 0…1 components (prototype `--rank-*` CSS vars).
    public var sRGB: (r: Double, g: Double, b: Double) {
        switch self {
        case .claude: return (0xd9 / 255, 0x77 / 255, 0x57 / 255) // Claude mascot clay orange
        case .gemini: return (0x1a / 255, 0x73 / 255, 0xe8 / 255)
        case .gpt: return (0x10 / 255, 0xa3 / 255, 0x7f / 255)
        case .grok: return (0xc0 / 255, 0x84 / 255, 0xfc / 255)
        case .meta: return (0xe1 / 255, 0x1d / 255, 0x48 / 255)
        case .nonUS: return (0xca / 255, 0x8a / 255, 0x04 / 255)
        case .other: return (0xd9 / 255, 0x46 / 255, 0xef / 255)
        }
    }

    /// Family classifier: Fable→Claude, Muse→Meta; Non-US = known non-US labs matched on name tokens.
    public static func classify(_ name: String) -> CursorBenchModelFamily {
        let n = name.lowercased()
        if n.hasPrefix("grok") { return .grok }
        if n.hasPrefix("fable") { return .claude }
        if matchesWordPrefix(n, ["opus", "sonnet", "haiku"]) { return .claude }
        if n.hasPrefix("gemini") { return .gemini }
        if n.hasPrefix("gpt-") || matchesWordPrefix(n, ["gpt"]) { return .gpt }
        if openAIReasoningPrefix(n) { return .gpt }
        if n.hasPrefix("muse") { return .meta }
        if nonUSVendor(n) { return .nonUS }
        return .other
    }
}

/// QuotAI billing lab used by the Rankings **Other only** filter.
///
/// Matches Cursor activity pool routing for Rankings names: Composer + Grok →
/// Cursor Models / Grok (excluded by **Other only**); everything else stays.
public enum CursorBenchBillingLab: String, Sendable, Equatable {
    case cursorModels
    case grok
    case other

    /// `composer*` → Cursor Models; `grok*` → Grok; else Other (incl. Haiku/Opus/Sonnet).
    public static func classify(_ name: String) -> CursorBenchBillingLab {
        let n = name.lowercased()
        if n.hasPrefix("grok") { return .grok }
        if n.hasPrefix("composer") { return .cursorModels }
        return .other
    }

    public static func isOtherModelsBilling(_ name: String) -> Bool {
        classify(name) == .other
    }

    public static func filterOtherOnly(_ models: [CursorBenchModel]) -> [CursorBenchModel] {
        models.filter { isOtherModelsBilling($0.model) }
    }
}

// MARK: - Name helpers

private func matchesWordPrefix(_ lowered: String, _ words: [String]) -> Bool {
    for word in words {
        if lowered == word { return true }
        if lowered.hasPrefix(word + " ") || lowered.hasPrefix(word + "-") || lowered.hasPrefix(word + "_") {
            return true
        }
    }
    return false
}

/// `o1` / `o3` / `o4-mini` style OpenAI reasoning ids.
private func openAIReasoningPrefix(_ lowered: String) -> Bool {
    guard lowered.first == "o", lowered.count >= 2 else { return false }
    let second = lowered[lowered.index(after: lowered.startIndex)]
    guard second.isNumber else { return false }
    if lowered.count == 2 { return true }
    let third = lowered[lowered.index(lowered.startIndex, offsetBy: 2)]
    return third == " " || third == "-" || third == "_"
}

/// Non-US lab name stems. Matched against the leading letters of each name token, so
/// "Qwen3 Coder", "GLM-5" and "Cursor Kimi K2" match, while "Yield" does not.
private let nonUSVendorStems: Set<String> = [
    // China
    "deepseek", "qwen", "glm", "chatglm", "kimi", "moonshot", "minimax", "baichuan", "internlm",
    "yi", "step", "stepfun", "ernie", "hunyuan", "doubao",
    // Elsewhere
    "mistral", "mixtral", "codestral", "magistral", "devstral", "cohere", "jamba", "falcon", "exaone",
    "hyperclova", "sarvam"
]

private func nonUSVendor(_ lowered: String) -> Bool {
    lowered.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains { token in
        nonUSVendorStems.contains(String(token.prefix(while: { $0.isLetter })))
    }
}
