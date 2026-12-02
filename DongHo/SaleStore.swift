import Foundation
import SwiftUI
import UIKit
import UserNotifications
import AudioToolbox

// MARK: - App mua sắm

enum ShopApp: String, Codable, CaseIterable, Identifiable {
    case none, shopee, lazada, tiktok

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "Không"
        case .shopee: return "Shopee"
        case .lazada: return "Lazada"
        case .tiktok: return "TikTok Shop"
        }
    }

    var color: Color {
        switch self {
        case .none: return .gray
        case .shopee: return Color(red: 0.93, green: 0.30, blue: 0.18)
        case .lazada: return Color(red: 0.06, green: 0.15, blue: 0.55)
        case .tiktok: return Color(red: 0.0, green: 0.0, blue: 0.0)
        }
    }

    var systemImage: String {
        switch self {
        case .none: return "bag"
        case .shopee: return "bag.fill"
        case .lazada: return "heart.fill"
        case .tiktok: return "music.note"
        }
    }

    private var appURL: URL? {
        switch self {
        case .none: return nil
        case .shopee: return URL(string: "shopeevn://")
        case .lazada: return URL(string: "lazada://")
        case .tiktok: return URL(string: "snssdk1233://")
        }
    }

    private var webURL: URL? {
        switch self {
        case .none: return nil
        case .shopee: return URL(string: "https://shopee.vn")
        case .lazada: return URL(string: "https://www.lazada.vn")
        case .tiktok: return URL(string: "https://www.tiktok.com")
        }
    }

    /// Mở app; nếu máy chưa cài thì mở trang web
    func open() {
        guard let app = appURL else { return }
        UIApplication.shared.open(app, options: [:]) { ok in
            if !ok, let web = webURL { UIApplication.shared.open(web) }
        }
    }
}

// MARK: - Một mốc giờ sale

struct SaleEvent: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var hour: Int
    var minute: Int
    var repeatDaily: Bool = true
    /// Ngày diễn ra (chỉ dùng khi không lặp lại)
    var day: Date = Calendar.current.startOfDay(for: Date())
    var enabled: Bool = true
    var app: ShopApp = .none

    var timeText: String { String(format: "%02d:%02d", hour, minute) }

    var oneTimeDate: Date? {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: day)
    }

    /// Lần mở sale kế tiếp sau thời điểm t
    func nextOccurrence(after t: Date) -> Date? {
        if repeatDaily {
            return Calendar.current.nextDate(after: t,
                                             matching: DateComponents(hour: hour, minute: minute, second: 0),
                                             matchingPolicy: .nextTime)
        }
        guard let d = oneTimeDate, d > t else { return nil }
        return d
    }

    var subtitle: String {
        if repeatDaily { return "Hằng ngày" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.dateFormat = "EEEE, d/M"
        return f.string(from: day).capitalized(with: Locale(identifier: "vi_VN"))
    }
}

struct UpcomingSale {
    let event: SaleEvent
    let date: Date
}

extension Array where Element == SaleEvent {
    /// Sale gần nhất (tính cả sale vừa mở trong `grace` giây trước)
    func upcoming(at now: Date, grace: TimeInterval = 0) -> UpcomingSale? {
        var best: UpcomingSale? = nil
        for e in self where e.enabled {
            guard let d = e.nextOccurrence(after: now.addingTimeInterval(-grace)) else { continue }
            if best == nil || d < best!.date { best = UpcomingSale(event: e, date: d) }
        }
        return best
    }
}

// MARK: - Kho lưu danh sách sale, nhắc giờ, bíp/rung

final class SaleStore: ObservableObject {
    static let shared = SaleStore()

    @Published var events: [SaleEvent] = [] {
        didSet {
            save()
            reschedule()
            PiPClock.shared.setEvents(events)
            LiveClock.shared.update()
        }
    }

    private let key = "saleEvents"
    private var timer: Timer?
    private var lastSecond = Int.max
    private var lastTarget: Date?

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([SaleEvent].self, from: data) {
            events = saved
        } else {
            events = [
                SaleEvent(name: "Shopee 0h", hour: 0, minute: 0, app: .shopee),
                SaleEvent(name: "Shopee 12h", hour: 12, minute: 0, app: .shopee),
                SaleEvent(name: "TikTok Shop 21h", hour: 21, minute: 0, enabled: false, app: .tiktok)
            ]
        }
        PiPClock.shared.setEvents(events)
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func upcoming(grace: TimeInterval = 0) -> UpcomingSale? {
        events.upcoming(at: TimeSync.shared.now, grace: grace)
    }

    func add(_ e: SaleEvent) { events.append(e) }

    func update(_ e: SaleEvent) {
        if let i = events.firstIndex(where: { $0.id == e.id }) { events[i] = e }
    }

    func delete(_ e: SaleEvent) { events.removeAll { $0.id == e.id } }

    private func save() {
        if let data = try? JSONEncoder().encode(events) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    // MARK: Bíp 3 giây cuối, rung 10 giây cuối

    private func tick() {
        let now = TimeSync.shared.now
        guard let next = events.upcoming(at: now, grace: 1) else {
            lastSecond = .max
            return
        }
        if next.date != lastTarget {
            // Sang mốc sale mới: cập nhật Dynamic Island
            lastTarget = next.date
            lastSecond = .max
            LiveClock.shared.update()
        }
        let second = Int(ceil(next.date.timeIntervalSince(now)))
        guard second != lastSecond else { return }
        let previous = lastSecond
        lastSecond = second
        guard previous != .max else { return }

        let d = UserDefaults.standard
        let vibrate = d.object(forKey: "vibrate10") as? Bool ?? true
        let beep = d.object(forKey: "beep3") as? Bool ?? true

        if (1...10).contains(second) && vibrate {
            if UIApplication.shared.applicationState == .active {
                UIImpactFeedbackGenerator(style: second <= 3 ? .heavy : .medium).impactOccurred()
            } else {
                AudioServicesPlaySystemSound(1519)
            }
        }
        if (1...3).contains(second) && beep {
            AudioServicesPlaySystemSound(1057)
        }
        if second == 0 {
            AudioServicesPlayAlertSound(SystemSoundID(1005))
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
    }

    // MARK: Thông báo nhắc trước

    static let reminderOptions: [(key: String, seconds: Int, label: String, defaultOn: Bool)] = [
        ("remind300", 300, "5 phút", true),
        ("remind60", 60, "1 phút", true),
        ("remind10", 10, "10 giây", false),
        ("remind0", 0, "Đúng giờ", true)
    ]

    func reschedule() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        let cal = Calendar.current
        let d = UserDefaults.standard
        let offsets = Self.reminderOptions.filter { d.object(forKey: $0.key) as? Bool ?? $0.defaultOn }

        for e in events where e.enabled {
            for opt in offsets {
                let content = UNMutableNotificationContent()
                if opt.seconds == 0 {
                    content.title = "🔥 \(e.name) mở sale!"
                    content.body = e.app == .none ? "Vào app mua sắm ngay." : "Vào \(e.app.title) ngay."
                } else {
                    content.title = "\(e.name) mở sau \(opt.label)"
                    content.body = "Mở lúc \(e.timeText). Chuẩn bị giỏ hàng nhé!"
                }
                content.sound = .default

                let trigger: UNCalendarNotificationTrigger
                if e.repeatDaily {
                    guard let base = cal.date(bySettingHour: e.hour, minute: e.minute, second: 0, of: Date()) else { continue }
                    let fire = base.addingTimeInterval(-Double(opt.seconds))
                    trigger = UNCalendarNotificationTrigger(
                        dateMatching: cal.dateComponents([.hour, .minute, .second], from: fire), repeats: true)
                } else {
                    guard let at = e.oneTimeDate?.addingTimeInterval(-Double(opt.seconds)), at > Date() else { continue }
                    trigger = UNCalendarNotificationTrigger(
                        dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: at),
                        repeats: false)
                }
                center.add(UNNotificationRequest(identifier: "sale.\(e.id.uuidString).\(opt.seconds)",
                                                 content: content, trigger: trigger))
            }
        }
    }
}

/// Cho thông báo hiện cả khi đang mở app
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}
