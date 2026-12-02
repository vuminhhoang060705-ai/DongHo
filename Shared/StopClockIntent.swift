import AppIntents
import ActivityKit

/// Tắt đồng hồ trên màn hình khoá & Dynamic Island ngay từ nút bấm (iOS 17+)
@available(iOS 17.0, *)
struct StopClockIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Tắt đồng hồ"
    static var description = IntentDescription("Tắt đồng hồ trên màn hình khoá và Dynamic Island.")

    init() {}

    func perform() async throws -> some IntentResult {
        for activity in Activity<ClockAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        return .result()
    }
}
