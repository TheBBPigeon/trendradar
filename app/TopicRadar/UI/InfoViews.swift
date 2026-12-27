import SwiftUI

struct DataInfoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        intro
                        routeCard
                        sourceCard
                        snapshotCard
                        scoringCard
                        draftCard
                        titleModelCard
                        fieldCard
                        boundaryCard
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 30)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("说明")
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
        VStack(alignment: .leading, spacing: 7) {
            SectionLabel(text: "ABOUT")
            Text("信息与说明")
                .font(.system(size: 29, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
            Text("数据、评分与使用边界。")
                .font(.system(size: 12.5))
                .foregroundStyle(RadarTheme.secondary)
        }
    }

    private var routeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "当前数据")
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
            if let warning = model.dataWarning {
                Text(warning)
                    .font(.system(size: 11))
                    .foregroundStyle(RadarTheme.orange)
                    .lineSpacing(2)
                Text("可在榜单或统计页点击「重试远程数据」，下拉刷新也会重新发起请求。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(RadarTheme.secondary)
                    .lineSpacing(2)
            }
            RadarDivider()
            Text("最后成功载入：\(model.lastSuccessfulLoad?.radarDateText ?? "—")")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.secondary)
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
                if let url = RadarURLPolicy.repositoryURL(bundle.source.repository) {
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
            SectionHeading(title: "采样窗口")
            if let analysis = model.analysis {
                VStack(spacing: 0) {
                    ForEach(Array(analysis.snapshots.enumerated()), id: \.offset) { index, snapshot in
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
                Text("只显示真实采样点，没有的日期不补。相邻两份间隔约 24 小时；「上一份」是时间上紧邻的可用快照，不是固定 30 分钟。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(RadarTheme.muted)
                    .lineSpacing(2)
                RadarDivider()
                infoLine("历史榜单", "榜单页可切换到任意已加载快照查看当日排名。视频详情始终展示该视频的全部快照记录，不按所选日期截断；退出榜单后的日期标记为「未上榜」。")
            }
        }
        .radarCard(padding: 15)
    }

    private var scoringCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "视频与标签评分")
            infoLine("视频分", "名次 25 · 观看 15 · 点赞率 10 · 收藏率 10 · 投币率 10 · 趋势 30。各项在同快照内百分位归一化，观看用 log1p；有效权重不足 80% 时不出该视频的总分。")
            infoLine("标签综合分", "取该标签下可评分视频的前 3 名平均。当前热度指数只使用名次、观看、点赞率、收藏率、投币率五个当前分项，重新归一化到 100；上升指数是当前热度前 3 条视频的趋势分均值。")
            infoLine("趋势与名次", "用相邻快照里同一 bvid 的名次变化描述「最近发生什么」，没有官方趋势指数。名次是 B 站热门流返回顺序，不是全站排行榜。")
            infoLine("标签合并", "只做 NFKC、大小写和空格规范化，不做语义合并；例如 AI 与 AI 绘画是两个标签。")
            infoLine("缺失样本", "没有样本的标签显示「无样本」，不补数据，也不按 0 分计算。")
        }
        .radarCard(padding: 15)
    }

    private var draftCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "草稿评分")
            infoLine("四项权重", "标签热度 30 · 标签上升 25 · 标题–标签匹配 25 · 标题写法 20。每项先换算到 100 分，再按权重求和。")
            infoLine("何时不出总分", "标题为空、标签在当前快照没有样本、缺少可比的上升趋势样本或任一分项缺失时，该项显示「无样本」，分项不按 0 分计算；四项不全不出总分。")
            infoLine("复评", "「复评」会用当前已加载的最新快照重新计算同一份标题与标签，并追加记录。若数据源没有变化，分数也会相同。不同快照下的分差，只说明样本变了，不代表作品变好或变差。")
            infoLine("如何理解", "草稿自检分只反映当前这份样本里的可解释特征，是相对排序，不是爆款概率，不代表未来流量，也不构成创作建议。")
            infoLine("保存", "保存后立刻评分，历史分数不覆盖；草稿和评分历史保存在本机 Application Support，不需要登录，也不上传。")
        }
        .radarCard(padding: 15)
    }

    private var titleModelCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "标题分析与模型")
            infoLine("标题写法", "信号只描述标题的表面结构；同时出现的写法不等于因果，更不是流量承诺。")
            infoLine("标题意图", "CoreML 六类：教程攻略 / 测评避坑 / 清单盘点 / 对比反差 / 情绪故事 / 新闻吃瓜。235 条真实标题用关键词规则弱标注，20% holdout 的规则标签一致率为 87.2%。这是 bootstrap 标签，不是人工标注准确率。意图分类只作辅助标签，不参与评分，置信度不是标题质量分。")
            infoLine("关键词", "TF-IDF = 词在本标题中的频次 × 该词在当前快照标题中的稀有度。")
            infoLine("模型更新", "MVP 不更新模型：不下载、不重训，不做远程推理；模型随 App 打包。")
        }
        .radarCard(padding: 15)
    }

    private var fieldCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: "领域词")
            Text("领域词会与标题、UP、分区和标签的规范化文字做包含匹配，忽略大小写与空格。它不是语义理解：例如「学习」不会自动找到「备考」。最多添加 5 个，用于筛选「与我相关」并影响标签抽卡。")
                .font(.system(size: 11))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(3)
        }
        .radarCard(padding: 15)
    }

    private var boundaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: "边界与隐私")
            Text("• Bilibili-Analyzer 数据来自公开 B 站热门接口，不是 B 站官方授权或 SLA。\n• 这里使用的是历史日级快照，不是实时数据；最新快照也可能有延迟，不能被当作全站排行榜。\n• 仅用于课程项目与个人学习；不下载视频，不抓评论，不采集个人数据。\n• 远程路由切换后，仍会保留 Bundle 种子作为离线回退。\n• 分享卡在本机生成，使用当前评分记录与草稿标签。")
                .font(.system(size: 11))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(4)
        }
        .radarCard(padding: 15, fill: RadarTheme.surface.opacity(0.66))
    }

    private func infoLine(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(RadarTheme.text)
            Text(body)
                .font(.system(size: 11))
                .foregroundStyle(RadarTheme.secondary)
                .lineSpacing(2)
        }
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
                        VStack(alignment: .leading, spacing: 6) {
                            SectionLabel(text: "MY FIELD")
                            Text("我的领域词")
                                .font(.system(size: 29, weight: .heavy, design: .rounded))
                                .foregroundStyle(RadarTheme.text)
                            Text("最多选 5 个。")
                                .font(.system(size: 12.5))
                                .foregroundStyle(RadarTheme.secondary)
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
                                Text("还没有领域词")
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
