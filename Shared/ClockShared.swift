import Foundation
import ActivityKit
import SwiftUI

/// Dữ liệu cho Live Activity (màn hình khoá + Dynamic Island)
struct ClockAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// Độ lệch (giây) = giờ chuẩn NTP − giờ của máy
        var offset: Double
        /// Giờ sale sắp tới (theo giờ của máy) để đếm ngược
        var saleName: String? = nil
        var saleDate: Date? = nil
        /// Màu chữ (AccentChoice.rawValue) và cỡ chữ lớn
        var accent: String = AccentChoice.orange.rawValue
        var bigText: Bool = false
    }
    var title: String
}

enum ClockMath {
    /// Mốc "nửa đêm" đã bù độ lệch. Đưa vào Text(timerInterval:) thì hệ thống
    /// tự vẽ giờ:phút:giây hiện tại và cập nhật từng giây, không cần app chạy.
    static func dayStart(for date: Date = Date(), offset: TimeInterval = 0) -> Date {
        let corrected = date.addingTimeInterval(offset)
        return Calendar.current.startOfDay(for: corrected).addingTimeInterval(-offset)
    }
}

/// Màu chữ cho đồng hồ nổi & Dynamic Island
enum AccentChoice: String, CaseIterable, Identifiable {
    case orange, white, blue, green, pink

    var id: String { rawValue }

    var title: String {
        switch self {
        case .orange: return "Cam"
        case .white: return "Trắng"
        case .blue: return "Xanh dương"
        case .green: return "Xanh lá"
        case .pink: return "Hồng"
        }
    }

    var color: Color {
        switch self {
        case .orange: return Color(red: 1.0, green: 0.62, blue: 0.04)
        case .white: return .white
        case .blue: return Color(red: 0.35, green: 0.68, blue: 1.0)
        case .green: return Color(red: 0.30, green: 0.86, blue: 0.45)
        case .pink: return Color(red: 1.0, green: 0.45, blue: 0.70)
        }
    }

    static var current: AccentChoice {
        AccentChoice(rawValue: UserDefaults.standard.string(forKey: "accent") ?? "") ?? .orange
    }
}
