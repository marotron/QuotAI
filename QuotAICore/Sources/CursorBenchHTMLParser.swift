import Foundation

/// Parses the public CursorBench HTML table into models (same shape as `Scripts/fetch-cursorbench.py`).
public enum CursorBenchHTMLParser: Sendable {
    public static func parseModels(from html: String) -> [CursorBenchModel] {
        var models: [CursorBenchModel] = []
        var headers: [String] = []
        let rowPattern = #"<tr[^>]*>(.*?)</tr>"#
        let cellPattern = #"<t[dh][^>]*>(.*?)</t[dh]>"#

        guard let rowRegex = try? NSRegularExpression(pattern: rowPattern, options: [.caseInsensitive, .dotMatchesLineSeparators]),
              let cellRegex = try? NSRegularExpression(pattern: cellPattern, options: [.caseInsensitive, .dotMatchesLineSeparators])
        else { return [] }

        let nsHTML = html as NSString
        let full = NSRange(location: 0, length: nsHTML.length)
        for rowMatch in rowRegex.matches(in: html, options: [], range: full) {
            guard rowMatch.numberOfRanges >= 2 else { continue }
            let rowHTML = nsHTML.substring(with: rowMatch.range(at: 1))
            let rowNS = rowHTML as NSString
            let rowRange = NSRange(location: 0, length: rowNS.length)
            var cells: [String] = []
            for cellMatch in cellRegex.matches(in: rowHTML, options: [], range: rowRange) {
                guard cellMatch.numberOfRanges >= 2 else { continue }
                let raw = rowNS.substring(with: cellMatch.range(at: 1))
                cells.append(stripTags(raw))
            }
            guard !cells.isEmpty else { continue }

            if headers.isEmpty,
               cells.contains(where: { $0.lowercased() == "model" || $0.lowercased() == "score" || $0.lowercased().contains("cost") }) {
                headers = cells
                continue
            }

            let rankS: String
            let model: String
            let scoreS: String
            let costS: String
            let tokensS: String
            let stepsS: String
            if cells.count >= 6 {
                rankS = cells[0]
                model = cells[1]
                scoreS = cells[2]
                costS = cells[3]
                tokensS = cells[4]
                stepsS = cells[5]
            } else if cells.count == 5 {
                rankS = ""
                model = cells[0]
                scoreS = cells[1]
                costS = cells[2]
                tokensS = cells[3]
                stepsS = cells[4]
            } else {
                continue
            }

            guard let score = parsePercent(scoreS), let cost = parseMoney(costS) else { continue }
            let tokens = parseInt(tokensS)
            let steps = parseInt(stepsS)
            let digits = rankS.filter(\.isNumber)
            let rank = digits.isEmpty ? nil : Int(digits)
            models.append(
                CursorBenchModel(
                    rank: rank,
                    model: model,
                    score: score,
                    costPerTask: cost,
                    tokensPerTask: tokens,
                    stepsPerTask: steps
                )
            )
        }

        models.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            if lhs.costPerTask != rhs.costPerTask { return lhs.costPerTask < rhs.costPerTask }
            return lhs.model.localizedCaseInsensitiveCompare(rhs.model) == .orderedAscending
        }
        for index in models.indices where models[index].rank == nil {
            models[index].rank = index + 1
        }
        return models
    }

    public static func makeFullFixture(
        models: [CursorBenchModel],
        top: Int = CursorBenchPreferences.fullListLimit,
        asOf: String,
        source: String = "https://cursor.com/cursorbench",
        benchmark: String = "CursorBench 4.1"
    ) -> CursorBenchFixture {
        let limited = Array(models.prefix(max(1, top)))
        return CursorBenchFixture(
            source: source,
            benchmark: benchmark,
            asOf: asOf,
            maxCostPerTask: nil,
            models: limited
        )
    }

    // MARK: - Helpers

    private static func stripTags(_ html: String) -> String {
        var text = html.replacingOccurrences(
            of: #"<[^>]+>"#,
            with: " ",
            options: .regularExpression
        )
        text = text
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&quot;", with: "\"")
        return text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseMoney(_ value: String) -> Double? {
        let cleaned = value.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Double(cleaned)
    }

    private static func parsePercent(_ value: String) -> Double? {
        let cleaned = value.replacingOccurrences(of: "%", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Double(cleaned)
    }

    private static func parseInt(_ value: String) -> Int? {
        let cleaned = value.replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let number = Double(cleaned) else { return nil }
        return Int(number)
    }
}
