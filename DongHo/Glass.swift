import SwiftUI

// Liquid Glass (iOS 26+). Máy cũ hơn dùng kính mờ (material) thay thế.
// `#if compiler(>=6.2)` để vẫn build được khi máy build chỉ có Xcode cũ.

let cardRadius: CGFloat = 28

extension View {
    /// Thẻ kính bo tròn liên tục (continuous) kiểu iOS mới
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = cardRadius, padding: CGFloat = 16) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.padding(padding).glassEffect(.regular, in: shape)
        } else {
            self.padding(padding).background(.ultraThinMaterial, in: shape)
        }
        #else
        self.padding(padding).background(.ultraThinMaterial, in: shape)
        #endif
    }

    /// Nút kính. prominent = nút chính, tô màu nhấn
    @ViewBuilder
    func glassButton(prominent: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent)
            } else {
                self.buttonStyle(.glass)
            }
        } else {
            self.legacyButton(prominent: prominent)
        }
        #else
        self.legacyButton(prominent: prominent)
        #endif
    }

    @ViewBuilder
    private func legacyButton(prominent: Bool) -> some View {
        if prominent {
            self.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        } else {
            self.buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
    }

    /// Thanh tab thu nhỏ khi cuộn xuống (iOS 26+)
    @ViewBuilder
    func minimizingTabBar() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// Nền kính tròn có màu cho nút tròn
    @ViewBuilder
    func glassCircle(tint: Color) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(tint.opacity(0.35)).interactive(), in: Circle())
        } else {
            self.background(Circle().fill(tint.opacity(0.2)))
        }
        #else
        self.background(Circle().fill(tint.opacity(0.2)))
        #endif
    }
}

/// Khối nội dung có tiêu đề, nền kính
struct GlassSection<Content: View>: View {
    let title: String
    let systemImage: String
    let content: Content

    init(_ title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}

/// Nền gradient nhẹ để hiệu ứng kính hiện rõ
struct AppBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LinearGradient(
            colors: scheme == .dark
                ? [Color(red: 0.16, green: 0.09, blue: 0.02), Color(red: 0.05, green: 0.05, blue: 0.12)]
                : [Color(red: 1.0, green: 0.93, blue: 0.84), Color(red: 0.90, green: 0.92, blue: 1.0)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}
