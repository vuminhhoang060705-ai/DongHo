import Foundation
import Network

/// Đồng bộ giờ chuẩn qua NTP, tính độ lệch so với giờ của máy.
final class TimeSync: ObservableObject {
    static let shared = TimeSync()

    @Published var offset: TimeInterval = 0
    @Published var roundTrip: TimeInterval? = nil
    @Published var lastSync: Date? = nil
    @Published var status = "Chưa đồng bộ"
    @Published var syncing = false

    /// Giờ chuẩn hiện tại
    var now: Date { Date().addingTimeInterval(offset) }

    /// Tự đồng bộ khi mở app nếu lần trước đã quá 10 phút
    func syncIfStale() {
        if let last = lastSync, Date().timeIntervalSince(last) < 600 { return }
        sync()
    }

    func sync() {
        guard !syncing else { return }
        syncing = true
        status = "Đang đồng bộ…"
        Task {
            var best: (offset: Double, delay: Double)? = nil
            for server in ["time.apple.com", "time.google.com", "pool.ntp.org"] {
                for _ in 0..<3 {
                    if let r = try? await SNTP.query(host: server) {
                        if best == nil || r.delay < best!.delay { best = r }
                    }
                }
            }
            let result = best
            await MainActor.run {
                self.syncing = false
                if let b = result {
                    self.offset = b.offset
                    self.roundTrip = b.delay
                    self.lastSync = Date()
                    self.status = String(format: "Đã đồng bộ · máy lệch %+.3f giây", -b.offset)
                    PiPClock.shared.setOffset(b.offset)
                    LiveClock.shared.update()
                } else {
                    self.status = "Không đồng bộ được (kiểm tra mạng)"
                }
            }
        }
    }
}

enum SNTP {
    /// Gửi 1 gói SNTP, trả về độ lệch và độ trễ mạng (giây).
    static func query(host: String, timeout: TimeInterval = 2) async throws -> (offset: Double, delay: Double) {
        try await withCheckedThrowingContinuation { continuation in
            let queue = DispatchQueue(label: "sntp.\(host)")
            let conn = NWConnection(host: NWEndpoint.Host(host), port: 123, using: .udp)
            var finished = false
            var t0 = 0.0

            func finish(_ result: Result<(offset: Double, delay: Double), Error>) {
                if finished { return }
                finished = true
                conn.cancel()
                continuation.resume(with: result)
            }

            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    var packet = [UInt8](repeating: 0, count: 48)
                    packet[0] = 0x1B // LI=0, VN=3, Mode=3 (client)
                    t0 = Date().timeIntervalSince1970
                    conn.send(content: Data(packet), completion: .contentProcessed { error in
                        if let error = error { finish(.failure(error)) }
                    })
                    conn.receiveMessage { data, _, _, error in
                        let t3 = Date().timeIntervalSince1970
                        guard let data = data, data.count >= 48 else {
                            finish(.failure(error ?? URLError(.badServerResponse)))
                            return
                        }
                        let t1 = ntpTime(data, at: 32) // server nhận
                        let t2 = ntpTime(data, at: 40) // server gửi
                        let offset = ((t1 - t0) + (t2 - t3)) / 2
                        let delay = (t3 - t0) - (t2 - t1)
                        finish(.success((offset: offset, delay: delay)))
                    }
                case .failed(let error):
                    finish(.failure(error))
                default:
                    break
                }
            }
            conn.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) {
                finish(.failure(URLError(.timedOut)))
            }
        }
    }

    private static func ntpTime(_ data: Data, at i: Int) -> Double {
        let b = [UInt8](data)
        var sec: UInt32 = 0
        var frac: UInt32 = 0
        for k in 0..<4 {
            sec = (sec << 8) | UInt32(b[i + k])
            frac = (frac << 8) | UInt32(b[i + 4 + k])
        }
        return Double(sec) - 2_208_988_800 + Double(frac) / 4_294_967_296
    }
}
