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
    @State private var showBackToTop = false

    private var analysis: AnalysisData? { model.analysis }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ZStack(alignment: .bottomTrailing) {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            header
                            if let warning = model.dataWarning {
                                DataSourceWarningBanner(
                                    title: model.isRemote ? "刷新失败" : "当前使用本地种子",
                                    message: warning,
                                    isRetrying: model.isRefreshing
                                ) {
                                    Task { await model.refresh() }
                                }
                            }
                            RadarSearchField(placeholder: "搜标签，如 AI、学习、游戏", text: $searchText)
                            sortAndFilter
                            resultSummary

                            if analysis != nil {
                                if displayedTags.isEmpty {
                                    EmptyRadarView(
                                        title: "没有找到这个标签",
                                        message: "换个写法，或关闭「有分数」。"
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
                                EmptyRadarView(title: "暂无统计", message: "稍后再试。")
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 10)
                        .padding(.bottom, 28)
                        .id("statsTop")
                    }
                    .scrollIndicators(.hidden)
                    .refreshable {
                        await model.refresh()
                    }
                    .onScrollGeometryChange(for: Bool.self) { geometry in
                        geometry.contentOffset.y + geometry.contentInsets.top > 260
                    } action: { _, isScrolled in
                        showBackToTop = isScrolled
                    }

                    if showBackToTop {
                        RadarBackToTopButton {
                            withAnimation(.snappy(duration: 0.3)) {
                                proxy.scrollTo("statsTop", anchor: .top)
                            }
                        }
                        .padding(.trailing, 18)
                        .padding(.bottom, 16)
                        .transition(.scale(scale: 0.86).combined(with: .opacity))
                    }
                }
                .animation(.snappy(duration: 0.2), value: showBackToTop)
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
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("TOPICRADAR")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.8)
                    .foregroundStyle(RadarTheme.brandGradient)
                Spacer()
                RadarInfoButton { showingInfo = true }
            }
            Text("标签趋势")
                .font(.system(size: 33, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .tracking(-0.6)
            if let analysis {
                Text("来自 \(analysis.latest.items.count) 条热门")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(RadarTheme.secondary)
            }
        }
    }

    private var sortAndFilter: some View {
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

                Button {
                    withAnimation(.snappy(duration: 0.2)) { onlyScored.toggle() }
                } label: {
                    Text("有分数")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(onlyScored ? RadarTheme.accentInk : RadarTheme.secondary)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(Capsule().fill(onlyScored ? RadarTheme.teal : Color.white.opacity(0.055)))
                    .overlay(Capsule().stroke(onlyScored ? Color.clear : RadarTheme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("只看有综合分的标签")
                .accessibilityValue(onlyScored ? "已开启" : "已关闭")
            }
        }
    }

    private var resultSummary: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("\(filteredTags.count)")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .monospacedDigit()
            Text("个标签")
                .font(.system(size: 11.5))
                .foregroundStyle(RadarTheme.secondary)
            Spacer()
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
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        sheetHeader
                        scoreHero
                        if !topVideos.isEmpty {
                            representativeVideos
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 30)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { bvid in
                VideoDetailView(videoID: bvid)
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
        return (currentTag ?? tag).topIDs.prefix(3).compactMap { analysis.videoByID[$0] }
    }

    private var representativeVideos: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeading(title: "代表视频")
                Spacer()
                Text("点击查看详情")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
            }

            ForEach(Array(topVideos.enumerated()), id: \.element.id) { index, video in
                NavigationLink(value: video.id) {
                    HStack(alignment: .center, spacing: 10) {
                        Text(String(format: "%02d", index + 1))
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(RadarTheme.accent)
                            .frame(width: 20, alignment: .leading)

                        CoverThumb(urlString: video.item.coverURL, width: 76, height: 52, radius: 10)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(video.item.title)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(RadarTheme.text)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            HStack(spacing: 9) {
                                Text("#\(video.item.rank)")
                                Text(video.score.total?.radarScoreText ?? "—")
                                Text("播放 \(video.item.stats.views.radarCompact)")
                            }
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(RadarTheme.muted)
                        }

                        Spacer(minLength: 0)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(RadarTheme.muted)
                    }
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tagVideo-\(video.id)")
            }
        }
        .radarCard(padding: 16)
    }

}
