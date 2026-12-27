import SwiftUI

struct VideoDetailView: View {
    @Environment(AppModel.self) private var model
    let videoID: String

    @State private var intent: TitleIntentResult?
    @State private var intentFailure: String?
    @State private var keywords: [KeywordScore] = []
    @State private var showAllTags = false
    @State private var composerContext: DraftEditorContext?
    @State private var showingInfo = false

    private var video: VideoInsight? { model.analysis?.allVideoByID[videoID] }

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
                        actionButtons(video: video)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 34)
                }
                .scrollIndicators(.hidden)
            } else {
                EmptyRadarView(title: "没有找到这条视频", message: "它不在已加载的任何快照记录里。")
                    .padding(.horizontal, 24)
            }
        }
        .navigationTitle("热点拆解")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(RadarTheme.backgroundDeep.opacity(0.96), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                RadarInfoButton { showingInfo = true }
            }
        }
        .task(id: "\(model.analysis?.latest.snapshotID ?? "")-\(videoID)") {
            loadDerived()
        }
        .sheet(item: $composerContext) { context in
            DraftEditorView(context: context)
        }
        .sheet(isPresented: $showingInfo) {
            DataInfoView()
        }
    }

    private func loadDerived() {
        guard let video = model.analysis?.allVideoByID[videoID] else { return }
        if let result = TitleIntentClassifier.shared.predict(title: video.item.title) {
            intent = result
            intentFailure = nil
        } else {
            intent = nil
            intentFailure = "模型不可用"
        }
        keywords = model.analysis?.topKeywords(for: video, limit: 6) ?? []
    }

    private func lastObservedDate(for video: VideoInsight) -> Date? {
        video.history.last(where: { $0.rank != nil })?.date
    }

    private func isOnLatestSnapshot(_ video: VideoInsight) -> Bool {
        video.history.last?.rank != nil
    }

    // MARK: - Hero

    private func hero(video: VideoInsight, analysis: AnalysisData) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            ZStack(alignment: .topLeading) {
                AsyncImage(url: RadarURLPolicy.coverURL(video.item.coverURL)) { phase in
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
                            RadarMark(size: 160, lineWidth: 1.2, usesBrandGradient: true, brandOpacity: 0.48)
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
                    Text(isOnLatestSnapshot(video) ? "B站热门" : "最后在榜")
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

            if let lastObserved = lastObservedDate(for: video) {
                Text("最近在榜 \(lastObserved.radarDateText) · 共 \(analysis.snapshotCount) 份快照")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
            }
        }
    }

    // MARK: - Standing

    private func currentStanding(video: VideoInsight, analysis: AnalysisData) -> some View {
        let isCurrent = isOnLatestSnapshot(video)
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: isCurrent ? "当前表现" : "最后在榜表现")

            HStack(spacing: 0) {
                RadarKeyValue(
                    label: isCurrent ? "当前名次" : "最后名次",
                    value: "#\(video.item.rank)",
                    tint: RadarTheme.accent
                )
                RadarKeyValue(label: "在榜", value: "\(video.onListCount)/\(analysis.snapshotCount) 份")
                RadarKeyValue(label: "最高名次", value: "#\(video.peakRank)")
                RadarKeyValue(label: "较上份", value: deltaText(video), tint: deltaColor(video))
            }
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

    // MARK: - Timeline

    private func timelineCard(video: VideoInsight, analysis: AnalysisData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(
                title: "排名轨迹",
                subtitle: "完整展示全部 \(analysis.snapshotCount) 份快照；未上榜日期保留为空点。"
            )
            RankTimelineChart(history: video.history)
                .frame(height: 166)
                .padding(.top, 4)

            HStack(spacing: 12) {
                StatValue(icon: "calendar", text: "在榜 \(video.history.compactMap(\.rank).count)/\(video.history.count) 份")
                if let lastObserved = lastObservedDate(for: video) {
                    StatValue(
                        icon: "clock",
                        text: isOnLatestSnapshot(video)
                            ? "截至 \(analysis.latest.capturedAt.radarDateText)"
                            : "最近在榜 \(lastObserved.radarDateText)"
                    )
                }
                Spacer(minLength: 0)
            }

            RadarDivider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("全部 \(video.history.count) 期记录")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(RadarTheme.secondary)
                    Spacer()
                    Text("按快照时间排序")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(RadarTheme.muted)
                }

                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 2),
                    spacing: 7
                ) {
                    ForEach(video.history) { point in
                        HStack(spacing: 4) {
                            Text(point.date.radarShortDate)
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(RadarTheme.muted)
                                .accessibilityIdentifier("historyDate-\(point.id)")
                            Spacer(minLength: 0)
                            Text(point.rank.map { "#\($0)" } ?? "未上榜")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(point.rank == nil ? RadarTheme.muted.opacity(0.7) : RadarTheme.teal)
                                .lineLimit(1)
                                .accessibilityIdentifier("historyRank-\(point.id)")
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 27)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.white.opacity(point.rank == nil ? 0.025 : 0.045))
                        )
                    }
                }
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
                SectionHeading(title: "标签")
                Spacer()
                Text("\(tags.count) 个")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
            }

            if visibleTags.isEmpty {
                Text("暂无标签")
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
            SectionHeading(title: "标题写法")
            if signals.isEmpty {
                Text("暂未识别到明显写法。")
                    .font(.system(size: 12))
                    .foregroundStyle(RadarTheme.secondary)
            } else {
                FlowLayout(spacing: 7) {
                    ForEach(Array(signals.enumerated()), id: \.offset) { _, signal in
                        RadarTagChip(text: signal, tint: RadarTheme.accent, showHash: false)
                    }
                }
            }
        }
        .radarCard(padding: 16)
    }

    private func intentCard(video: VideoInsight) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeading(title: "AI 标题意图")
                Spacer()
                Text("CoreML")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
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
                    Text(intentFailure ?? "模型不可用")
                        .font(.system(size: 12))
                        .foregroundStyle(RadarTheme.secondary)
                }
            }
        }
        .radarCard(padding: 16)
    }

    private func keywordsCard(video: VideoInsight) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "标题关键词")
            if keywords.isEmpty {
                Text("暂无关键词")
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
        }
        .radarCard(padding: 16)
    }

    // MARK: - Provenance / actions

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

            if let url = RadarURLPolicy.videoURL(video.item.url) {
                Link(destination: url) {
                    Label("在 B 站打开原视频", systemImage: "arrow.up.right.square")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(RadarSecondaryButtonStyle())
            }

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
