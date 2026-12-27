import SwiftUI

struct RadarTagChip: View {
    let text: String
    var tint: Color = RadarTheme.accent
    var showHash: Bool = true
    var onRemove: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 5) {
            Text(showHash ? "#\(text)" : text)
                .lineLimit(1)
            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.plain)
                .foregroundStyle(tint.opacity(0.8))
            }
        }
        .font(.system(size: 12, weight: .medium, design: .rounded))
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(tint.opacity(0.10)))
        .overlay(Capsule().stroke(tint.opacity(0.22), lineWidth: 1))
    }
}

struct RadarSearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(RadarTheme.muted)
            TextField(placeholder, text: $text)
                .font(.system(size: 14))
                .foregroundStyle(RadarTheme.text)
                .tint(RadarTheme.accent)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(RadarTheme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 13)
        .frame(height: 42)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(RadarTheme.line, lineWidth: 1)
                )
        )
    }
}

struct RadarPrimaryButtonStyle: ButtonStyle {
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .rounded))
            .foregroundStyle(RadarTheme.accentInk)
            .padding(.horizontal, compact ? 13 : 17)
            .padding(.vertical, compact ? 9 : 13)
            .background(Capsule().fill(RadarTheme.accent.opacity(configuration.isPressed ? 0.78 : 1)))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct RadarSecondaryButtonStyle: ButtonStyle {
    var compact: Bool = false
    var tint: Color = RadarTheme.text

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .rounded))
            .foregroundStyle(tint)
            .padding(.horizontal, compact ? 13 : 17)
            .padding(.vertical, compact ? 9 : 13)
            .background(Capsule().fill(Color.white.opacity(configuration.isPressed ? 0.12 : 0.06)))
            .overlay(Capsule().stroke(RadarTheme.line, lineWidth: 1))
    }
}

struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .tracking(1.6)
            .foregroundStyle(RadarTheme.muted)
    }
}

struct RadarInfoButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "info.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(RadarTheme.secondary)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.white.opacity(0.04)))
                .overlay(Circle().stroke(RadarTheme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("说明")
    }
}

struct DataSourceWarningBanner: View {
    let title: String
    let message: String
    let isRetrying: Bool
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(RadarTheme.orange)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(RadarTheme.text)
                        .accessibilityIdentifier("dataSourceWarningTitle")
                    Text(message)
                        .font(.system(size: 11))
                        .foregroundStyle(RadarTheme.secondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button(action: onRetry) {
                HStack(spacing: 6) {
                    if isRetrying {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(RadarTheme.accent)
                        Text("正在重试远程数据…")
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .bold))
                        Text("重试远程数据")
                    }
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(RadarTheme.accent)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Capsule().fill(RadarTheme.accent.opacity(0.10)))
                .overlay(Capsule().stroke(RadarTheme.accent.opacity(0.24), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(isRetrying)
            .accessibilityIdentifier("remoteRetryButton")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .radarCard(padding: 13, radius: 18, fill: RadarTheme.orange.opacity(0.07))
    }
}

struct RadarBackToTopButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(RadarTheme.accent)
                Text("顶部")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(RadarTheme.text)
            }
            .padding(.horizontal, 13)
            .frame(height: 38)
            .background(Capsule().fill(RadarTheme.surfaceHigh.opacity(0.96)))
            .overlay(Capsule().stroke(RadarTheme.line, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.34), radius: 10, x: 0, y: 4)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("回到顶部")
        .accessibilityIdentifier("backToTopButton")
    }
}

struct SectionHeading: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(RadarTheme.text)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(RadarTheme.secondary)
            }
        }
    }
}

struct ScoreRing: View {
    let score: Double?
    var size: CGFloat = 96
    var lineWidth: CGFloat = 8
    var showDenominator: Bool = true

    private var fraction: CGFloat {
        guard let score else { return 0 }
        return CGFloat(min(100, max(0, score)) / 100)
    }

    private var color: Color {
        guard let score else { return RadarTheme.muted }
        if score >= 70 { return RadarTheme.accent }
        if score >= 40 { return RadarTheme.orange }
        return RadarTheme.red
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.075), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                if let score {
                    Text(score.radarScoreText)
                        .font(.system(size: size * 0.28, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(RadarTheme.text)
                } else {
                    Text("—")
                        .font(.system(size: size * 0.28, weight: .heavy, design: .rounded))
                        .foregroundStyle(RadarTheme.secondary)
                }
                if showDenominator {
                    Text("满分 100")
                        .font(.system(size: max(8, size * 0.085), weight: .medium, design: .monospaced))
                        .foregroundStyle(RadarTheme.muted)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

struct StatValue: View {
    let icon: String
    let text: String
    var tint: Color = RadarTheme.secondary

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(tint.opacity(0.9))
            Text(text)
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(RadarTheme.secondary)
                .lineLimit(1)
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct RadarKeyValue: View {
    let label: String
    let value: String
    var tint: Color = RadarTheme.text

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(RadarTheme.muted)
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct RadarDivider: View {
    var body: some View {
        Rectangle()
            .fill(RadarTheme.line)
            .frame(height: 1)
    }
}

struct SignalDot: View {
    var color: Color = RadarTheme.accent
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .shadow(color: color.opacity(0.6), radius: 4)
    }
}

struct EmptyRadarView: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            RadarMark(size: 78, lineWidth: 1, usesBrandGradient: true)
            Text(title)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(RadarTheme.text)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(RadarTheme.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 38)
    }
}

struct FlowTags: View {
    let tags: [String]
    var limit: Int? = nil
    var tint: Color = RadarTheme.secondary
    let onTap: ((String) -> Void)?

    init(tags: [String], limit: Int? = nil, tint: Color = RadarTheme.secondary, onTap: ((String) -> Void)? = nil) {
        self.tags = tags
        self.limit = limit
        self.tint = tint
        self.onTap = onTap
    }

    var body: some View {
        FlowLayout(spacing: 7) {
            ForEach(Array(tags.prefix(limit ?? tags.count).enumerated()), id: \.offset) { _, tag in
                if let onTap {
                    Button {
                        onTap(tag)
                    } label: {
                        RadarTagChip(text: tag, tint: tint)
                    }
                    .buttonStyle(.plain)
                } else {
                    RadarTagChip(text: tag, tint: tint)
                }
            }
        }
    }
}

struct TagFlowText: View {
    let tags: [String]
    var limit: Int = 3

    var body: some View {
        Text(tags.prefix(limit).map { "#\($0)" }.joined(separator: "  "))
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(RadarTheme.teal.opacity(0.88))
            .lineLimit(1)
    }
}
