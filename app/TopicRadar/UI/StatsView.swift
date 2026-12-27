import SwiftUI

enum TagSort: String, CaseIterable, Identifiable {
    case score = "综合分"
    case rise = "上升"
    case heat = "热度"
    case count = "关联数"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .score: return "dial.high.fill"
        case .rise: return "chart.line.uptrend.xyaxis"
        case .heat: return "flame.fill"
        case .count: return "square.stack.3d.up.fill"
        }
    }
}

struct StatsView: View {
    @Environment(AppModel.self) private var model
    @State private var searchText = ""
    @State private var sort: TagSort = .score
    @State private var onlyScored = false
    @State private var selectedTag: TagStat?
    @State private var showingInfo = false

    private var analysis: AnalysisData? { model.analysis }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        header
                        explanationCard
                        RadarSearchField(placeholder: "搜标签，如 AI、学习、游戏", text: $searchText)
                        sortAndFilter
                        resultSummary

                        if analysis != nil {
                            if displayedTags.isEmpty {
                                EmptyRadarView(
                                    title: "没有找到这个标签",
                                    message: "换个写法，或关掉「只看可评分」；标签不做自动语义合并。"
                                )
                            } else {
                                ForEach(displayedTags) { tag in
                                    Button {
                                        selectedTag = tag
                                    } label: {
                                        TagCard(tag: tag)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("tagCard-\(tag.key)")
                                }
                            }
                        } else {
                            EmptyRadarView(title: "暂无统计", message: "数据加载后，标签会在这里聚起来。")
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
                .refreshable { await model.refresh() }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $selectedTag) { tag in
                TagDetailView(tag: tag)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showingInfo) {
                DataInfoView()
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    SignalDot(color: RadarTheme.teal)
                    Text("TOPICRADAR")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.8)
                        .foregroundStyle(RadarTheme.accent)
                    Text("· 统计")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(RadarTheme.muted)
                }
                Text("标签在往哪儿走？")
                    .font(.system(size: 31, weight: .heavy, design: .rounded))
                    .foregroundStyle(RadarTheme.text)
                    .tracking(-0.4)
                    .minimumScaleFactor(0.85)
                Text("把一条条热门，收成一个个能搜的标签。")
                    .font(.system(size: 13))
                    .foregroundStyle(RadarTheme.secondary)
            }
            Spacer(minLength: 0)
            Button {
                showingInfo = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(RadarTheme.secondary)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.04)))
                    .overlay(Circle().stroke(RadarTheme.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("数据说明")
        }
    }

    private var explanationCard: some View {
        HStack(alignment: .top, spacing: 11) {
            RadarMark(size: 44, tint: RadarTheme.teal, lineWidth: 1)
            VStack(alignment: .leading, spacing: 4) {
                Text("不是「谁刷得多」的排行榜")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(RadarTheme.text)
                Text("综合分把名次、观看、互动率与相对上一份快照的趋势放在同一把尺子上；小样本单独标注，不补假数据。")
                    .font(.system(size: 11))
                    .foregroundStyle(RadarTheme.secondary)
                    .lineSpacing(2)
            }
        }
        .radarCard(padding: 14, radius: 18, fill: RadarTheme.surface.opacity(0.88))
    }

    private var sortAndFilter: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(TagSort.allCases) { option in
                        Button {
                            withAnimation(.snappy(duration: 0.2)) { sort = option }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: option.icon)
                                    .font(.system(size: 10, weight: .semibold))
                                Text(option.rawValue)
                            }
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(sort == option ? RadarTheme.accentInk : RadarTheme.secondary)
                            .padding(.horizontal, 11)
                            .frame(height: 32)
                            .background(Capsule().fill(sort == option ? RadarTheme.accent : Color.white.opacity(0.055)))
                            .overlay(Capsule().stroke(sort == option ? Color.clear : RadarTheme.line, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                withAnimation(.snappy(duration: 0.2)) { onlyScored.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: onlyScored ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(onlyScored ? RadarTheme.accent : RadarTheme.muted)
                    Text("只看能算出完整综合分的标签")
                        .font(.system(size: 11.5))
                        .foregroundStyle(RadarTheme.secondary)
                    Spacer()
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var resultSummary: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("\(filteredTags.count)")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .monospacedDigit()
            Text("个标签 · 至少出现 2 条关联视频")
                .font(.system(size: 11.5))
                .foregroundStyle(RadarTheme.secondary)
            Spacer()
            Text("Top 200")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
        }
        .padding(.top, 2)
    }

    // MARK: - Data

    private var filteredTags: [TagStat] {
        guard let analysis else { return [] }
        var items = analysis.tagStats.filter { $0.count >= 2 }
        if onlyScored { items = items.filter { $0.total != nil } }

        let query = TagNormalizer.canonicalKey(searchText)
        if !query.isEmpty {
            items = items.filter { TagNormalizer.canonicalKey($0.displayName).contains(query) }
        }

        items.sort { lhs, rhs in
            switch sort {
            case .score:
                let l = lhs.total ?? -1
                let r = rhs.total ?? -1
                if l != r { return l > r }
                let lh = lhs.heat ?? -1
                let rh = rhs.heat ?? -1
                if lh != rh { return lh > rh }
                return lhs.count > rhs.count
            case .rise:
                let l = lhs.rise ?? -1
                let r = rhs.rise ?? -1
                if l != r { return l > r }
                return lhs.count > rhs.count
            case .heat:
                let l = lhs.heat ?? -1
                let r = rhs.heat ?? -1
                if l != r { return l > r }
                return lhs.count > rhs.count
            case .count:
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return (lhs.total ?? -1) > (rhs.total ?? -1)
            }
        }
        return items
    }

    private var displayedTags: [TagStat] {
        Array(filteredTags.prefix(200))
    }
}

struct TagCard: View {
    let tag: TagStat

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    Text("#\(tag.displayName)")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(RadarTheme.text)
                        .lineLimit(1)
                    Text("\(tag.count) 条")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(RadarTheme.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.white.opacity(0.06)))
                }
                HStack(spacing: 12) {
                    if let heat = tag.heat {
                        Text("热度 \(heat.radarScoreText)")
                    } else {
                        Text("热度 —")
                    }
                    if let rise = tag.rise {
                        Text("上升 \(rise.radarScoreText)")
                    } else {
                        Text("上升 —")
                    }
                    Text("最佳 #\(tag.bestRank)")
                }
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
                .lineLimit(1)
            }
            Spacer(minLength: 0)
            ScoreRing(score: tag.total, size: 53, lineWidth: 4, showDenominator: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .radarCard(padding: 14, radius: 20)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct TagDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let tag: TagStat

    private var currentTag: TagStat? {
        model.analysis?.tagByKey[tag.key] ?? tag
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    sheetHeader
                    scoreHero
                    if !topVideos.isEmpty {
                        representativeVideos
                    }
                    explanation
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(RadarTheme.text)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .padding(.trailing, 16)
            .padding(.top, 14)
            .accessibilityLabel("关闭")
        }
    }

    private var sheetHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: "TAG REPORT")
            Text("#\(tag.displayName)")
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .padding(.trailing, 42)
            Text("\(tag.count) 条关联视频 · 最佳 #\(tag.bestRank) · 可评分关联 \(tag.eligibleCount) 条")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(RadarTheme.secondary)
        }
    }

    private var scoreHero: some View {
        HStack(alignment: .center, spacing: 18) {
            ScoreRing(score: tag.total, size: 112, lineWidth: 9)
            VStack(alignment: .leading, spacing: 11) {
                RadarKeyValue(label: "当前热度指数", value: tag.heat?.radarScoreText ?? "—", tint: RadarTheme.accent)
                RadarKeyValue(label: "上升指数", value: tag.rise?.radarScoreText ?? "—", tint: RadarTheme.teal)
                RadarKeyValue(label: "加权覆盖", value: tag.coverage.radarPercentText, tint: RadarTheme.secondary)
            }
        }
        .radarCard(padding: 16)
    }

    private var topVideos: [VideoInsight] {
        guard let analysis = model.analysis else { return [] }
        return tag.topIDs.prefix(3).compactMap { analysis.videoByID[$0] }
    }

    private var representativeVideos: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "代表视频", subtitle: "综合分取可评分关联视频 Top 3 的平均；当前展示 \(topVideos.count) 条")
            ForEach(Array(topVideos.enumerated()), id: \.element.id) { index, video in
                HStack(alignment: .top, spacing: 10) {
                    Text("0\(index + 1)")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(RadarTheme.accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(video.item.title)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(RadarTheme.text)
                            .lineLimit(2)
                        HStack(spacing: 9) {
                            Text("#\(video.item.rank)")
                            Text(video.score.total?.radarScoreText ?? "—")
                            Text("播放 \(video.item.stats.views.radarCompact)")
                        }
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(RadarTheme.muted)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 3)
            }
        }
        .radarCard(padding: 16)
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionHeading(title: "这把尺子怎么算")
            Text("• 综合分：取标签下可评分视频的 VideoScore Top 3 平均。\n• 单条视频分：当前名次 25、观看 15、点赞 10、收藏 10、投币 10、升降趋势 30；缺失分项不按 0 分计算。\n• 当前热度指数只使用前五个当前分项，重新归一化到 100。\n• 上升指数：当前热度 Top 3 视频的趋势分均值。\n• 少于 80% 权重的证据时，不出该视频的总分。")
                .font(.system(size: 11.5))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(4)

            Text("标签合并只做 NFKC、大小写 / 空格规范化；不把 AI 和 AI 绘画自动合并。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
                .lineSpacing(2)
        }
        .radarCard(padding: 16, fill: RadarTheme.surface.opacity(0.72))
    }
}
