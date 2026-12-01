import SwiftUI

@main
struct DongHoApp: App {
    @AppStorage("appearance") private var appearance = Appearance.system.rawValue

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(Appearance(rawValue: appearance)?.scheme)
        }
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            ClockView()
                .tabItem { Label("Đồng hồ", systemImage: "clock") }
            SaleView()
                .tabItem { Label("Săn sale", systemImage: "cart") }
            StopwatchView()
                .tabItem { Label("Bấm giờ", systemImage: "stopwatch") }
            SettingsView()
                .tabItem { Label("Cài đặt", systemImage: "gearshape") }
        }
        .tint(.orange)
        .minimizingTabBar()
    }
}

// MARK: - Dùng chung

enum ClockFormat {
    static func hms(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: d)
        return String(format: "%02d:%02d:%02d", c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }

    static func millis(_ d: Date) -> String {
        let fraction = d.timeIntervalSince1970 - floor(d.timeIntervalSince1970)
        return String(format: "%03d", min(999, Int(fraction * 1000)))
    }

    private static let vi = Locale(identifier: "vi_VN")
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = vi
        f.dateFormat = "EEEE, d MMMM, yyyy"
        return f
    }()

    static func longDate(_ d: Date) -> String {
        dateFormatter.string(from: d).capitalized(with: vi)
    }
}

struct CircleButton: View {
    let title: String
    let color: Color
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 84, height: 84)
                .contentShape(Circle())
                .glassCircle(tint: color)
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

func formatDuration(_ t: TimeInterval, centis: Bool = true) -> String {
    let total = Int(t)
    let h = total / 3600
    let m = (total % 3600) / 60
    let s = total % 60
    let cs = min(99, Int((t - floor(t)) * 100))
    if centis {
        return h > 0
            ? String(format: "%d:%02d:%02d.%02d", h, m, s, cs)
            : String(format: "%02d:%02d.%02d", m, s, cs)
    }
    return h > 0
        ? String(format: "%d:%02d:%02d", h, m, s)
        : String(format: "%02d:%02d", m, s)
}
