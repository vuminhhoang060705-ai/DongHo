import SwiftUI

struct StopwatchView: View {
    @State private var startDate: Date? = nil
    @State private var accumulated: TimeInterval = 0
    @State private var laps: [TimeInterval] = []   // mốc thời gian, mới nhất ở đầu

    private var running: Bool { startDate != nil }

    private func elapsed(at now: Date) -> TimeInterval {
        accumulated + (startDate.map { now.timeIntervalSince($0) } ?? 0)
    }

    var body: some View {
        VStack(spacing: 30) {
            TimelineView(.animation(minimumInterval: 0.03, paused: !running)) { context in
                Text(formatDuration(elapsed(at: context.date)))
                    .font(.system(size: 64, weight: .light, design: .rounded).monospacedDigit())
                    .frame(maxWidth: .infinity)
                    .glassCard(padding: 24)
            }
            .padding(.horizontal)
            .padding(.top, 40)

            HStack(spacing: 60) {
                CircleButton(title: running ? "Vòng" : "Đặt lại", color: .gray) {
                    if running {
                        laps.insert(elapsed(at: Date()), at: 0)
                    } else {
                        accumulated = 0
                        laps = []
                    }
                }
                .disabled(!running && accumulated == 0)

                CircleButton(title: running ? "Dừng" : "Bắt đầu",
                             color: running ? .red : .green) {
                    if let s = startDate {
                        accumulated += Date().timeIntervalSince(s)
                        startDate = nil
                    } else {
                        startDate = Date()
                    }
                }
            }

            List {
                ForEach(Array(laps.enumerated()), id: \.offset) { i, t in
                    let previous = i + 1 < laps.count ? laps[i + 1] : 0
                    HStack {
                        Text("Vòng \(laps.count - i)")
                        Spacer()
                        Text(formatDuration(t - previous)).monospacedDigit()
                    }
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .background(AppBackground())
    }
}
