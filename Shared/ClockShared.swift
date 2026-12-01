import Foundation
import ActivityKit

/// Dữ liệu cho Live Activity (màn hình khoá + Dynamic Island)
struct ClockAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// Độ lệch (giây) = giờ chuẩn NTP − giờ của máy
        var offset: Double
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
