import SwiftUI
import AudioToolbox
import UserNotifications

/// Đếm ngược tới giờ mở sale theo giờ chuẩn, có mili giây và bíp 3 giây cuối.
struct SaleView: View {
    @ObservedObject private var sync = TimeSync.shared
    @ObservedObject private var pip = PiPClock.shared
    @State private var target = SaleView.next(hour: 12)
    @State private var lastSecond = Int.max

    private let tick = Timer.publish(every: 0.02, on: .main, in: .common).autoconnect()
    private let notificationID = "dongho.sale"

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TimelineView(.animation(minimumInterval: 0.01)) { context in
                    let remain = target.timeIntervalSince(context.date.addingTimeInterval(sync.offset))
                    VStack(spacing: 8) {
                        Text("Đếm ngược tới giờ mở sale")
                            .font(.headline)
                        Text(remain > 0 ? formatDuration(ceil(remain), centis: false) : "ĐÃ MỞ SALE!")
                            .font(.system(size: remain > 0 ? 64 : 44, weight: .bold, design: .rounded).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(remain <= 0 ? Color.green : (remain <= 10 ? Color.red : Color.primary))
                        if remain <= 0 {
                            Text("+" + formatDuration(-remain, centis: false))
                                .font(.title3.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .glassCard(cornerRadius: 36, padding: 24)
                }
                .padding(.top, 8)

                GlassSection("Giờ mở sale", systemImage: "cart") {
                    DatePicker("Thời điểm", selection: $target,
                               displayedComponents: [.date, .hourAndMinute])
                        .environment(\.locale, Locale(identifier: "vi_VN"))
                    HStack(spacing: 8) {
                        ForEach([0, 9, 12, 21], id: \.self) { h in
                            Button(String(format: "%02d:00", h)) { target = SaleView.next(hour: h) }
                                .glassButton()
                        }
                    }
                    .frame(maxWidth: .infinity)
                }

                Button {
                    pip.toggle()
                } label: {
                    Label(pip.isActive ? "Tắt đồng hồ nổi" : "Bật đồng hồ nổi để săn",
                          systemImage: "pip.enter")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .glassButton(prominent: true)

                Text("Bíp ở 3 giây cuối, rung và báo khi tới giờ. Bật đồng hồ nổi rồi mở app mua sắm để vừa canh giờ vừa bấm.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
        .background(AppBackground())
        .onReceive(tick) { _ in checkBeep() }
        .onChange(of: target) { _ in
            lastSecond = Int.max
            scheduleNotification()
        }
        .onAppear {
            UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound]) { _, _ in }
            scheduleNotification()
        }
    }

    private func checkBeep() {
        let remain = target.timeIntervalSince(sync.now)
        let second = Int(ceil(remain))
        guard second != lastSecond else { return }
        let previous = lastSecond
        lastSecond = second
        guard previous != Int.max else { return } // không bíp ngay khi mới mở
        if (1...3).contains(second) {
            AudioServicesPlaySystemSound(1057)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        } else if second == 0 {
            AudioServicesPlayAlertSound(SystemSoundID(1005))
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    private func scheduleNotification() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        let fireIn = target.addingTimeInterval(-sync.offset).timeIntervalSinceNow
        guard fireIn > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Tới giờ sale!"
        content.body = "Vào app mua sắm ngay."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fireIn, repeats: false)
        center.add(UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger))
    }

    static func next(hour: Int) -> Date {
        Calendar.current.nextDate(after: Date(),
                                  matching: DateComponents(hour: hour, minute: 0, second: 0),
                                  matchingPolicy: .nextTime) ?? Date()
    }
}
