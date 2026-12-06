import WidgetKit
import SwiftUI
import ActivityKit

@main
struct DongHoWidgetBundle: WidgetBundle {
    var body: some Widget {
        ClockWidget()
        ClockLiveActivity()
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

/// Đếm ngược luôn đủ giờ:phút:giây (00:00:01)
struct CountdownText: View {
    let date: Date
    var body: some View {
        if #available(iOS 18.0, *) {
            // Chuỗi mẫu ẩn giữ độ rộng; cắt bỏ dấu "−" ở đầu nếu hệ thống thêm vào
            Text("00:00:00")
                .monospacedDigit()
                .hidden()
                .overlay(alignment: .trailing) {
                    Text(TimeDataSource<Date>.durationOffset(to: date),
                         format: .time(pattern: .hourMinuteSecond(padHourToLength: 2)))
                        .monospacedDigit()
                        .fixedSize()
                }
                .clipped()
        } else {
            Text(timerInterval: Date()...date, countsDown: true)
                .monospacedDigit()
        }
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
                        // Giờ và nút ✕ cùng một hàng, căn giữa theo chiều dọc
                        ZStack(alignment: .trailing) {
                            LiveClockText(start: start)
                                .font(.system(size: size, weight: .bold, design: .rounded))
                                .foregroundStyle(accent)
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
