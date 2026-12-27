import Foundation
import NaturalLanguage

struct KeywordScore: Hashable, Identifiable {
    let token: String
    let score: Double
    let occurrences: Int
    let documentFrequency: Int

    var id: String { token }
}

enum TitleAnalyzer {
    private static let stopWords: Set<String> = [
        "的", "了", "和", "是", "在", "我", "你", "他", "她", "它", "们", "这", "那",
        "一个", "一种", "这个", "那个", "我们", "你们", "他们", "自己", "什么", "怎么",
        "如何", "为什么", "吗", "呢", "啊", "吧", "都", "也", "就", "还", "又", "很",
        "有", "没有", "不是", "可以", "能", "会", "要", "把", "被", "给", "让", "为",
        "与", "及", "或", "而", "但", "却", "因为", "所以", "如果", "然后", "还是",
        "一个", "一次", "一集", "一期", "最", "更", "太", "真", "这个", "这些", "那些"
    ]

    private static let benefitWords: [String] = [
        "教程", "攻略", "教学", "指南", "方法", "技巧", "公式", "清单", "盘点", "合集",
        "推荐", "实测", "测评", "评测", "避坑", "对比", "复盘", "总结", "入门", "学会",
        "教你", "带你", "手把手", "必看", "不要", "千万", "别再", "终于", "原来"
    ]

    static func tokens(in text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        var result: [String] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let token = String(text[range])
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            if token.count > 1, !stopWords.contains(token) {
                result.append(token)
            }
            return true
        }
        return result
    }

    /// Surface patterns that are useful to show as "标题套路".
    static func signals(for title: String) -> [String] {
        var result: [String] = []

        func has(_ words: [String]) -> Bool {
            words.contains { title.localizedCaseInsensitiveContains($0) }
        }

        if title.range(of: "[0-9０-９]", options: .regularExpression) != nil {
            result.append("数字")
        }
        if title.contains("？") || title.contains("?") || has(["为什么", "怎么", "如何", "吗", "凭什么"]) {
            result.append("问句")
        }
        if has(["教程", "攻略", "教学", "指南", "手把手", "教你", "入门", "方法"]) {
            result.append("教程攻略")
        }
        if has(["实测", "测评", "评测", "开箱", "体验", "避坑", "踩雷"]) {
            result.append("实测避坑")
        }
        if has(["对比", "VS", "vs", "还是", "反差", "竟然", "居然", "没想到"]) {
            result.append("对比反差")
        }
        if has(["盘点", "合集", "清单", "盘点", "TOP", "Top", "推荐", "排行"]) {
            result.append("清单盘点")
        }
        if has(["我", "终于", "崩溃", "治愈", "泪目", "回忆", "经历", "故事", "告别"]) {
            result.append("情绪故事")
        }
        if has(["官宣", "爆料", "消息", "回应", "宣布", "发布会", "热搜", "突发"]) {
            result.append("新闻吃瓜")
        }
        return result
    }

    /// A transparent, small scoring rubric (0...20). It is a writing checklist,
    /// not a claim about actual traffic performance.
    static func styleScore(for title: String) -> Double {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }

        var score = 0.0

        // 6 points: concrete number / time / range.
        let hasDigit = trimmed.range(of: "[0-9０-９]", options: .regularExpression) != nil
        let hasTimeWord = ["分钟", "小时", "周", "个月", "步", "招", "件", "种", "年"].contains {
            trimmed.contains($0)
        }
        if hasDigit || hasTimeWord { score += 6 }

        // 5 points: has at least two content tokens (concrete enough to parse).
        if tokens(in: trimmed).count >= 2 { score += 5 }

        // 5 points: action / benefit signal.
        if benefitWords.contains(where: { trimmed.localizedCaseInsensitiveContains($0) }) {
            score += 5
        }

        // 4 points: readable length and not overloaded punctuation / emoji.
        let emojiLike = trimmed.unicodeScalars.filter {
            $0.properties.isEmojiPresentation || $0.properties.isEmoji
        }.count
        let punctuation = trimmed.unicodeScalars.filter {
            CharacterSet.punctuationCharacters.contains($0)
        }.count
        let lengthOK = (10...30).contains(trimmed.count)
        if lengthOK, punctuation <= 6, emojiLike <= 3 { score += 4 }

        return score
    }

    /// Title-tag overlap score (0...100), with a token-coverage fallback.
    static func match(title: String, tags: [String]) -> (score: Double?, matched: [String]) {
        let cleanTags = TagNormalizer.deduplicated(tags)
        guard !cleanTags.isEmpty else { return (nil, []) }

        let normalizedTitle = TagNormalizer.canonicalKey(title)
        let titleTokens = Set(tokens(in: title).map(normalizedToken))

        var values: [Double] = []
        var matched: [String] = []

        for tag in cleanTags {
            let key = TagNormalizer.canonicalKey(tag)
            guard !key.isEmpty else { continue }
            if normalizedTitle.contains(key) {
                values.append(100)
                matched.append(tag)
                continue
            }

            let tagTokens = Set(tokens(in: tag).map(normalizedToken))
            guard !tagTokens.isEmpty else {
                values.append(0)
                continue
            }
            let overlap = tagTokens.intersection(titleTokens)
            let score = Double(overlap.count) / Double(tagTokens.count) * 100
            values.append(score)
            if score > 0 { matched.append(tag) }
        }

        guard !values.isEmpty else { return (nil, []) }
        return (values.reduce(0, +) / Double(values.count), matched)
    }

    /// Simple TF-IDF over the titles in a snapshot.
    static func keywords(for title: String, corpusTitles: [String], limit: Int = 6) -> [KeywordScore] {
        let titleTokens = tokens(in: title)
        guard !titleTokens.isEmpty, !corpusTitles.isEmpty else { return [] }

        var tf: [String: Int] = [:]
        for token in titleTokens { tf[token, default: 0] += 1 }

        var df: [String: Int] = [:]
        for doc in corpusTitles {
            for token in Set(tokens(in: doc)) { df[token, default: 0] += 1 }
        }

        let n = Double(corpusTitles.count)
        let scored = tf.map { token, count -> KeywordScore in
            let frequency = Double(df[token, default: 0])
            let idf = log((n + 1) / (frequency + 1)) + 1
            let value = (1 + log(Double(count))) * idf
            return KeywordScore(token: token, score: value, occurrences: count, documentFrequency: df[token, default: 0])
        }
        return Array(scored.sorted { $0.score > $1.score }.prefix(limit))
    }

    private static func normalizedToken(_ token: String) -> String {
        token.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "zh_CN")).lowercased()
    }
}
