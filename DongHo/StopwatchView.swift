import SwiftUI
import UIKit

/// Giữ trạng thái bấm giờ, đồng bộ với nút bấm trên Dynamic Island
final class StopwatchStore: ObservableObject {
    static let shared = StopwatchStore()

    @Published private(set) var state = StopwatchState.load()

    private init() {
        NotificationCenter.default.addObserver(forName: .stopwatchChanged, object: nil, queue: .main) { [weak self] _ in
            self?.reload()
        }
    }

    func reload() {
        let s = StopwatchState.load()
        if s != state { state = s }
    }

    private func apply(_ change: (inout StopwatchState) -> Void) {
        var s = state
        change(&s)
        state = s
        s.save()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func toggle() { apply { $0.toggle() } }
    func lap() { apply { $0.lap() } }
    func reset() { apply { $0.reset() } }
}

struct StopwatchView: View {
    @ObservedObject private var store = StopwatchStore.shared

    private var state: StopwatchState { store.state }

    var body: some View {
        VStack(spacing: 24) {
            TimelineView(.animation(minimumInterval: 0.03, paused: !state.running)) { context in
                Text(formatDuration(state.elapsed(at: context.date)))
                    .font(.system(size: 64, weight: .light, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                    .glassCard(padding: 24)
            }
            .padding(.horizontal)
            .padding(.top, 40)

            HStack(spacing: 60) {
                CircleButton(title: state.running ? "Vòng" : "Đặt lại", color: .gray) {
                    state.running ? store.lap() : store.reset()
                }
                .disabled(state.isZero)

                CircleButton(title: state.running ? "Dừng" : (state.isZero ? "Bắt đầu" : "Tiếp tục"),
                             color: state.running ? .red : .green) {
                    store.toggle()
                }
            }

            Text("Thoát ra ngoài vẫn chạy và hiện trên Dynamic Island, có nút tạm dừng, vòng và ✕ để đặt lại.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            List {
                ForEach(Array(state.laps.enumerated()), id: \.offset) { i, t in
                    let previous = i + 1 < state.laps.count ? state.laps[i + 1] : 0
                    HStack {
                        Text("Vòng \(state.laps.count - i)")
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
        .onAppear { store.reload() }
    }
}
