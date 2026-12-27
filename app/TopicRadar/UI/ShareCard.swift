import SwiftUI
import UIKit

struct ShareCardSheet: View {
    @Environment(\.dismiss) private var dismiss
    let record: DraftScoreRecord

    @State private var renderedImage: UIImage?
    @State private var fileURL: URL?
    @State private var renderError: String?

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 5) {
                            SectionLabel(text: "SHARE CARD")
                            Text("草稿体检卡")
                                .font(.system(size: 28, weight: .heavy, design: .rounded))
                                .foregroundStyle(RadarTheme.text)
                            Text("用 Core Graphics 渲染成 PNG · 1080 × 1440")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(RadarTheme.secondary)
                        }
                        Spacer()
                        Button("关闭") { dismiss() }
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(RadarTheme.secondary)
                            .buttonStyle(.plain)
                    }

                    if let renderedImage {
                        Image(uiImage: renderedImage)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .stroke(RadarTheme.line, lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
                    } else if let renderError {
                        VStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 28))
                                .foregroundStyle(RadarTheme.orange)
                            Text(renderError)
                                .font(.system(size: 12))
                                .foregroundStyle(RadarTheme.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    } else {
                        ProgressView()
                            .tint(RadarTheme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 80)
                    }

                    if let fileURL {
                        ShareLink(item: fileURL) {
                            Label("分享这张体检卡", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(RadarPrimaryButtonStyle())

                        Text("图片来源：本机 ImageRenderer 生成的 PNG；榜单数据来自 B 站公开热门快照。")
                            .font(.system(size: 10.5))
                            .foregroundStyle(RadarTheme.muted)
                            .lineSpacing(2)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .task { await render() }
    }

    @MainActor
    private func render() async {
        // Let the sheet finish one layout pass before snapshotting.
        await Task.yield()

        let content = ShareCardView(record: record)
            .frame(width: 360, height: 480)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(width: 360, height: 480)
        renderer.isOpaque = true

        guard let image = renderer.uiImage, let png = image.pngData() else {
            renderError = "图片渲染失败，请关闭后重试。"
            return
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("TopicRadar-Check-\(record.id.uuidString).png")
        do {
            try png.write(to: url, options: [.atomic])
            renderedImage = image
            fileURL = url
        } catch {
            renderError = "无法写入临时 PNG：\(error.localizedDescription)"
        }
    }
}

struct ShareCardView: View {
    let record: DraftScoreRecord

    private var lines: [DraftScoreLine] { record.lines }
    private var signatureTags: [String] { Array(record.tags.prefix(4)) }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [RadarTheme.backgroundDeep, Color(hex: 0x0C241A), RadarTheme.background],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [RadarTheme.accent.opacity(0.16), .clear],
                center: .topTrailing,
                startRadius: 5,
                endRadius: 250
            )
            RadarMark(size: 330, tint: RadarTheme.accent.opacity(0.34), lineWidth: 1)
                .offset(x: 95, y: -165)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("TOPICRADAR")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(2.2)
                            .foregroundStyle(RadarTheme.accent)
                        Text("草稿体检卡")
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundStyle(RadarTheme.text)
                    }
                    Spacer()
                    Text("DRAFT CHECK")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(RadarTheme.muted)
                }

                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text(record.total?.radarScoreText ?? "—")
                        .font(.system(size: 68, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(record.total == nil ? RadarTheme.secondary : RadarTheme.accent)
                    Text("/100")
                        .font(.system(size: 15, weight: .medium, design: .monospaced))
                        .foregroundStyle(RadarTheme.secondary)
                        .padding(.bottom, 11)
                    Spacer()
                }
                .padding(.top, 12)

                Text(record.title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(RadarTheme.text)
                    .lineSpacing(2)
                    .lineLimit(3)
                    .frame(minHeight: 54, alignment: .topLeading)

                FlowLayout(spacing: 5) {
                    ForEach(Array(signatureTags.enumerated()), id: \.offset) { _, tag in
                        Text("#\(tag)")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(RadarTheme.teal)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(RadarTheme.teal.opacity(0.09)))
                    }
                }
                .padding(.top, 7)

                VStack(spacing: 7) {
                    ForEach(lines) { line in
                        HStack(spacing: 7) {
                            Text(line.name)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(RadarTheme.secondary)
                                .frame(width: 89, alignment: .leading)
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.white.opacity(0.08))
                                    Capsule()
                                        .fill(line.value == nil ? RadarTheme.muted.opacity(0.3) : RadarTheme.accent)
                                        .frame(width: max(2, geometry.size.width * CGFloat(min(100, max(0, line.value ?? 0)) / 100)))
                                }
                            }
                            .frame(height: 4)
                            Text(line.value == nil ? "无样本" : line.value!.radarScoreText)
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(line.value == nil ? RadarTheme.muted : RadarTheme.text)
                                .frame(width: 31, alignment: .trailing)
                        }
                    }
                }
                .padding(.top, 12)

                Spacer(minLength: 0)

                Rectangle()
                    .fill(RadarTheme.line)
                    .frame(height: 1)
                    .padding(.bottom, 9)

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("B站热门 · \(record.snapshotAt.radarDateText) 快照")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(RadarTheme.secondary)
                        Text("系统自检 · 不是爆款预测 · 不代表流量承诺")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(RadarTheme.muted)
                    }
                    Spacer()
                    Text("8 份样本\n\(record.rulesVersion)")
                        .font(.system(size: 8.5, design: .monospaced))
                        .foregroundStyle(RadarTheme.muted)
                        .multilineTextAlignment(.trailing)
                }
            }
            .padding(24)
        }
        .frame(width: 360, height: 480)
        .clipped()
    }
}
