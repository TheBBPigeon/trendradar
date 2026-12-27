import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        ZStack {
            AppBackground()

            if model.isLoading && model.analysis == nil {
                RadarSplashView()
            } else if model.analysis != nil {
                TabView(selection: $model.selectedTab) {
                    FeedView()
                        .tabItem {
                            Label("榜单", systemImage: "chart.bar.fill")
                        }
                        .tag(AppTab.feed)

                    StatsView()
                        .tabItem {
                            Label("统计", systemImage: "number")
                        }
                        .tag(AppTab.stats)

                    DraftListView()
                        .tabItem {
                            Label("草稿", systemImage: "square.and.pencil")
                        }
                        .tag(AppTab.drafts)
                }
                .tint(RadarTheme.accent)
                .toolbarBackground(RadarTheme.backgroundDeep.opacity(0.96), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .toolbarColorScheme(.dark, for: .tabBar)
                .overlay(alignment: .top) {
                    if model.isRefreshing {
                        HStack(spacing: 7) {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(RadarTheme.accent)
                            Text(model.isRemote ? "连接数据源…" : "读取本地种子…")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(RadarTheme.text)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(RadarTheme.surfaceHigh.opacity(0.96)))
                        .overlay(Capsule().stroke(RadarTheme.line, lineWidth: 1))
                        .padding(.top, 58)
                        .allowsHitTesting(false)
                    }
                }
            } else {
                LoadFailureView(
                    message: model.loadError ?? "暂时没有可用数据",
                    onRetry: { Task { await model.retryInitialLoad() } }
                )
            }
        }
        .task { await model.bootstrap() }
        .alert("草稿存储异常", isPresented: Binding(
            get: { model.draftStorageError != nil },
            set: { if !$0 { model.draftStorageError = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(model.draftStorageError ?? "")
        }
    }
}

struct RadarSplashView: View {
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            RadarMark(size: 150, lineWidth: 1.4, usesBrandGradient: true)
                .padding(.bottom, 6)
            Text("TOPICRADAR")
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .tracking(4)
                .foregroundStyle(RadarTheme.brandGradient)
            Text("自媒体热点选题雷达")
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
            Text("正在校准你的雷达…")
                .font(.system(size: 13))
                .foregroundStyle(RadarTheme.secondary)
            ProgressView()
                .tint(RadarTheme.accent)
                .padding(.top, 6)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 24)
    }
}

struct LoadFailureView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            RadarMark(size: 90, tint: RadarTheme.orange)
            Text("雷达没有收到信号")
                .font(.system(size: 23, weight: .bold, design: .rounded))
                .foregroundStyle(RadarTheme.text)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(RadarTheme.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.horizontal, 26)
            Button("重新载入", action: onRetry)
                .buttonStyle(RadarPrimaryButtonStyle())
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
