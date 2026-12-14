import SwiftUI
import UIKit

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Tự động"
        case .light: return "Sáng"
        case .dark: return "Tối"
        }
    }

    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct SettingsView: View {
    @AppStorage("appearance") private var appearance = Appearance.system.rawValue
    @ObservedObject private var pip = PiPClock.shared
    @ObservedObject private var sync = TimeSync.shared

    @AppStorage("use24h") private var use24h = true
    @AppStorage("accent") private var accent = AccentChoice.orange.rawValue
    @AppStorage("bigIsland") private var bigIsland = false
    @AppStorage("vibrate10") private var vibrate10 = true
    @AppStorage("keepAwake") private var keepAwake = false
    @AppStorage("beep3") private var beep3 = true
    @AppStorage("remind300") private var remind300 = true
    @AppStorage("remind60") private var remind60 = true
    @AppStorage("remind10") private var remind10 = false
    @AppStorage("remind0") private var remind0 = true

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    GlassSection("Giao diện", systemImage: "circle.lefthalf.filled") {
                        Picker("Chế độ", selection: $appearance) {
                            ForEach(Appearance.allCases) { mode in
                                Text(mode.title).tag(mode.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                        Text("“Tự động” đổi theo chế độ Sáng/Tối của iPhone.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    GlassSection("Đồng hồ", systemImage: "clock") {
                        Toggle("Định dạng 24 giờ", isOn: $use24h)
                        Text("Tắt để hiện kiểu 12 giờ (SA/CH) trong app và đồng hồ nổi. Dynamic Island luôn hiện 24 giờ.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Divider()
                        Text("Màu chữ đồng hồ nổi & Dynamic Island")
                        HStack(spacing: 12) {
                            ForEach(AccentChoice.allCases) { choice in
                                Button {
                                    accent = choice.rawValue
                                } label: {
                                    Circle()
                                        .fill(choice.color)
                                        .frame(width: 34, height: 34)
                                        .overlay(Circle().stroke(Color.primary.opacity(0.25), lineWidth: 1))
                                        .overlay(
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 14, weight: .bold))
                                                .foregroundStyle(choice == .white ? Color.black : Color.white)
                                                .opacity(accent == choice.rawValue ? 1 : 0)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(choice.title)
                            }
                        }
                        Divider()
                        Toggle("Chữ lớn trên Dynamic Island", isOn: $bigIsland)
                        Toggle("Hiện mili giây ở đồng hồ nổi", isOn: $pip.showMillis)
                    }

                    GlassSection("Nhắc giờ sale", systemImage: "bell.badge") {
                        Toggle("Trước 5 phút", isOn: $remind300)
                        Toggle("Trước 1 phút", isOn: $remind60)
                        Toggle("Trước 10 giây", isOn: $remind10)
                        Toggle("Đúng giờ mở sale", isOn: $remind0)
                        Divider()
                        Toggle("Rung theo nhịp 10 giây cuối", isOn: $vibrate10)
                        Toggle("Bíp 3 giây cuối", isOn: $beep3)
                        Toggle("Giữ màn hình luôn sáng khi mở app", isOn: $keepAwake)
                        Text("Rung và bíp hoạt động khi app đang mở hoặc đồng hồ nổi đang bật.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    GlassSection("Giờ chuẩn", systemImage: "antenna.radiowaves.left.and.right") {
                        Text(sync.status).font(.subheadline)
                        Button(sync.syncing ? "Đang đồng bộ…" : "Đồng bộ lại") { sync.sync() }
                            .glassButton()
                            .disabled(sync.syncing)
                    }

                    GlassSection("Thông tin", systemImage: "info.circle") {
                        HStack {
                            Text("Phiên bản")
                            Spacer()
                            Text(version).foregroundStyle(.secondary)
                        }
                    }

                    VStack(spacing: 4) {
                        Text("Phát triển bởi")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Vũ Minh Hoàng")
                            .font(.headline)
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 40)
                }
                .padding()
            }
            .background(AppBackground())
            .navigationTitle("Cài đặt")
            .onChange(of: remind300) { _ in SaleStore.shared.reschedule() }
            .onChange(of: remind60) { _ in SaleStore.shared.reschedule() }
            .onChange(of: remind10) { _ in SaleStore.shared.reschedule() }
            .onChange(of: remind0) { _ in SaleStore.shared.reschedule() }
            .onChange(of: accent) { _ in LiveClock.shared.update() }
            .onChange(of: bigIsland) { _ in LiveClock.shared.update() }
            .onChange(of: keepAwake) { on in UIApplication.shared.isIdleTimerDisabled = on }
            .onChange(of: accent) { _ in StopwatchActivity.sync(StopwatchState.load()) }
        }
    }
}
