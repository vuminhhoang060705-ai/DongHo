import SwiftUI

/// Tab Săn sale: đếm ngược tới sale gần nhất, danh sách giờ sale, mở nhanh app mua sắm.
struct SaleView: View {
    @ObservedObject private var store = SaleStore.shared
    @ObservedObject private var sync = TimeSync.shared
    @ObservedObject private var pip = PiPClock.shared
    @State private var editing: SaleEvent? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    countdownCard
                    quickOpen
                    pipButton
                    listCard
                    Text("Nhắc trước, bíp và rung chỉnh trong Cài đặt. Bật đồng hồ nổi rồi mở app mua sắm để vừa canh giờ vừa bấm.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 24)
                }
                .padding()
            }
            .background(AppBackground())
            .navigationTitle("Săn sale")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editing = SaleEvent(name: "", hour: 12, minute: 0)
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(item: $editing) { event in
                SaleEditor(event: event, isNew: !store.events.contains { $0.id == event.id })
            }
        }
    }

    // MARK: Đếm ngược

    private var countdownCard: some View {
        TimelineView(.animation(minimumInterval: 0.05)) { context in
            let now = context.date.addingTimeInterval(sync.offset)
            let next = store.events.upcoming(at: now, grace: 60)
            VStack(spacing: 8) {
                if let next = next {
                    let remain = next.date.timeIntervalSince(now)
                    Text(next.event.name.contains(next.event.timeText) ? next.event.name : "\(next.event.name) · \(next.event.timeText)")
                        .font(.headline)
                        .lineLimit(1)
                    Text(remain > 0 ? formatDuration(ceil(remain), centis: false) : "ĐÃ MỞ SALE!")
                        .font(.system(size: remain > 0 ? 64 : 44, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(remain <= 0 ? Color.green : (remain <= 10 ? Color.red : Color.primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    if next.event.app != .none {
                        Button {
                            next.event.app.open()
                        } label: {
                            Label("Mở \(next.event.app.title)", systemImage: "arrow.up.forward.app")
                                .padding(.horizontal, 6)
                        }
                        .glassButton(prominent: remain <= 300)
                    }
                } else {
                    Text("Chưa có giờ sale nào đang bật")
                        .font(.headline)
                    Text("Bấm + để thêm")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .glassCard(cornerRadius: 36, padding: 22)
        }
    }

    // MARK: Mở nhanh app

    private var quickOpen: some View {
        GlassSection("Mở nhanh", systemImage: "bolt.fill") {
            HStack(spacing: 10) {
                ForEach([ShopApp.shopee, .lazada, .tiktok]) { app in
                    Button {
                        app.open()
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: app.systemImage)
                                .font(.title3)
                                .foregroundStyle(.white)
                                .frame(width: 46, height: 46)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(app.color))
                            Text(app.title)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var pipButton: some View {
        Button {
            pip.toggle()
        } label: {
            Label(pip.isActive ? "Tắt đồng hồ nổi" : "Bật đồng hồ nổi để săn",
                  systemImage: "pip.enter")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .glassButton(prominent: true)
    }

    // MARK: Danh sách giờ sale

    private var listCard: some View {
        GlassSection("Giờ sale của bạn", systemImage: "list.bullet") {
            if store.events.isEmpty {
                Text("Chưa có mốc nào. Bấm + ở góc trên để thêm.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(store.events) { event in
                HStack(spacing: 12) {
                    Image(systemName: event.app.systemImage)
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(event.app.color))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.name).font(.body.weight(.semibold)).lineLimit(1)
                        Text("\(event.timeText) · \(event.subtitle)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { event.enabled },
                        set: { on in
                            var e = event
                            e.enabled = on
                            store.update(e)
                        }))
                        .labelsHidden()
                }
                .contentShape(Rectangle())
                .onTapGesture { editing = event }
                .contextMenu {
                    Button { editing = event } label: { Label("Sửa", systemImage: "pencil") }
                    Button(role: .destructive) { store.delete(event) } label: { Label("Xoá", systemImage: "trash") }
                }
                if event.id != store.events.last?.id { Divider() }
            }
        }
    }
}

// MARK: - Thêm / sửa giờ sale

struct SaleEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var event: SaleEvent
    let isNew: Bool

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: event.hour, minute: event.minute, second: 0, of: Date()) ?? Date() },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                event.hour = c.hour ?? 0
                event.minute = c.minute ?? 0
            })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Tên") {
                    TextField("Ví dụ: Shopee 12.12", text: $event.name)
                }
                Section("Thời gian") {
                    DatePicker("Giờ mở", selection: time, displayedComponents: .hourAndMinute)
                    Toggle("Lặp lại hằng ngày", isOn: $event.repeatDaily)
                    if !event.repeatDaily {
                        DatePicker("Ngày", selection: $event.day, in: Calendar.current.startOfDay(for: Date())...,
                                   displayedComponents: .date)
                    }
                }
                Section("Mở app khi tới giờ") {
                    Picker("App", selection: $event.app) {
                        ForEach(ShopApp.allCases) { app in
                            Text(app.title).tag(app)
                        }
                    }
                }
                if !isNew {
                    Section {
                        Button("Xoá giờ sale này", role: .destructive) {
                            SaleStore.shared.delete(event)
                            dismiss()
                        }
                    }
                }
            }
            .environment(\.locale, Locale(identifier: "vi_VN"))
            .navigationTitle(isNew ? "Thêm giờ sale" : "Sửa giờ sale")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        var e = event
                        if e.name.trimmingCharacters(in: .whitespaces).isEmpty {
                            e.name = e.app == .none ? "Sale \(e.timeText)" : "\(e.app.title) \(e.timeText)"
                        }
                        e.day = Calendar.current.startOfDay(for: e.day)
                        if isNew { SaleStore.shared.add(e) } else { SaleStore.shared.update(e) }
                        dismiss()
                    }
                }
            }
        }
    }
}
