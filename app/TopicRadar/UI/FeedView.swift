import SwiftUI

enum FeedFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case new = "新上榜"
    case rising = "正在上升"
    case related = "与我相关"

    var id: String { rawValue }
}

struct FeedView: View {
    @Environment(AppModel.self) private var model
    @State private var searchText = ""
    @State private var filter: FeedFilter = .all
    @State private var showingInfo = false
    @State private var showingDomainEditor = false
    @State private var showingHistory = false
    @State private var selectedSnapshotID: String?
    @State private var showBackToTop = false

    private var analysis: AnalysisData? { model.analysis }
    private var selectedBoard: SnapshotBoard? {
        guard let analysis else { return nil }
        return analysis.board(for: selectedSnapshotID)
    }
    private var isViewingLatest: Bool {
        guard let analysis, let selectedBoard else { return true }
        return selectedBoard.id == analysis.latestBoard.id
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ZStack(alignment: .bottomTrailing) {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            heroHeader

                            if let analysis {
                                if let warning = model.dataWarning {
                                    DataSourceWarningBanner(
                                        title: model.isRemote ? "刷新失败" : "当前使用本地种子",
                                        message: warning,
                                        isRetrying: model.isRefreshing
                                    ) {
                                        Task { await model.refresh() }
                                    }
                                }
                                historyPicker(analysis: analysis, board: selectedBoard ?? analysis.latestBoard)
                                domainSummary
                                RadarSearchField(placeholder: "搜标题、UP 或标签", text: $searchText)
                                filterStrip(board: selectedBoard ?? analysis.latestBoard)

                                if filteredVideos.isEmpty {
                                    EmptyRadarView(
                                        title: "没有匹配的雷达信号",
                                        message: "换个关键词或筛选条件。"
                                    )
                                } else {
                                    ForEach(filteredVideos) { video in
                                        NavigationLink(value: video.id) {
                                            VideoCard(video: video)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("feedCard-\(video.id)")
                                    }
                                }
                            } else {
                                EmptyRadarView(title: "暂无数据", message: "稍后再试。")
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 10)
                        .padding(.bottom, 28)
                        .id("feedTop")
                    }
                    .scrollIndicators(.hidden)
                    .refreshable {
                        await model.refresh()
                    }
                    .onScrollGeometryChange(for: Bool.self) { geometry in
                        geometry.contentOffset.y + geometry.contentInsets.top > 280
                    } action: { _, isScrolled in
                        showBackToTop = isScrolled
                    }

                    if showBackToTop {
                        RadarBackToTopButton {
                            withAnimation(.snappy(duration: 0.3)) {
                                proxy.scrollTo("feedTop", anchor: .top)
                            }
                        }
                        .padding(.trailing, 18)
                        .padding(.bottom, 16)
                        .transition(.scale(scale: 0.86).combined(with: .opacity))
                    }
                }
                .animation(.snappy(duration: 0.2), value: showBackToTop)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: String.self) { bvid in
                    VideoDetailView(videoID: bvid)
                }
                .sheet(isPresented: $showingHistory) {
                    if let analysis {
                        HistoryBoardSheet(
                            boards: analysis.boards,
                            latestID: analysis.latestBoard.id,
                            selectedID: selectedBoard?.id ?? analysis.latestBoard.id
                        ) { snapshotID in
                            withAnimation(.snappy(duration: 0.2)) {
                                selectedSnapshotID = snapshotID == analysis.latestBoard.id ? nil : snapshotID
                            }
                        }
                    }
                }
                .sheet(isPresented: $showingInfo) {
                    DataInfoView()
                }
                .sheet(isPresented: $showingDomainEditor) {
                    DomainEditorView()
                }
            }
        }
    }

    // MARK: - Header

    private var heroHeader: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("TOPICRADAR")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.8)
                    .foregroundStyle(RadarTheme.brandGradient)
                Spacer()
                RadarInfoButton { showingInfo = true }
            }
            Text(isViewingLatest ? "今天，拍什么？" : "那天，拍什么？")
                .font(.system(size: 33, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .tracking(-0.6)
            if let board = selectedBoard {
                Text("B站热门 · \(board.snapshot.capturedAt.radarDateText) · \(board.videos.count) 条")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(RadarTheme.secondary)
            }
        }
    }

    private func historyPicker(analysis: AnalysisData, board: SnapshotBoard) -> some View {
        let isLatest = board.id == analysis.latestBoard.id
        return Button {
            showingHistory = true
        } label: {
            HStack(spacing: 11) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(RadarTheme.accent)
                    .frame(width: 35, height: 35)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(RadarTheme.accent.opacity(0.11))
                    )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("历史榜单")
                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(RadarTheme.text)
                        if isLatest {
                            Text("最新")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(RadarTheme.accentInk)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(RadarTheme.accent))
                        }
                    }
                    Text("\(board.snapshot.capturedAt.radarDateText) · \(board.videos.count) 条")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(RadarTheme.secondary)
                }

                Spacer(minLength: 8)

                HStack(spacing: 5) {
                    Text("共 \(analysis.boards.count) 期")
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .radarCard(padding: 12, radius: 18, fill: RadarTheme.surface.opacity(0.72))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("historyPicker")
        .accessibilityLabel("历史榜单，当前 \(board.snapshot.capturedAt.radarDateText)，共 \(analysis.boards.count) 期")
    }

    private var domainSummary: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: "scope")
                        .font(.system(size: 11, weight: .semibold))
                    Text("我的领域")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(RadarTheme.secondary)
                .padding(.trailing, 2)

                if model.domainTerms.isEmpty {
                    Button("设置领域词") { showingDomainEditor = true }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(RadarTheme.accent)
                        .buttonStyle(.plain)
                } else {
                    ForEach(model.domainTerms, id: \.self) { term in
                        RadarTagChip(text: term, tint: RadarTheme.teal)
                    }
                    Button {
                        showingDomainEditor = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(RadarTheme.secondary)
                            .frame(width: 27, height: 27)
                            .background(Circle().fill(Color.white.opacity(0.05)))
                            .overlay(Circle().stroke(RadarTheme.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("编辑我的领域")
                }
            }
            .padding(.vertical, 1)
        }
    }

    private func filterStrip(board: SnapshotBoard) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(FeedFilter.allCases) { item in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { filter = item }
                    } label: {
                        HStack(spacing: 5) {
                            Text(item.rawValue)
                            Text("\(count(for: item, board: board))")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .opacity(0.7)
                        }
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(filter == item ? RadarTheme.accentInk : RadarTheme.secondary)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(
                            Capsule().fill(filter == item ? RadarTheme.accent : Color.white.opacity(0.055))
                        )
                        .overlay(
                            Capsule().stroke(filter == item ? Color.clear : RadarTheme.line, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Data

    private var filteredVideos: [VideoInsight] {
        guard let board = selectedBoard else { return [] }
        var items = board.videos
        switch filter {
        case .all:
            break
        case .new:
            items = items.filter(\.isNew)
        case .rising:
            items = items.filter(\.isRising)
        case .related:
            items = items.filter { model.isRelated($0) }
        }

        let query = TagNormalizer.canonicalKey(searchText)
        if !query.isEmpty {
            items = items.filter { video in
                let haystack = [
                    video.item.title,
                    video.item.author,
                    video.item.category,
                    video.item.tags.joined(separator: " "),
                ].joined(separator: " ")
                return TagNormalizer.canonicalKey(haystack).contains(query)
            }
        }
        return items
    }

    private func count(for filter: FeedFilter, board: SnapshotBoard) -> Int {
        switch filter {
        case .all:
            return board.videos.count
        case .new:
            return board.newCount
        case .rising:
            return board.risingCount
        case .related:
            return board.videos.filter { model.isRelated($0) }.count
        }
    }
}

struct HistoryBoardSheet: View {
    @Environment(\.dismiss) private var dismiss

    let boards: [SnapshotBoard]
    let latestID: String
    let selectedID: String
    let onSelect: (String) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 11) {
                        Text("选择一期快照查看当日榜单。视频详情页始终展示该视频的全部榜单记录，不受这里所选日期影响。")
                            .font(.system(size: 12))
                            .foregroundStyle(RadarTheme.secondary)
                            .lineSpacing(3)
                            .padding(.bottom, 3)

                        ForEach(Array(boards.reversed())) { board in
                            Button {
                                onSelect(board.id)
                                dismiss()
                            } label: {
                                boardRow(board)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("historyBoard-\(board.id)")
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("历史榜单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(RadarTheme.backgroundDeep.opacity(0.96), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(RadarTheme.secondary)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func boardRow(_ board: SnapshotBoard) -> some View {
        let isLatest = board.id == latestID
        let isSelected = board.id == selectedID
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(board.snapshot.capturedAt.radarDateText)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(RadarTheme.text)
                    if isLatest {
                        Text("最新")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(RadarTheme.accentInk)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(RadarTheme.accent))
                    }
                }

                HStack(spacing: 10) {
                    Text("\(board.videos.count) 条")
                    if board.trendComparable {
                        Text("新上榜 \(board.newCount)")
                        Text("上升 \(board.risingCount)")
                    } else {
                        Text(board.previous == nil ? "首份快照" : "间隔过久，不比较趋势")
                    }
                }
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
            }

            Spacer(minLength: 8)

            Image(systemName: isSelected ? "checkmark.circle.fill" : "chevron.right")
                .font(.system(size: isSelected ? 18 : 12, weight: .semibold))
                .foregroundStyle(isSelected ? RadarTheme.accent : RadarTheme.muted)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isSelected ? RadarTheme.accent.opacity(0.10) : RadarTheme.surface.opacity(0.9))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isSelected ? RadarTheme.accent.opacity(0.42) : RadarTheme.line, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct CoverThumb: View {
    let urlString: String
    var width: CGFloat = 86
    var height: CGFloat = 58
    var radius: CGFloat = 12

    var body: some View {
        AsyncImage(url: RadarURLPolicy.coverURL(urlString)) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFill()
            default:
                ZStack {
                    LinearGradient(
                        colors: [RadarTheme.surfaceHigh, RadarTheme.teal.opacity(0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    RadarMark(
                        size: min(width, height) * 0.7,
                        lineWidth: 0.8,
                        usesBrandGradient: true,
                        brandOpacity: 0.5
                    )
                }
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}

struct VideoTrendBadge: View {
    let video: VideoInsight

    var body: some View {
        if video.isNew {
            badge(text: "新上榜", icon: "sparkles", tint: RadarTheme.accent)
        } else if let delta = video.rankDelta, delta > 0 {
            badge(text: "↑ \(delta)", icon: nil, tint: RadarTheme.green)
        } else if let delta = video.rankDelta, delta < 0 {
            badge(text: "↓ \(-delta)", icon: nil, tint: RadarTheme.red)
        } else if video.rankDelta == 0 {
            badge(text: "持平", icon: nil, tint: RadarTheme.muted)
        }
    }

    private func badge(text: String, icon: String?, tint: Color) -> some View {
        HStack(spacing: 3) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 8, weight: .bold))
            }
            Text(text)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Capsule().fill(tint.opacity(0.11)))
    }
}

struct VideoCard: View {
    let video: VideoInsight

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 11) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 7) {
                        Text(String(format: "%02d", video.item.rank))
                            .font(.system(size: 21, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(video.item.rank <= 3 ? RadarTheme.accent : RadarTheme.secondary)
                        VideoTrendBadge(video: video)
                        Spacer(minLength: 0)
                    }
                    Text(video.item.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(RadarTheme.text)
                        .lineSpacing(3)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
                CoverThumb(urlString: video.item.coverURL)
            }

            TagFlowText(tags: video.item.tags, limit: 3)

            HStack(spacing: 13) {
                StatValue(icon: "play.fill", text: video.item.stats.views.radarCompact)
                StatValue(icon: "hand.thumbsup.fill", text: video.item.stats.likes.radarCompact)
                StatValue(icon: "star.fill", text: video.item.stats.favorites.radarCompact)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .radarCard(padding: 15, radius: 20)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
