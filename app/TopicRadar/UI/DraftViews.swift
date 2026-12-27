import SwiftUI

struct DraftEditorContext: Identifiable {
    let id: UUID
    let draftID: UUID?
    let initialTitle: String
    let initialTags: [String]
    let inspirationBVID: String?

    init(
        id: UUID = UUID(),
        draftID: UUID? = nil,
        initialTitle: String = "",
        initialTags: [String] = [],
        inspirationBVID: String? = nil
    ) {
        self.id = id
        self.draftID = draftID
        self.initialTitle = initialTitle
        self.initialTags = initialTags
        self.inspirationBVID = inspirationBVID
    }

    static let sample = DraftEditorContext(
        initialTitle: "手把手教你写期末论文，我花了7年才学会",
        initialTags: ["千问学习", "经验分享", "论文"]
    )
}

// MARK: - Draft list

struct DraftListView: View {
    @Environment(AppModel.self) private var model
    @State private var editorContext: DraftEditorContext?

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        header
                        if model.drafts.isEmpty {
                            emptyState
                        } else {
                            draftCount
                            ForEach(model.drafts) { draft in
                                NavigationLink(value: draft.id) {
                                    DraftCard(draft: draft)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        model.deleteDraft(draft.id)
                                    } label: {
                                        Label("删除草稿", systemImage: "trash")
                                    }
                                }
                            }
                            privateNotice
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { id in
                DraftDetailView(draftID: id)
            }
            .sheet(item: $editorContext) { context in
                DraftEditorView(context: context)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    SignalDot(color: RadarTheme.orange)
                    Text("TOPICRADAR")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.8)
                        .foregroundStyle(RadarTheme.accent)
                    Text("· 草稿")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(RadarTheme.muted)
                }
                Text("先写出来，\n再让系统挑刺。")
                    .font(.system(size: 31, weight: .heavy, design: .rounded))
                    .foregroundStyle(RadarTheme.text)
                    .lineSpacing(-1)
                    .tracking(-0.4)
                Text("标题 + 标签，保存后按当前快照自检。")
                    .font(.system(size: 13))
                    .foregroundStyle(RadarTheme.secondary)
            }
            Spacer(minLength: 0)
            Button {
                editorContext = DraftEditorContext()
            } label: {
                Label("新草稿", systemImage: "plus")
            }
            .buttonStyle(RadarPrimaryButtonStyle(compact: true))
            .padding(.top, 20)
        }
    }

    private var draftCount: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("\(model.drafts.count)")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .monospacedDigit()
            Text("份草稿")
                .font(.system(size: 12))
                .foregroundStyle(RadarTheme.secondary)
            Spacer()
            Text("按最近修改排序")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
        }
        .padding(.top, 4)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            EmptyRadarView(
                title: "还没有视频草稿",
                message: "先写下你的标题，再挑 1–5 个标签。\n保存之后，系统会按当前热门快照打分。"
            )
            Button {
                editorContext = DraftEditorContext()
            } label: {
                Label("写第一份草稿", systemImage: "square.and.pencil")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(RadarPrimaryButtonStyle())

            Button {
                editorContext = .sample
            } label: {
                Label("用示例开场", systemImage: "wand.and.stars")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(RadarSecondaryButtonStyle())

            HStack(spacing: 8) {
                Image(systemName: "lock.fill")
                Text("草稿只存在这台设备的本地文件里，不上传，不需要登录。")
            }
            .font(.system(size: 10.5))
            .foregroundStyle(RadarTheme.muted)
            .padding(.top, 3)
            .multilineTextAlignment(.center)
        }
    }

    private var privateNotice: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
            Text("草稿与评分历史只保存在本机；点开草稿可以编辑、复评、导出体检卡。")
        }
        .font(.system(size: 10.5))
        .foregroundStyle(RadarTheme.muted)
        .padding(.top, 4)
    }
}

struct DraftCard: View {
    let draft: Draft

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(draft.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(RadarTheme.text)
                    .lineSpacing(2)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                TagFlowText(tags: draft.tags, limit: 3)

                if let latest = draft.latestScore {
                    HStack(spacing: 6) {
                        Text("最近评分 \(latest.createdAt.radarDateText)")
                        if draft.scoreRecords.count > 1 {
                            Text("· \(draft.scoreRecords.count) 次")
                        }
                    }
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
                    .lineLimit(1)
                } else {
                    Text("尚未评分")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(RadarTheme.muted)
                }
            }
            Spacer(minLength: 0)
            ScoreRing(score: draft.latestScore?.total, size: 62, lineWidth: 5, showDenominator: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .radarCard(padding: 14, radius: 21)
        .contentShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
    }
}

// MARK: - Draft detail

struct DraftDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let draftID: UUID

    @State private var editorContext: DraftEditorContext?
    @State private var shareRecord: DraftScoreRecord?
    @State private var historyRecord: DraftScoreRecord?
    @State private var showDeleteConfirmation = false
    @State private var feedback: String?

    private var draft: Draft? { model.draft(with: draftID) }

    var body: some View {
        ZStack {
            AppBackground()
            if let draft {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        draftHeader(draft)
                        actionRow(draft)
                        if let feedback {
                            feedbackView(feedback)
                        }
                        if let latest = draft.latestScore {
                            DraftScoreBody(record: latest)
                        } else {
                            EmptyRadarView(title: "尚未有评分记录", message: "返回编辑草稿并重新保存，以生成第一条系统评分。")
                        }
                        historySection(draft)
                        footerNote
                        deleteButton
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 30)
                }
                .scrollIndicators(.hidden)
            } else {
                EmptyRadarView(title: "草稿不存在", message: "它可能已被删除。")
                    .padding(.horizontal, 24)
            }
        }
        .navigationTitle("草稿详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(RadarTheme.backgroundDeep.opacity(0.96), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .sheet(item: $editorContext) { context in
            DraftEditorView(context: context)
        }
        .sheet(item: $shareRecord) { record in
            ShareCardSheet(record: record)
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $historyRecord) { record in
            ScoreRecordSheet(record: record)
                .presentationDragIndicator(.visible)
        }
        .alert("删除这份草稿？", isPresented: $showDeleteConfirmation) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                model.deleteDraft(draftID)
                dismiss()
            }
        } message: {
            Text("草稿和它的全部评分历史会从这台设备上移除，无法撤销。")
        }
    }

    private func draftHeader(_ draft: Draft) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "VIDEO DRAFT")
            Text(draft.title)
                .font(.system(size: 27, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 1)
            FlowTags(tags: draft.tags, tint: RadarTheme.teal)
            Text("创建于 \(draft.createdAt.radarDateText) · 更新于 \(draft.updatedAt.radarDateText)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
        }
    }

    private func actionRow(_ draft: Draft) -> some View {
        HStack(spacing: 8) {
            Button {
                editorContext = DraftEditorContext(
                    draftID: draft.id,
                    initialTitle: draft.title,
                    initialTags: draft.tags,
                    inspirationBVID: draft.inspirationBVID
                )
            } label: {
                Label("编辑", systemImage: "pencil")
            }
            .buttonStyle(RadarSecondaryButtonStyle(compact: true))

            Button {
                let updated = model.rescoreDraft(draft.id)
                withAnimation(.snappy) {
                    feedback = updated?.latestScore.map { "已追加一条复评记录 · \($0.total?.radarScoreText ?? "样本不足")" }
                }
            } label: {
                Label("复评", systemImage: "arrow.clockwise")
            }
            .buttonStyle(RadarSecondaryButtonStyle(compact: true, tint: RadarTheme.accent))

            Spacer(minLength: 0)

            if let latest = draft.latestScore {
                Button {
                    shareRecord = latest
                } label: {
                    Label("体检卡", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(RadarSecondaryButtonStyle(compact: true, tint: RadarTheme.teal))
            }
        }
    }

    private func feedbackView(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(RadarTheme.accent)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(RadarTheme.text)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(RadarTheme.accent.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(RadarTheme.accent.opacity(0.2), lineWidth: 1))
    }

    private func historySection(_ draft: Draft) -> some View {
        let records = Array(draft.scoreRecords.reversed())
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "评分历史", subtitle: "每次评分都带着当时的快照版本；旧分不覆盖。")
            if records.isEmpty {
                Text("还没有记录。")
                    .font(.system(size: 12))
                    .foregroundStyle(RadarTheme.secondary)
            } else {
                ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                    Button {
                        historyRecord = record
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(index == 0 ? "最新" : "第 \(records.count - index) 次")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(index == 0 ? RadarTheme.accent : RadarTheme.muted)
                                Text(record.createdAt.radarDateText)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(RadarTheme.secondary)
                                Spacer()
                                Text(record.total?.radarScoreText ?? "—")
                                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                                    .foregroundStyle(record.total == nil ? RadarTheme.secondary : RadarTheme.text)
                                Text("/100")
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundStyle(RadarTheme.muted)
                            }
                            HStack(spacing: 8) {
                                Text("快照 \(record.snapshotAt.radarDateText)")
                                Text("规则 \(record.rulesVersion)")
                                if record.title != draft.title { Text("旧标题") }
                            }
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(RadarTheme.muted)
                            .lineLimit(1)
                        }
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if index != records.count - 1 { RadarDivider() }
                }
            }
        }
        .radarCard(padding: 14)
    }

    private var footerNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("复评说明")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(RadarTheme.secondary)
            Text("「复评」会用当前已加载的最新快照重新计算同一份标题与标签，并追加记录。若数据源没有变化，分数也会相同。不同快照下的分差，只说明样本变了，不代表作品变好或变差。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
                .lineSpacing(2)
        }
        .radarCard(padding: 14, radius: 16, fill: RadarTheme.surface.opacity(0.55))
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Label("删除这份草稿", systemImage: "trash")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(RadarTheme.red.opacity(0.9))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Editor

struct DraftEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let context: DraftEditorContext

    @State private var title: String
    @State private var selectedTags: [String]
    @State private var tagInput = ""
    @State private var currentDraftID: UUID?
    @State private var savedDraft: Draft?
    @State private var errorMessage: String?
    @State private var shareRecord: DraftScoreRecord?

    init(context: DraftEditorContext) {
        self.context = context
        _title = State(initialValue: context.initialTitle)
        _selectedTags = State(initialValue: TagNormalizer.deduplicated(context.initialTags))
        _currentDraftID = State(initialValue: context.draftID)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !selectedTags.isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    Group {
                        if let savedDraft, let record = savedDraft.latestScore {
                            savedResult(savedDraft, record: record)
                        } else {
                            editorContent
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 26)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(savedDraft == nil ? "写一份视频草稿" : "系统评分结果")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(RadarTheme.backgroundDeep.opacity(0.96), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(RadarTheme.secondary)
                }
            }
            .safeAreaInset(edge: .bottom) { bottomBar }
            .sheet(item: $shareRecord) { record in
                ShareCardSheet(record: record)
                    .presentationDragIndicator(.visible)
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: Editor UI

    private var editorContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: "SELF CHECK")
                Text("先写你自己的，\n再让系统算。")
                    .font(.system(size: 29, weight: .heavy, design: .rounded))
                    .foregroundStyle(RadarTheme.text)
                    .lineSpacing(-1)
                Text("保存后立刻用当前快照做一次草稿自检。分数是相对排序，不是爆款概率。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(RadarTheme.secondary)
                    .lineSpacing(2)
            }

            titleCard
            tagsCard

            if let errorMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(RadarTheme.orange)
                    Text(errorMessage)
                        .font(.system(size: 12))
                        .foregroundStyle(RadarTheme.secondary)
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(RadarTheme.orange.opacity(0.08)))
            }

            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                Text("评分在保存后自动产生。之后草稿本里可以复评，历史记录不会覆盖。")
            }
            .font(.system(size: 10.5))
            .foregroundStyle(RadarTheme.muted)
            .lineSpacing(2)
        }
    }

    private var titleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel(text: "TITLE")
                Spacer()
                Text("\(title.count)/80")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(title.count > 70 ? RadarTheme.orange : RadarTheme.muted)
            }
            TextField("比如：3 个方法，让 AI 帮你整理期末复习资料", text: $title, axis: .vertical)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(RadarTheme.text)
                .tint(RadarTheme.accent)
                .lineLimit(2...4)
                .textFieldStyle(.plain)
                .onChange(of: title) { _, newValue in
                    if newValue.count > 80 {
                        title = String(newValue.prefix(80))
                    }
                }
            Text("先把封面上的那句话写清楚。这里不提供「生成爆款标题」。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
        }
        .radarCard(padding: 16)
    }

    private var tagsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel(text: "TAGS")
                Spacer()
                Text("\(selectedTags.count)/5")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
            }

            if selectedTags.isEmpty {
                Text("还没有标签。输入一个，或者点下面的「标签抽卡」。")
                    .font(.system(size: 12))
                    .foregroundStyle(RadarTheme.secondary)
                    .padding(.vertical, 2)
            } else {
                FlowLayout(spacing: 7) {
                    ForEach(selectedTags, id: \.self) { tag in
                        RadarTagChip(text: tag, tint: RadarTheme.accent) {
                            removeTag(tag)
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("输入标签，如 AI / 论文", text: $tagInput)
                    .font(.system(size: 14))
                    .foregroundStyle(RadarTheme.text)
                    .tint(RadarTheme.accent)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit { addTagInput() }
                Button("添加") { addTagInput() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(RadarTheme.accent)
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.white.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(RadarTheme.line, lineWidth: 1))

            HStack(spacing: 8) {
                Button {
                    drawTags()
                } label: {
                    Label("标签抽卡", systemImage: "dice")
                }
                .buttonStyle(RadarSecondaryButtonStyle(compact: true, tint: RadarTheme.teal))

                if !selectedTags.isEmpty {
                    Button("清空") { withAnimation(.snappy) { selectedTags = [] } }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(RadarTheme.muted)
                        .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }

            let suggestions = suggestionNames
            if !suggestions.isEmpty {
                RadarDivider()
                Text("顺手加一个")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
                FlowLayout(spacing: 7) {
                    ForEach(suggestions, id: \.self) { tag in
                        Button {
                            addTag(tag)
                        } label: {
                            RadarTagChip(text: tag, tint: RadarTheme.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .radarCard(padding: 16)
    }

    private var suggestionNames: [String] {
        model.suggestedTagNames(limit: 8).filter { candidate in
            !selectedTags.contains(where: {
                TagNormalizer.canonicalKey($0) == TagNormalizer.canonicalKey(candidate)
            })
        }
    }

    // MARK: Editor actions

    private func addTagInput() {
        addTag(tagInput)
        tagInput = ""
    }

    private func addTag(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let display = model.canonicalDisplayTag(trimmed)
        let key = TagNormalizer.canonicalKey(display)
        guard !key.isEmpty else { return }

        if selectedTags.contains(where: { TagNormalizer.canonicalKey($0) == key }) {
            errorMessage = "这个标签已经添加了。"
            return
        }
        guard selectedTags.count < 5 else {
            errorMessage = "最多添加 5 个标签，避免用堆标签代替选题。"
            return
        }
        selectedTags.append(display)
        errorMessage = nil
    }

    private func removeTag(_ tag: String) {
        let key = TagNormalizer.canonicalKey(tag)
        selectedTags.removeAll { TagNormalizer.canonicalKey($0) == key }
    }

    private func drawTags() {
        let pool = model.drawTagNames(limit: 3)
        guard !pool.isEmpty else {
            errorMessage = "当前快照里没有可抽的标签。"
            return
        }
        withAnimation(.snappy(duration: 0.22)) {
            selectedTags = TagNormalizer.deduplicated(pool)
            errorMessage = nil
        }
    }

    private func save() {
        guard canSave else {
            errorMessage = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "先写一个标题，再保存。"
                : "至少选 1 个标签，系统才能看标签样本。"
            return
        }
        guard let draft = model.saveDraft(
            id: currentDraftID,
            title: title,
            tags: selectedTags,
            inspirationBVID: context.inspirationBVID
        ) else {
            errorMessage = "保存失败：没有可用的当前快照。"
            return
        }
        currentDraftID = draft.id
        errorMessage = nil
        withAnimation(.snappy(duration: 0.25)) {
            savedDraft = draft
        }
    }

    // MARK: Saved result

    private func savedResult(_ draft: Draft, record: DraftScoreRecord) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Label("已保存到草稿本", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(RadarTheme.accent)
                Spacer()
                Text("第 \(draft.scoreRecords.count) 次评分")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
            }

            Text(draft.title)
                .font(.system(size: 23, weight: .heavy, design: .rounded))
                .foregroundStyle(RadarTheme.text)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            FlowTags(tags: draft.tags, tint: RadarTheme.teal)

            DraftScoreBody(record: record)

            HStack(spacing: 8) {
                Button {
                    withAnimation(.snappy) { savedDraft = nil }
                } label: {
                    Label("继续修改", systemImage: "pencil")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(RadarSecondaryButtonStyle(compact: true))

                Button {
                    shareRecord = record
                } label: {
                    Label("分享体检卡", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(RadarSecondaryButtonStyle(compact: true, tint: RadarTheme.teal))
            }

            Text("再去草稿本里点开这份草稿，可以用最新快照复评并查看完整评分历史。")
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
                .lineSpacing(2)
        }
    }

    // MARK: Bottom bar

    @ViewBuilder
    private var bottomBar: some View {
        VStack(spacing: 0) {
            RadarDivider()
            if let savedDraft, let record = savedDraft.latestScore {
                HStack(spacing: 10) {
                    Button {
                        shareRecord = record
                    } label: {
                        Label("体检卡", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(RadarSecondaryButtonStyle(compact: true))

                    Button {
                        dismiss()
                    } label: {
                        Text("完成")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(RadarPrimaryButtonStyle())
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 8)
            } else {
                Button {
                    save()
                } label: {
                    Label("保存草稿 → 系统评分", systemImage: "bolt.fill")
                        .frame(maxWidth: .infinity)
                        .opacity(canSave ? 1 : 0.55)
                }
                .buttonStyle(RadarPrimaryButtonStyle())
                .disabled(!canSave)
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 8)
            }
        }
        .background(RadarTheme.backgroundDeep.opacity(0.97).ignoresSafeArea())
    }
}

// MARK: - Reusable score display

struct DraftScoreBody: View {
    let record: DraftScoreRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            hero
            breakdown
            if !record.notes.isEmpty {
                notesCard
            }
            Text("数据快照 \(record.snapshotAt.radarDateText) · 规则 \(record.rulesVersion) · 生成于 \(record.createdAt.radarDateText)")
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundStyle(RadarTheme.muted)
                .lineLimit(2)
        }
    }

    private var hero: some View {
        HStack(alignment: .center, spacing: 17) {
            ScoreRing(score: record.total, size: 106, lineWidth: 9)
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: "DRAFT SCORE")
                Text(record.total == nil ? "样本不足，尚未出总分" : "草稿自检分")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(RadarTheme.text)
                if let total = record.total {
                    Text("\(total.radarScoreText) / 100")
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .foregroundStyle(RadarTheme.accent)
                }
                Text(record.total == nil
                     ? "已有分项见下方；缺样本的项不按 0 分计算。"
                     : "当前快照里的相对排序，不是爆款概率。")
                    .font(.system(size: 11))
                    .foregroundStyle(RadarTheme.secondary)
                    .lineSpacing(2)
                Text("加权覆盖 \(record.coverage.radarPercentText)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
            }
        }
        .radarCard(padding: 16)
    }

    private var breakdown: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionHeading(title: "分项", subtitle: "先看分数来自哪里，再看总分。")
            ForEach(record.lines) { line in
                DraftScoreLineRow(line: line)
            }
            RadarDivider()
            HStack {
                Text("总分 = 各项得分 × 权重之和")
                    .font(.system(size: 10.5))
                    .foregroundStyle(RadarTheme.muted)
                Spacer()
                Text(record.total?.radarScoreText ?? "—")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(record.total == nil ? RadarTheme.secondary : RadarTheme.accent)
            }
        }
        .radarCard(padding: 16)
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                Text("需要知道的限制")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(RadarTheme.orange)
            ForEach(Array(record.notes.enumerated()), id: \.offset) { _, note in
                Text("· \(note)")
                    .font(.system(size: 11))
                    .foregroundStyle(RadarTheme.secondary)
                    .lineSpacing(2)
            }
        }
        .radarCard(padding: 14, radius: 16, fill: RadarTheme.orange.opacity(0.055))
    }
}

struct DraftScoreLineRow: View {
    let line: DraftScoreLine

    private var fraction: CGFloat {
        guard let value = line.value else { return 0 }
        return CGFloat(min(100, max(0, value)) / 100)
    }

    private var tint: Color {
        guard let value = line.value else { return RadarTheme.muted }
        if value >= 70 { return RadarTheme.accent }
        if value >= 40 { return RadarTheme.orange }
        return RadarTheme.red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(line.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(RadarTheme.text)
                Text("权重 \(Int(line.weight))%")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(RadarTheme.muted)
                Spacer()
                if let earned = line.earned {
                    Text("\(earned, specifier: "%.1f") / \(Int(line.weight))")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(tint)
                } else {
                    Text("无样本")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(RadarTheme.muted)
                }
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.06))
                    Capsule()
                        .fill(tint.opacity(line.value == nil ? 0.25 : 0.85))
                        .frame(width: max(3, geometry.size.width * fraction))
                }
            }
            .frame(height: 5)

            Text(line.detail)
                .font(.system(size: 10.5))
                .foregroundStyle(RadarTheme.muted)
                .lineLimit(2)
        }
    }
}

struct ScoreRecordSheet: View {
    @Environment(\.dismiss) private var dismiss
    let record: DraftScoreRecord

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            SectionLabel(text: "ARCHIVED SCORE")
                            Text("历史评分快照")
                                .font(.system(size: 23, weight: .heavy, design: .rounded))
                                .foregroundStyle(RadarTheme.text)
                        }
                        Spacer()
                        Button("关闭") { dismiss() }
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(RadarTheme.secondary)
                            .buttonStyle(.plain)
                    }
                    Text(record.title)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(RadarTheme.text)
                        .lineSpacing(2)
                    FlowTags(tags: record.tags, tint: RadarTheme.teal)
                    DraftScoreBody(record: record)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 26)
            }
            .scrollIndicators(.hidden)
        }
    }
}
