import SwiftUI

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

                    GlassSection("Đồng hồ nổi", systemImage: "pip") {
                        Toggle("Hiện mili giây", isOn: $pip.showMillis)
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
        }
    }
}
