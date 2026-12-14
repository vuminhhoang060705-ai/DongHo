import Foundation
import ActivityKit
import AppIntents

// MARK: - Trạng thái bấm giờ (lưu lại, không mất khi thoát app)

extension Notification.Name {
    static let stopwatchChanged = Notification.Name("stopwatchChanged")
}

struct StopwatchState: Codable, Equatable {
    /// Đang chạy từ lúc nào (giờ của máy). nil = đang dừng
    var start: Date? = nil
    /// Thời gian đã cộng dồn trước lần chạy hiện tại
    var accumulated: TimeInterval = 0
    /// Mốc từng vòng (thời gian tổng tại lúc bấm), mới nhất ở đầu
    var laps: [TimeInterval] = []

    var running: Bool { start != nil }
    var isZero: Bool { start == nil && accumulated == 0 }

    func elapsed(at now: Date = Date()) -> TimeInterval {
        accumulated + (start.map { now.timeIntervalSince($0) } ?? 0)
    }

    mutating func toggle(now: Date = Date()) {
        if let s = start {
            accumulated += now.timeIntervalSince(s)
            start = nil
        } else {
            start = now
        }
    }

    mutating func lap(now: Date = Date()) {
        guard running else { return }
        laps.insert(elapsed(at: now), at: 0)
    }

    mutating func reset() { self = StopwatchState() }

    private static let key = "stopwatchState"

    static func load() -> StopwatchState {
        guard let data = UserDefaults.standard.data(forKey: key),
              let s = try? JSONDecoder().decode(StopwatchState.self, from: data) else { return StopwatchState() }
        return s
    }

    /// Lưu, cập nhật Dynamic Island và báo cho màn hình bấm giờ trong app
    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
        StopwatchActivity.sync(self)
        NotificationCenter.default.post(name: .stopwatchChanged, object: nil)
    }
}

// MARK: - Live Activity bấm giờ

struct StopwatchAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// Mốc bắt đầu ảo (đã trừ thời gian cộng dồn) khi đang chạy
        var runningSince: Date?
        /// Thời gian hiển thị khi đang dừng
        var pausedElapsed: Double
        var lapCount: Int
        var accent: String
    }
}

enum StopwatchActivity {
    static func contentState(_ s: StopwatchState) -> StopwatchAttributes.ContentState {
        StopwatchAttributes.ContentState(
            runningSince: s.start.map { $0.addingTimeInterval(-s.accumulated) },
            pausedElapsed: s.accumulated,
            lapCount: s.laps.count,
            accent: UserDefaults.standard.string(forKey: "accent") ?? "orange"
        )
    }

    /// Hiện trên Dynamic Island khi đang bấm giờ (kể cả tạm dừng); tắt khi đặt lại
    static func sync(_ s: StopwatchState) {
        let activities = Activity<StopwatchAttributes>.activities
        if s.isZero {
            for a in activities {
                Task { await a.end(dismissalPolicy: .immediate) }
            }
            return
        }
        let state = contentState(s)
        if activities.isEmpty {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            _ = try? Activity.request(attributes: StopwatchAttributes(), contentState: state, pushType: nil)
        } else {
            for a in activities {
                Task { await a.update(using: state) }
            }
        }
    }
}

// MARK: - Nút bấm trên Dynamic Island / màn hình khoá (iOS 17+)

@available(iOS 17.0, *)
struct StopwatchToggleIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Tạm dừng / tiếp tục bấm giờ"
    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }
    #endif
    init() {}
    func perform() async throws -> some IntentResult {
        var s = StopwatchState.load()
        s.toggle()
        s.save()
        return .result()
    }
}

@available(iOS 17.0, *)
struct StopwatchLapIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Bấm vòng"
    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }
    #endif
    init() {}
    func perform() async throws -> some IntentResult {
        var s = StopwatchState.load()
        s.lap()
        s.save()
        return .result()
    }
}

@available(iOS 17.0, *)
struct StopwatchResetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Đặt lại bấm giờ"
    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }
    #endif
    init() {}
    func perform() async throws -> some IntentResult {
        var s = StopwatchState.load()
        s.reset()
        s.save()
        for a in Activity<StopwatchAttributes>.activities {
            await a.end(nil, dismissalPolicy: .immediate)
        }
        return .result()
    }
}
