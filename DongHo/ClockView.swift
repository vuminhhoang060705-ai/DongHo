import SwiftUI
import UIKit

struct ClockView: View {
    @ObservedObject private var sync = TimeSync.shared
    @ObservedObject private var pip = PiPClock.shared
    @ObservedObject private var live = LiveClock.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                    let now = context.date.addingTimeInterval(sync.offset)
                    VStack(spacing: 14) {
                        AnalogClock(date: now)
                            .frame(width: 210, height: 210)
                        Text(ClockFormat.hms(now))
                            .font(.system(size: 64, weight: .semibold, design: .rounded).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(ClockFormat.longDate(now))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .glassCard(cornerRadius: 36, padding: 22)
                }
                .padding(.top, 8)

                GlassSection("Giờ chuẩn (NTP)", systemImage: "antenna.radiowaves.left.and.right") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(sync.status).font(.subheadline.weight(.semibold))
                            if let rt = sync.roundTrip {
                                Text(String(format: "Độ trễ mạng: %.0f ms", rt * 1000))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button(sync.syncing ? "…" : "Đồng bộ") { sync.sync() }
                            .glassButton(prominent: true)
                            .disabled(sync.syncing)
                    }
                    if sync.lastSync != nil && abs(sync.offset) > 0.5 {
                        Label("Giờ máy lệch \(String(format: "%.1f", abs(sync.offset))) giây so với giờ chuẩn. App đã tự bù, nhưng nên bật Cài đặt → Cài đặt chung → Ngày & Giờ → Đặt tự động.",
                              systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                GlassSection("Đồng hồ nổi", systemImage: "pip") {
                    PiPPreview()
                        .frame(height: 88)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    Button {
                        pip.toggle()
                    } label: {
                        Label(pip.isActive ? "Tắt đồng hồ nổi" : "Bật đồng hồ nổi",
                              systemImage: "pip.enter")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .glassButton(prominent: true)
                    if let e = pip.errorMessage {
                        Text(e).font(.caption).foregroundStyle(.red)
                    }
                    Text("Nổi trên mọi app (Shopee, Lazada, TikTok…). Kéo để di chuyển, chụm/kéo hai ngón để đổi cỡ, vuốt vào cạnh để ẩn tạm.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                GlassSection("Màn hình khoá", systemImage: "lock.iphone") {
                    Button {
                        live.toggle()
                    } label: {
                        Label(live.running ? "Tắt trên màn hình khoá" : "Hiện trên màn hình khoá & Dynamic Island",
                              systemImage: "lock.iphone")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .glassButton()
                    if let e = live.errorMessage {
                        Text(e).font(.caption).foregroundStyle(.red)
                    }
                }

                GlassSection("Widget màn hình chính", systemImage: "square.grid.2x2") {
                    Text("Giữ tay trên màn hình chính → bấm + → tìm “Đồng Hồ” → chọn widget. Có cả widget cho màn hình khoá. Widget chạy từng giây theo giờ của máy.")
                        .font(.caption)
                }
            }
            .padding()
        }
        .background(AppBackground())
        .onAppear {
            sync.syncIfStale()
            live.refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            live.refresh()
        }
    }
}

struct AnalogClock: View {
    let date: Date

    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)

            ctx.fill(
                Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                with: .color(Color(uiColor: .secondarySystemBackground))
            )

            for i in 0..<60 {
                let a = Double(i) / 60 * 2 * .pi
                let isHour = i % 5 == 0
                var p = Path()
                p.move(to: point(c, r * (isHour ? 0.82 : 0.88), a))
                p.addLine(to: point(c, r * 0.94, a))
                ctx.stroke(p, with: .color(isHour ? .primary : .secondary),
                           lineWidth: isHour ? 3 : 1)
            }

            for h in 1...12 {
                let a = Double(h) / 12 * 2 * .pi
                ctx.draw(
                    Text("\(h)").font(.system(size: r * 0.14, weight: .semibold, design: .rounded)),
                    at: point(c, r * 0.68, a)
                )
            }

            let comps = Calendar.current.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
            let sec = Double(comps.second ?? 0) + Double(comps.nanosecond ?? 0) / 1e9
            let minute = Double(comps.minute ?? 0) + sec / 60
            let hour = Double((comps.hour ?? 0) % 12) + minute / 60

            hand(ctx, c, r * 0.50, hour / 12, 6, .primary)
            hand(ctx, c, r * 0.75, minute / 60, 4, .primary)
            hand(ctx, c, r * 0.86, sec / 60, 1.5, .orange)

            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)),
                     with: .color(.orange))
        }
    }

    private func point(_ c: CGPoint, _ len: CGFloat, _ angle: Double) -> CGPoint {
        CGPoint(x: c.x + len * CGFloat(sin(angle)), y: c.y - len * CGFloat(cos(angle)))
    }

    private func hand(_ ctx: GraphicsContext, _ c: CGPoint, _ len: CGFloat,
                      _ fraction: Double, _ width: CGFloat, _ color: Color) {
        var p = Path()
        p.move(to: c)
        p.addLine(to: point(c, len, fraction * 2 * .pi))
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}
