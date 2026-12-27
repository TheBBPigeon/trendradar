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
    @State private var refreshError: String?

    private var analysis: AnalysisData? { model.analysis }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        heroHeader

                        if let analysis {
                            domainSummary
                            RadarSearchField(placeholder: "搜标题、UP 或标签", text: $searchText)
                            filterStrip(analysis: analysis)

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
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    await model.refresh()
                    refreshError = model.dataWarning
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { bvid in
                VideoDetailView(videoID: bvid)
            }
            .sheet(isPresented: $showingInfo) {
                DataInfoView()
            }
            .sheet(isPresented: $showingDomainEditor) {
                DomainEditorView()
            }
            .alert("刷新失败", isPresented: Binding(
                get: { refreshError != nil },
                set: { if !$0 { refreshError = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text("请稍后再试。")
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
            Text("今天，拍什么？")
                .font(.system(size: 33, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .tracking(-0.6)
            if let latest = analysis?.latest {
                Text("B站热门 · \(latest.capturedAt.radarDateText) · \(latest.items.count) 条")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(RadarTheme.secondary)
            }
        }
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

    private func filterStrip(analysis: AnalysisData) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(FeedFilter.allCases) { item in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { filter = item }
                    } label: {
                        HStack(spacing: 5) {
                            Text(item.rawValue)
                            Text("\(count(for: item, analysis: analysis))")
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
        guard let analysis else { return [] }
        var items = analysis.videos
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

    private func count(for filter: FeedFilter, analysis: AnalysisData) -> Int {
        switch filter {
        case .all:
            return analysis.videos.count
        case .new:
            return analysis.newCount
        case .rising:
            return analysis.risingCount
        case .related:
            return analysis.videos.filter { model.isRelated($0) }.count
        }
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
