import SwiftUI

struct VideoDetailView: View {
    @Environment(AppModel.self) private var model
    let videoID: String

    @State private var intent: TitleIntentResult?
    @State private var intentFailure: String?
    @State private var keywords: [KeywordScore] = []
    @State private var showAllTags = false
    @State private var composerContext: DraftEditorContext?

    private var video: VideoInsight? { model.analysis?.videoByID[videoID] }

    var body: some View {
        ZStack {
            AppBackground()

            if let video, let analysis = model.analysis {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        hero(video: video, analysis: analysis)
                        currentStanding(video: video, analysis: analysis)
                        timelineCard(video: video, analysis: analysis)
                        tagsCard(video: video)
                        titleAnalysisCard(video: video)
                        intentCard(video: video)
                        keywordsCard(video: video)
                        provenanceCard(video: video, analysis: analysis)
                        actionButtons(video: video)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 34)
                }
                .scrollIndicators(.hidden)
            } else {
                EmptyRadarView(title: "这条热点已经不在当前样本里", message: "回到榜单，看看现在正在发生什么。")
                    .padding(.horizontal, 24)
            }
        }
        .navigationTitle("热点拆解")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(RadarTheme.backgroundDeep.opacity(0.96), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .task(id: "\(model.analysis?.latest.snapshotID ?? "")-\(videoID)") {
            loadDerived()
        }
        .sheet(item: $composerContext) { context in
            DraftEditorView(context: context)
        }
    }

    private func loadDerived() {
        guard let video = model.analysis?.videoByID[videoID] else { return }
        if let result = TitleIntentClassifier.shared.predict(title: video.item.title) {
            intent = result
            intentFailure = nil
        } else {
            intent = nil
            intentFailure = TitleIntentClassifier.shared.failureMessage ?? "模型没有返回结果"
        }
        keywords = model.analysis?.topKeywords(for: video, limit: 6) ?? []
    }

    // MARK: - Hero

    private func hero(video: VideoInsight, analysis: AnalysisData) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            ZStack(alignment: .topLeading) {
                AsyncImage(url: URL(string: video.item.coverURL)) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        ZStack {
                            LinearGradient(
                                colors: [RadarTheme.surfaceHigh, RadarTheme.teal.opacity(0.14), RadarTheme.surface],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            RadarMark(size: 160, tint: RadarTheme.accent.opacity(0.48), lineWidth: 1.2)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 208)
                .clipped()
                .overlay(
                    LinearGradient(
                        colors: [.black.opacity(0.04), .black.opacity(0.20), RadarTheme.background.opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                HStack(spacing: 6) {
                    Text("B站热门")
                    Text("·")
                    Text("#\(video.item.rank)")
                }
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(RadarTheme.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.black.opacity(0.34)))
                .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                .padding(12)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(RadarTheme.line, lineWidth: 1))

            VideoTrendBadge(video: video)

            Text(video.item.title)
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Image(systemName: "person.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(RadarTheme.teal)
                Text(video.item.author)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(RadarTheme.secondary)
                    .lineLimit(1)
                Spacer(minLength: 6)
                if !video.item.category.isEmpty {
                    Text(video.item.category)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(RadarTheme.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.05)))
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                DetailMetric(label: "播放", value: video.item.stats.views.radarCompact, icon: "play.fill")
                DetailMetric(label: "点赞", value: video.item.stats.likes.radarCompact, icon: "hand.thumbsup.fill")
                DetailMetric(label: "收藏", value: video.item.stats.favorites.radarCompact, icon: "star.fill")
                DetailMetric(label: "投币", value: video.item.stats.coins.radarCompact, icon: "bitcoinsign.circle.fill")
            }

            Text("快照 \(analysis.latest.capturedAt.radarDateText) · 样本 \(analysis.latest.items.count) 条")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
        }
    }

    // MARK: - Standing

    private func currentStanding(video: VideoInsight, analysis: AnalysisData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeading(title: "它现在在什么位置")
                Spacer()
                Text("B站热门流")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
            }

            HStack(spacing: 0) {
                RadarKeyValue(label: "当前名次", value: "#\(video.item.rank)", tint: RadarTheme.accent)
                RadarKeyValue(label: "在榜", value: "\(video.onListCount)/\(analysis.snapshotCount) 份")
                RadarKeyValue(label: "最高名次", value: "#\(video.peakRank)")
                RadarKeyValue(label: "较上份", value: deltaText(video), tint: deltaColor(video))
            }

            RadarDivider()

            Text(standingNote(video: video, analysis: analysis))
                .font(.system(size: 11.5))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(2)
        }
        .radarCard(padding: 16)
    }

    private func deltaText(_ video: VideoInsight) -> String {
        if video.isNew { return "新上榜" }
        guard let delta = video.rankDelta else { return "—" }
        if delta > 0 { return "↑ \(delta)" }
        if delta < 0 { return "↓ \(-delta)" }
        return "持平"
    }

    private func deltaColor(_ video: VideoInsight) -> Color {
        if video.isNew { return RadarTheme.accent }
        guard let delta = video.rankDelta else { return RadarTheme.secondary }
        if delta > 0 { return RadarTheme.green }
        if delta < 0 { return RadarTheme.red }
        return RadarTheme.secondary
    }

    private func standingNote(video: VideoInsight, analysis: AnalysisData) -> String {
        if video.isNew {
            return "上一份快照里没有这条，本份快照新上榜。首次采样不计入「新上榜」。"
        }
        if let delta = video.rankDelta, delta > 0 {
            return "相对上一份快照上升 \(delta) 位。名次是热门流返回顺序，不是全站排行榜。"
        }
        if let delta = video.rankDelta, delta < 0 {
            return "相对上一份快照下降 \(-delta) 位。名次是热门流返回顺序，不是全站排行榜。"
        }
        if !analysis.trendComparable {
            return "相邻快照间隔过长，缺少可比的上一份快照，本次不计算名次变化。"
        }
        return "在已采集的 \(analysis.snapshotCount) 份快照中，有 \(video.onListCount) 份能看到它。"
    }

    // MARK: - Timeline

    private func timelineCard(video: VideoInsight, analysis: AnalysisData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "排名轨迹", subtitle: "每个点来自一份真实快照；缺测就断开，不补零。")
            RankTimelineChart(history: video.history)
                .frame(height: 166)
                .padding(.top, 4)

            if video.history.compactMap(\.rank).count < 2 {
                Text("当前只有 \(video.history.compactMap(\.rank).count) 个在榜点，样本还不足以画出变化轨迹。")
                    .font(.system(size: 11))
                    .foregroundStyle(RadarTheme.secondary)
            }

            HStack(spacing: 12) {
                StatValue(icon: "calendar", text: "在榜 \(video.history.compactMap(\.rank).count)/\(video.history.count) 份")
                StatValue(icon: "clock", text: (analysis.previous?.capturedAt.radarDateText ?? "暂无上一份"))
                Spacer(minLength: 0)
            }
        }
        .radarCard(padding: 16)
    }

    // MARK: - Tags

    private func tagsCard(video: VideoInsight) -> some View {
        let tags = video.item.tags
        let visibleTags = showAllTags ? tags : Array(tags.prefix(14))
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeading(title: "标签", subtitle: "来自这条视频的公开 tags")
                Spacer()
                Text("\(tags.count) 个")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
            }

            if visibleTags.isEmpty {
                Text("这条视频没有返回标签。")
                    .font(.system(size: 12))
                    .foregroundStyle(RadarTheme.secondary)
            } else {
                FlowLayout(spacing: 7) {
                    ForEach(Array(visibleTags.enumerated()), id: \.offset) { _, tag in
                        RadarTagChip(text: tag, tint: RadarTheme.teal)
                    }
                }
                if tags.count > 14 {
                    Button(showAllTags ? "收起标签" : "查看全部 \(tags.count) 个标签") {
                        withAnimation(.snappy(duration: 0.2)) { showAllTags.toggle() }
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(RadarTheme.accent)
                    .buttonStyle(.plain)
                }
            }
        }
        .radarCard(padding: 16)
    }

    // MARK: - Title analysis

    private func titleAnalysisCard(video: VideoInsight) -> some View {
        let signals = TitleAnalyzer.signals(for: video.item.title)
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "标题写法", subtitle: "规则识别，不是「必火公式」")
            if signals.isEmpty {
                Text("没有识别到明显的标题套路。")
                    .font(.system(size: 12))
                    .foregroundStyle(RadarTheme.secondary)
            } else {
                FlowLayout(spacing: 7) {
                    ForEach(Array(signals.enumerated()), id: \.offset) { _, signal in
                        RadarTagChip(text: signal, tint: RadarTheme.accent, showHash: false)
                    }
                }
            }
            Text("信号只描述这条标题的表面结构；同时出现的写法不等于因果，更不是流量承诺。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
                .lineSpacing(2)
        }
        .radarCard(padding: 16)
    }

    private func intentCard(video: VideoInsight) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    SectionHeading(title: "AI 标题意图")
                    Text("CoreML 六类模型 · 随 App 打包")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(RadarTheme.muted)
                }
                Spacer()
                Label("BETA", systemImage: "sparkles")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(RadarTheme.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(RadarTheme.accent.opacity(0.1)))
            }

            if let intent {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(intent.label)
                        .font(.system(size: 23, weight: .heavy, design: .rounded))
                        .foregroundStyle(RadarTheme.text)
                    Text("\(intent.confidence * 100, specifier: "%.0f")% 置信")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(RadarTheme.accent)
                    Spacer()
                }
                VStack(spacing: 7) {
                    ForEach(Array(intent.probabilities.prefix(4))) { item in
                        IntentProbabilityRow(item: item)
                    }
                }
                .padding(.top, 2)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(RadarTheme.orange)
                    Text(intentFailure ?? "模型不可用，仍可查看规则分析。")
                        .font(.system(size: 12))
                        .foregroundStyle(RadarTheme.secondary)
                }
            }

            Text("MVP 不更新模型，也不把分类置信度当作标题质量分。它只是一个辅助标签；评分请看草稿页。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
                .lineSpacing(2)
        }
        .radarCard(padding: 16)
    }

    private func keywordsCard(video: VideoInsight) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "标题关键词", subtitle: "NLTokenizer · TF-IDF / 当前快照")
            if keywords.isEmpty {
                Text("没有可用的分词结果。")
                    .font(.system(size: 12))
                    .foregroundStyle(RadarTheme.secondary)
            } else {
                FlowLayout(spacing: 7) {
                    ForEach(keywords) { keyword in
                        HStack(spacing: 4) {
                            Text(keyword.token)
                            Text("×\(keyword.occurrences)")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(RadarTheme.muted)
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(RadarTheme.text)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(RadarTheme.line, lineWidth: 1))
                    }
                }
            }
            Text("TF-IDF = 词在本标题中的频次 × 该词在 \(model.analysis?.latest.items.count ?? 0) 条标题中的稀有度。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
        }
        .radarCard(padding: 16)
    }

    // MARK: - Provenance / actions

    private func provenanceCard(video: VideoInsight, analysis: AnalysisData) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "SOURCE")
            Text("BiliBili-Analyzer · result 分支")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(RadarTheme.text)
            Text("GitHub 归档的 B 站热门快照；非 B 站官方接口或官方榜单。我们只做公开数据展示与统计，不承诺其完整性。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
                .lineSpacing(2)
            Text("\(analysis.sourceName) · \(analysis.snapshotCount) 份快照")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
        }
        .radarCard(padding: 15, radius: 18, fill: RadarTheme.surface.opacity(0.65))
    }

    private func actionButtons(video: VideoInsight) -> some View {
        VStack(spacing: 10) {
            Button {
                composerContext = DraftEditorContext(
                    draftID: nil,
                    initialTitle: "",
                    initialTags: Array(video.item.tags.prefix(4)),
                    inspirationBVID: video.item.bvid
                )
            } label: {
                Label("用这个热点写草稿", systemImage: "square.and.pencil")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(RadarPrimaryButtonStyle())

            if let url = URL(string: video.item.url) {
                Link(destination: url) {
                    Label("在 B 站打开原视频", systemImage: "arrow.up.right.square")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(RadarSecondaryButtonStyle())
            }

            Text("写草稿时标题由你决定；这里只把相关标签带过去，不替你「生成爆款标题」。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
        .padding(.top, 2)
    }
}

struct DetailMetric: View {
    let label: String
    let value: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(RadarTheme.teal)
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundStyle(RadarTheme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 9.5))
                .foregroundStyle(RadarTheme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.black.opacity(0.16)))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(RadarTheme.line, lineWidth: 1))
    }
}

struct IntentProbabilityRow: View {
    let item: IntentProbability

    var body: some View {
        HStack(spacing: 8) {
            Text(item.label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(RadarTheme.secondary)
                .frame(width: 66, alignment: .leading)
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.06))
                    Capsule()
                        .fill(RadarTheme.accent.opacity(0.8))
                        .frame(width: max(3, geometry.size.width * CGFloat(item.probability)))
                }
            }
            .frame(height: 5)
            Text("\(item.probability * 100, specifier: "%.0f")%")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
                .frame(width: 34, alignment: .trailing)
        }
    }
}

struct RankTimelineChart: View {
    let history: [RankPoint]

    var body: some View {
        let ranks = history.compactMap(\.rank)
        let maxRank = max(ranks.max() ?? 2, 2)

        Canvas { context, size in
            let topInset: CGFloat = 14
            let bottomInset: CGFloat = 24
            let plotHeight = size.height - topInset - bottomInset
            let plotBottom = size.height - bottomInset

            var baseline = Path()
            baseline.move(to: CGPoint(x: 0, y: plotBottom))
            baseline.addLine(to: CGPoint(x: size.width, y: plotBottom))
            context.stroke(baseline, with: .color(RadarTheme.line), lineWidth: 1)

            var line = Path()
            var previousPoint: CGPoint?
            var points: [(CGPoint, Bool)] = []

            let horizontalInset: CGFloat = 6
            let plotWidth = max(1, size.width - horizontalInset * 2)

            for (index, point) in history.enumerated() {
                let x = history.count > 1
                    ? horizontalInset + plotWidth * CGFloat(index) / CGFloat(history.count - 1)
                    : size.width / 2
                guard let rank = point.rank else {
                    previousPoint = nil
                    continue
                }
                let y = topInset + plotHeight * CGFloat(rank - 1) / CGFloat(maxRank - 1)
                let location = CGPoint(x: x, y: y)
                if let previousPoint {
                    line.move(to: previousPoint)
                    line.addLine(to: location)
                }
                previousPoint = location
                points.append((location, index == history.count - 1))
            }

            context.stroke(
                line,
                with: .color(RadarTheme.accent.opacity(0.9)),
                style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
            )

            for (point, isLatest) in points {
                let radius: CGFloat = isLatest ? 4.5 : 3
                let dot = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: dot), with: .color(isLatest ? RadarTheme.accent : RadarTheme.surfaceHigh))
                context.stroke(Path(ellipseIn: dot), with: .color(isLatest ? RadarTheme.accent : RadarTheme.teal.opacity(0.8)), lineWidth: 1.5)
            }

            if let first = history.first {
                context.draw(
                    Text(first.date.radarShortDate)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(RadarTheme.muted),
                    at: CGPoint(x: 0, y: size.height - 2),
                    anchor: .bottomLeading
                )
            }
            if let last = history.last, history.count > 1 {
                context.draw(
                    Text(last.date.radarShortDate)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(RadarTheme.muted),
                    at: CGPoint(x: size.width, y: size.height - 2),
                    anchor: .bottomTrailing
                )
            }
            context.draw(
                Text("#1")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(RadarTheme.muted),
                at: CGPoint(x: 0, y: 0),
                anchor: .topLeading
            )
        }
        .accessibilityLabel("排名轨迹：共 \(history.count) 个观察点，最高第 \(ranks.min() ?? 0) 名")
    }
}
