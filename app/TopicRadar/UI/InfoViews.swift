import SwiftUI

struct DataInfoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 15) {
                        intro
                        routeCard
                        sourceCard
                        snapshotCard
                        methodCard
                        modelCard
                        boundaryCard
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("数据说明")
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

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionLabel(text: "DATA / METHOD")
                Spacer()
                Label(model.isRemote ? "REMOTE" : "LOCAL SEED", systemImage: model.isRemote ? "network" : "shippingbox")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(RadarTheme.accent)
            }
            Text("这些数字从哪来？")
                .font(.system(size: 29, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
            Text("当前开发版使用 8 份真实 B 站热门历史快照。它是一份离线样本，不是实时榜，也不是全站排行榜。")
                .font(.system(size: 12.5))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(3)
        }
    }

    private var routeCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionHeading(title: "当前数据路由")
            HStack(spacing: 10) {
                Image(systemName: model.isRemote ? "antenna.radiowaves.left.and.right" : "shippingbox.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(RadarTheme.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.routeDescription)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(RadarTheme.text)
                    Text(model.isRemote ? "URLSession 拉取远程静态数据包" : "Bundle 中的 seed_bundle.json")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(RadarTheme.muted)
                }
                Spacer()
            }
            RadarDivider()
            Text("远程路由已预留：等 Windows 采集 + Cloudflare Pages 准备好后，把 AppConfig.route 改为 .remote(baseURL: …)，或设置环境变量 TOPICRADAR_REMOTE_BASE_URL。当前没有访问任何远程服务。")
                .font(.system(size: 11))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(2)
            Text("最后成功载入：\(model.lastSuccessfulLoad?.radarDateText ?? "—")")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
        }
        .radarCard(padding: 15)
    }

    private var sourceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: "来源与数据时间")
            if let bundle = model.sourceBundle {
                Text(bundle.source.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(RadarTheme.text)
                Text(bundle.source.note)
                    .font(.system(size: 11))
                    .foregroundStyle(RadarTheme.secondary)
                    .lineSpacing(2)
                Text(bundle.source.license)
                    .font(.system(size: 10.5))
                    .foregroundStyle(RadarTheme.muted)
                if let url = URL(string: bundle.source.repository) {
                    Link(destination: url) {
                        Label("查看 BiliBili-Analyzer result 分支", systemImage: "arrow.up.right.square")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(RadarTheme.teal)
                    }
                }
                Text("本地种子生成时间 \(bundle.generatedAt.radarDateText) · 默认采样间隔约 \(bundle.intervalMinutes) 分钟（约 24 小时）")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
            } else {
                Text("尚未加载数据。")
                    .foregroundStyle(RadarTheme.secondary)
            }
        }
        .radarCard(padding: 15)
    }

    private var snapshotCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionHeading(title: "8 份快照的观察窗", subtitle: "只显示真实采样点；没有的日期不补。")
            if let analysis = model.analysis {
                VStack(spacing: 0) {
                    ForEach(Array(analysis.snapshots.enumerated()), id: \.element.id) { index, snapshot in
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(index + 1)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(index == analysis.snapshots.count - 1 ? RadarTheme.accent : RadarTheme.muted)
                                .frame(width: 20, alignment: .leading)
                            Text(snapshot.capturedAt.radarDateText)
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(index == analysis.snapshots.count - 1 ? RadarTheme.text : RadarTheme.secondary)
                            Spacer()
                            Text("\(snapshot.items.count) 条")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(RadarTheme.secondary)
                            if index == analysis.snapshots.count - 1 {
                                Text("最新")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(RadarTheme.accentInk)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(RadarTheme.accent))
                            }
                        }
                        .padding(.vertical, 7)
                        if index != analysis.snapshots.count - 1 { RadarDivider() }
                    }
                }
                Text("相邻两份间隔约 24 小时；「上一份」是时间上紧邻的可用快照，不是固定 30 分钟。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(RadarTheme.muted)
            }
        }
        .radarCard(padding: 15)
    }

    private var methodCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionHeading(title: "我们算的到底是什么")
            infoLine("趋势不是官方热度", "我们用相邻快照里同一 bvid 的名次与出现变化描述「最近发生什么」；没有官方趋势指数。")
            infoLine("没有把口径相加", "播放、点赞、收藏、投币先各自在同快照内百分位归一化；观看用 log1p，互动用互动率。")
            infoLine("缺失不当 0", "有效权重不足 80% 时不给视频综合分；没有样本的标签显示「无样本」，草稿总分暂缺。")
            infoLine("不是爆款预测", "草稿自检分只反映当前这份样本里的可解释特征，不代表未来流量，不构成创作建议。")
            Text("当前规则：名次 25 · 观看 15 · 点赞 10 · 收藏 10 · 投币 10 · 升降趋势 30；草稿：标签热度 30 · 上升 25 · 标题–标签匹配 25 · 标题写法 20。")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
                .lineSpacing(3)
        }
        .radarCard(padding: 15)
    }

    private func infoLine(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(RadarTheme.text)
            Text(body)
                .font(.system(size: 11))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(2)
        }
    }

    private var modelCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: "标题意图模型", subtitle: "b · AI / CoreML")
            HStack(spacing: 8) {
                Label(TitleIntentClassifier.shared.isAvailable ? "模型已随 App 打包" : "模型不可用",
                      systemImage: TitleIntentClassifier.shared.isAvailable ? "checkmark.seal.fill" : "xmark.seal")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(TitleIntentClassifier.shared.isAvailable ? RadarTheme.accent : RadarTheme.orange)
                Spacer()
            }
            Text("六类：教程攻略 / 测评避坑 / 清单盘点 / 对比反差 / 情绪故事 / 新闻吃瓜。235 条真实标题用关键词规则弱标注，20% holdout 的规则标签一致率为 87.2%。这是 bootstrap 标签，不是人工标注准确率。")
                .font(.system(size: 11))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(2)
            Text("MVP 不更新模型：不下载，不远程推理；模型只输出辅助类别，不进入草稿评分权重。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
                .lineSpacing(2)
        }
        .radarCard(padding: 15)
    }

    private var boundaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: "边界与隐私")
            Text("• Bilibili-Analyzer 数据来自公开 B 站热门接口；不是 B 站官方授权或 SLA。\n• 这里使用的是历史日级快照，不是实时数据；最新快照也可能有延迟。\n• 仅用于课程项目与个人学习，不下载视频，不抓评论，不采集个人数据。\n• 草稿和评分历史保存在本机 Application Support，不需要登录，也不上传。\n• 远程路由切换后，仍会保留 Bundle 种子作为离线回退。")
                .font(.system(size: 11))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(4)
        }
        .radarCard(padding: 15, fill: RadarTheme.surface.opacity(0.65))
    }
}

struct DomainEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var terms: [String] = []
    @State private var input = ""
    @State private var didLoad = false

    private let ideas = ["AI", "AIGC", "大学生", "学习", "科普", "论文", "求职", "效率", "编程", "职场"]

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 7) {
                            SectionLabel(text: "MY FIELD")
                            Text("我的领域词")
                                .font(.system(size: 29, weight: .heavy, design: .rounded))
                                .foregroundStyle(RadarTheme.text)
                            Text("最多 5 个。用来筛「与我相关」，也决定标签抽卡偏向哪一组标签。")
                                .font(.system(size: 12.5))
                                .foregroundStyle(RadarTheme.secondary)
                                .lineSpacing(2)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                SectionLabel(text: "SELECTED")
                                Spacer()
                                Text("\(terms.count)/5")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(RadarTheme.muted)
                            }
                            if terms.isEmpty {
                                Text("还没有领域词。")
                                    .font(.system(size: 12))
                                    .foregroundStyle(RadarTheme.muted)
                            } else {
                                FlowLayout(spacing: 7) {
                                    ForEach(terms, id: \.self) { term in
                                        RadarTagChip(text: term, tint: RadarTheme.teal) {
                                            terms.removeAll { TagNormalizer.canonicalKey($0) == TagNormalizer.canonicalKey(term) }
                                        }
                                    }
                                }
                            }

                            HStack(spacing: 8) {
                                TextField("输入一个领域词，如 AI、论文", text: $input)
                                    .font(.system(size: 14))
                                    .foregroundStyle(RadarTheme.text)
                                    .tint(RadarTheme.accent)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .submitLabel(.done)
                                    .onSubmit { addInput() }
                                Button("添加") { addInput() }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(RadarTheme.accent)
                                    .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 42)
                            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.white.opacity(0.045)))
                            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(RadarTheme.line, lineWidth: 1))

                            let availableIdeas = ideas.filter { idea in
                                !terms.contains(where: { TagNormalizer.canonicalKey($0) == TagNormalizer.canonicalKey(idea) })
                            }
                            if !availableIdeas.isEmpty {
                                RadarDivider()
                                Text("快速添加")
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(RadarTheme.muted)
                                FlowLayout(spacing: 7) {
                                    ForEach(availableIdeas, id: \.self) { idea in
                                        Button {
                                            add(idea)
                                        } label: {
                                            RadarTagChip(text: idea, tint: RadarTheme.secondary)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .radarCard(padding: 16)

                        VStack(alignment: .leading, spacing: 7) {
                            Label("筛选规则是字面匹配", systemImage: "text.magnifyingglass")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(RadarTheme.secondary)
                            Text("领域词会与标题、UP、分区和标签的规范化文字做包含匹配（忽略大小写与空格）。它不是语义理解：比如「学习」不会自动找到「备考」。")
                                .font(.system(size: 11))
                                .foregroundStyle(RadarTheme.muted)
                                .lineSpacing(2)
                        }
                        .radarCard(padding: 14, radius: 16, fill: RadarTheme.surface.opacity(0.62))

                        Button("恢复推荐领域词") {
                            withAnimation(.snappy) { terms = AppConfig.defaultDomainTerms }
                            apply()
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(RadarTheme.secondary)
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 26)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("我的领域")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(RadarTheme.backgroundDeep.opacity(0.96), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(RadarTheme.secondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        apply()
                        dismiss()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(RadarTheme.accent)
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            terms = model.domainTerms
        }
    }

    private func addInput() {
        add(input)
        input = ""
    }

    private func add(_ raw: String) {
        let display = TagNormalizer.displayName(raw)
        let key = TagNormalizer.canonicalKey(display)
        guard !key.isEmpty else { return }
        guard !terms.contains(where: { TagNormalizer.canonicalKey($0) == key }) else { return }
        guard terms.count < 5 else { return }
        terms.append(display)
    }

    private func apply() {
        model.setDomainTerms(terms)
    }
}
