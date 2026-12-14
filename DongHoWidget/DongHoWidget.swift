import WidgetKit
import SwiftUI
import ActivityKit
import AppIntents

@main
struct DongHoWidgetBundle: WidgetBundle {
    var body: some Widget {
        ClockWidget()
        ClockLiveActivity()
        StopwatchLiveActivity()
    }
}

// MARK: - Chữ giờ chạy từng giây (hệ thống tự cập nhật)

struct LiveClockText: View {
    let start: Date
    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                // Giờ thật, hệ thống tự cập nhật từng giây, không bị dừng lúc nửa đêm
                Text(.currentDate, format: Date.FormatStyle.dateTime
                    .hour(.twoDigits(amPM: .omitted))
                    .minute(.twoDigits)
                    .second(.twoDigits)
                    .locale(Locale(identifier: "en_GB")))
            } else {
                Text(timerInterval: start...start.addingTimeInterval(86_400), countsDown: false)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.center)
    }
}

/// Đếm ngược tới giờ sale (kiểu đếm giờ gốc của iOS, hiển thị ổn định trên Live Activity)
struct CountdownText: View {
    let date: Date
    var body: some View {
        Text(timerInterval: Date()...date, countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}

// MARK: - Widget màn hình chính & màn hình khoá

struct ClockEntry: TimelineEntry {
    let date: Date
}

struct ClockProvider: TimelineProvider {
    func placeholder(in context: Context) -> ClockEntry { ClockEntry(date: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (ClockEntry) -> Void) {
        completion(ClockEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ClockEntry>) -> Void) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var entries = [ClockEntry(date: Date())]
        // Thêm mốc mỗi nửa đêm để đồng hồ quay về 0:00:00
        for d in 1...3 {
            if let next = cal.date(byAdding: .day, value: d, to: today) {
                entries.append(ClockEntry(date: next))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct ClockWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ClockEntry

    private var start: Date { ClockMath.dayStart(for: entry.date) }
    private var dateText: Text {
        Text(entry.date, format: .dateTime.weekday(.wide).day().month(.wide)
            .locale(Locale(identifier: "vi_VN")))
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            LiveClockText(start: start)
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                LiveClockText(start: start)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .padding(4)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                dateText.font(.caption)
                LiveClockText(start: start)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
            }
        default:
            VStack(spacing: 6) {
                dateText
                    .font(.caption)
                    .foregroundStyle(.secondary)
                LiveClockText(start: start)
                    .font(.system(size: family == .systemSmall ? 34 : 56,
                                  weight: .bold, design: .rounded))
                    .foregroundStyle(.orange)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
        }
    }
}

extension View {
    @ViewBuilder
    func widgetBackground() -> some View {
        if #available(iOS 17.0, *) {
            containerBackground(for: .widget) { Color(uiColor: .systemBackground) }
        } else {
            background(Color(uiColor: .systemBackground))
        }
    }
}

struct ClockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ClockWidget", provider: ClockProvider()) { entry in
            ClockWidgetView(entry: entry).widgetBackground()
        }
        .configurationDisplayName("Đồng hồ giây")
        .description("Giờ : phút : giây chạy liên tục.")
        .supportedFamilies([.systemSmall, .systemMedium,
                            .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

// MARK: - Live Activity (màn hình khoá + Dynamic Island)

/// Nút ✕: bấm là kết thúc Live Activity, không cần mở app (iOS 17+)
struct StopClockButton: View {
    var size: CGFloat = 36
    var body: some View {
        if #available(iOS 17.0, *) {
            Button(intent: StopClockIntent()) {
                Image(systemName: "xmark")
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Circle().fill(Color.white.opacity(0.18)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tắt")
        }
    }
}

/// Dòng đếm ngược tới giờ sale (hệ thống tự cập nhật từng giây)
struct SaleCountdownRow: View {
    let name: String
    let date: Date
    let accent: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "cart.fill")
                .foregroundStyle(accent)
            Text(name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text("còn")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
            CountdownText(date: date)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
                .frame(width: 104, alignment: .trailing)
        }
    }
}

struct ClockLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ClockAttributes.self) { context in
            let start = ClockMath.dayStart(offset: context.state.offset)
            let accent = AccentChoice(rawValue: context.state.accent)?.color ?? .orange
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: "clock.fill")
                        .font(.title2)
                        .foregroundStyle(accent)
                    LiveClockText(start: start)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    StopClockButton()
                }
                if let name = context.state.saleName, let date = context.state.saleDate, date > Date() {
                    SaleCountdownRow(name: name, date: date, accent: accent)
                }
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.75))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let start = ClockMath.dayStart(offset: context.state.offset)
            let accent = AccentChoice(rawValue: context.state.accent)?.color ?? .orange
            let size: CGFloat = context.state.bigText ? 52 : 42
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        // Giờ ở giữa, nút ✕ có chỗ riêng bên phải (ô trống cùng cỡ bên trái để giờ nằm chính giữa)
                        HStack(spacing: 8) {
                            Color.clear.frame(width: 38, height: 38)
                            LiveClockText(start: start)
                                .font(.system(size: size, weight: .bold, design: .rounded))
                                .foregroundStyle(accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .frame(maxWidth: .infinity)
                            StopClockButton(size: 38)
                        }
                        if let name = context.state.saleName, let date = context.state.saleDate, date > Date() {
                            SaleCountdownRow(name: name, date: date, accent: accent)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 6)
                }
            } compactLeading: {
                Image(systemName: "clock.fill").foregroundStyle(accent)
            } compactTrailing: {
                LiveClockText(start: start)
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(accent)
                    .frame(width: 66)
            } minimal: {
                Image(systemName: "clock.fill").foregroundStyle(accent)
            }
        }
    }
}

// MARK: - Bấm giờ trên Dynamic Island / màn hình khoá

private func stopwatchText(_ t: TimeInterval) -> String {
    let total = Int(t)
    return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
}

/// Số bấm giờ: đang chạy thì hệ thống tự đếm, đang dừng thì hiện số cố định
struct StopwatchTimeText: View {
    let state: StopwatchAttributes.ContentState
    var body: some View {
        Group {
            if let since = state.runningSince {
                Text(timerInterval: since...since.addingTimeInterval(60 * 60 * 24 * 30), countsDown: false)
            } else {
                Text(stopwatchText(state.pausedElapsed))
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.center)
    }
}

/// Nút tròn trên Live Activity
struct StopwatchRoundButton<Intent: AppIntent>: View {
    let intent: Intent
    let systemImage: String
    var tint: Color = .white
    var size: CGFloat = 38

    var body: some View {
        if #available(iOS 17.0, *) {
            Button(intent: intent) {
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: size, height: size)
                    .background(Circle().fill(tint.opacity(0.2)))
            }
            .buttonStyle(.plain)
        }
    }
}

struct StopwatchControls: View {
    let state: StopwatchAttributes.ContentState
    let accent: Color

    var body: some View {
        if #available(iOS 17.0, *) {
            HStack(spacing: 10) {
                if state.runningSince != nil {
                    StopwatchRoundButton(intent: StopwatchLapIntent(), systemImage: "flag.fill")
                }
                StopwatchRoundButton(intent: StopwatchToggleIntent(),
                                     systemImage: state.runningSince != nil ? "pause.fill" : "play.fill",
                                     tint: accent)
                StopwatchRoundButton(intent: StopwatchResetIntent(), systemImage: "xmark")
            }
        }
    }
}

struct StopwatchLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StopwatchAttributes.self) { context in
            let accent = AccentChoice(rawValue: context.state.accent)?.color ?? .orange
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Label(context.state.runningSince != nil ? "Bấm giờ" : "Tạm dừng",
                          systemImage: "stopwatch.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accent)
                    StopwatchTimeText(state: context.state)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                    if context.state.lapCount > 0 {
                        Text("\(context.state.lapCount) vòng")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                StopwatchControls(state: context.state, accent: accent)
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.75))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let accent = AccentChoice(rawValue: context.state.accent)?.color ?? .orange
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 10) {
                        Image(systemName: "stopwatch.fill")
                            .font(.title3)
                            .foregroundStyle(accent)
                        StopwatchTimeText(state: context.state)
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(context.state.runningSince != nil ? Color.white : Color.white.opacity(0.6))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity)
                        StopwatchControls(state: context.state, accent: accent)
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 6)
                }
            } compactLeading: {
                Image(systemName: context.state.runningSince != nil ? "stopwatch.fill" : "pause.fill")
                    .foregroundStyle(accent)
            } compactTrailing: {
                StopwatchTimeText(state: context.state)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 66)
            } minimal: {
                Image(systemName: "stopwatch.fill").foregroundStyle(accent)
            }
        }
    }
}
