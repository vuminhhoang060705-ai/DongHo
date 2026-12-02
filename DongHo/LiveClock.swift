import Foundation
import ActivityKit

/// Bật/tắt đồng hồ trên màn hình khoá & Dynamic Island (kèm đếm ngược tới giờ sale).
final class LiveClock: ObservableObject {
    static let shared = LiveClock()

    @Published var running = !Activity<ClockAttributes>.activities.isEmpty
    @Published var errorMessage: String? = nil

    /// Cập nhật trạng thái (vd. khi đã bấm ✕ ở màn hình khoá / Dynamic Island)
    func refresh() {
        running = Activity<ClockAttributes>.activities.contains { $0.activityState == .active }
    }

    func toggle() {
        refresh()
        running ? stop() : start()
    }

    /// Trạng thái gửi cho Live Activity, đọc từ cài đặt và danh sách sale
    func makeState() -> ClockAttributes.ContentState {
        let offset = TimeSync.shared.offset
        let next = SaleStore.shared.upcoming()
        let d = UserDefaults.standard
        return ClockAttributes.ContentState(
            offset: offset,
            saleName: next?.event.name,
            saleDate: next.map { $0.date.addingTimeInterval(-offset) }, // đổi về giờ của máy
            accent: AccentChoice.current.rawValue,
            bigText: d.bool(forKey: "bigIsland")
        )
    }

    func start() {
        errorMessage = nil
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            errorMessage = "Hãy bật “Hoạt động trực tiếp” cho app Đồng Hồ trong Cài đặt."
            return
        }
        do {
            _ = try Activity.request(attributes: ClockAttributes(title: "Giờ chuẩn"),
                                     contentState: makeState(),
                                     pushType: nil)
            running = true
        } catch {
            errorMessage = "Không bật được: \(error.localizedDescription)"
        }
    }

    func update() {
        let activities = Activity<ClockAttributes>.activities
        guard !activities.isEmpty else { return }
        let state = makeState()
        for activity in activities {
            Task { await activity.update(using: state) }
        }
    }

    func stop() {
        for activity in Activity<ClockAttributes>.activities {
            Task { await activity.end(dismissalPolicy: .immediate) }
        }
        running = false
    }
}
