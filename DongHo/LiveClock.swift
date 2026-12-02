import Foundation
import ActivityKit

/// Bật/tắt đồng hồ trên màn hình khoá & Dynamic Island.
final class LiveClock: ObservableObject {
    static let shared = LiveClock()

    @Published var running = !Activity<ClockAttributes>.activities.isEmpty
    @Published var errorMessage: String? = nil

    /// Cập nhật trạng thái (vd. khi đã bấm Tắt ở màn hình khoá / Dynamic Island)
    func refresh() {
        running = Activity<ClockAttributes>.activities.contains { $0.activityState == .active }
    }

    func toggle(offset: Double) {
        refresh()
        running ? stop() : start(offset: offset)
    }

    func start(offset: Double) {
        errorMessage = nil
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            errorMessage = "Hãy bật “Hoạt động trực tiếp” cho app Đồng Hồ trong Cài đặt."
            return
        }
        do {
            _ = try Activity.request(attributes: ClockAttributes(title: "Giờ chuẩn"),
                                     contentState: ClockAttributes.ContentState(offset: offset),
                                     pushType: nil)
            running = true
        } catch {
            errorMessage = "Không bật được: \(error.localizedDescription)"
        }
    }

    func update(offset: Double) {
        for activity in Activity<ClockAttributes>.activities {
            Task { await activity.update(using: ClockAttributes.ContentState(offset: offset)) }
        }
    }

    func stop() {
        for activity in Activity<ClockAttributes>.activities {
            Task { await activity.end(dismissalPolicy: .immediate) }
        }
        running = false
    }
}
