import AVKit
import UIKit
import SwiftUI

/// Đồng hồ nổi trên mọi app, dùng Picture-in-Picture.
/// Mỗi khung hình là ảnh giờ hiện tại, đẩy vào AVSampleBufferDisplayLayer ~30 khung/giây.
final class PiPClock: NSObject, ObservableObject {
    static let shared = PiPClock()

    @Published var isActive = false
    @Published var errorMessage: String? = nil
    @Published var showMillis = false {
        didSet { lock.lock(); renderMillis = showMillis; lock.unlock() }
    }

    let displayLayer = AVSampleBufferDisplayLayer()

    private var controller: AVPictureInPictureController?
    private var timer: DispatchSourceTimer?
    private let renderQueue = DispatchQueue(label: "pip.render", qos: .userInteractive)
    private let lock = NSLock()
    private var renderOffset: TimeInterval = 0
    private var renderMillis = false
    private var renderEvents: [SaleEvent] = []
    private var silentPlayer: AVAudioPlayer?
    private let frameSize = CGSize(width: 800, height: 200)

    func setOffset(_ offset: TimeInterval) {
        lock.lock(); renderOffset = offset; lock.unlock()
    }

    func setEvents(_ events: [SaleEvent]) {
        lock.lock(); renderEvents = events; lock.unlock()
    }

    func setup() {
        guard controller == nil else { return }
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            errorMessage = "Máy này không hỗ trợ hình trong hình (PiP)."
            return
        }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        try? session.setActive(true)

        displayLayer.videoGravity = .resizeAspect
        displayLayer.backgroundColor = UIColor.black.cgColor

        let source = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: displayLayer, playbackDelegate: self)
        let c = AVPictureInPictureController(contentSource: source)
        c.delegate = self
        c.requiresLinearPlayback = true
        c.canStartPictureInPictureAutomaticallyFromInline = false
        controller = c
        startRendering()
    }

    func toggle() {
        errorMessage = nil
        guard let c = controller else {
            errorMessage = errorMessage ?? "Chưa khởi tạo được đồng hồ nổi."
            return
        }
        if c.isPictureInPictureActive {
            c.stopPictureInPicture()
        } else if c.isPictureInPicturePossible {
            c.startPictureInPicture()
        } else {
            errorMessage = "Chưa sẵn sàng, đợi 1–2 giây rồi bấm lại."
        }
    }

    // MARK: Vẽ khung hình

    private func startRendering() {
        let t = DispatchSource.makeTimerSource(queue: renderQueue)
        t.schedule(deadline: .now(), repeating: .milliseconds(33), leeway: .milliseconds(2))
        t.setEventHandler { [weak self] in self?.renderFrame() }
        t.resume()
        timer = t
    }

    private func renderFrame() {
        lock.lock()
        let offset = renderOffset
        let millis = renderMillis
        let events = renderEvents
        lock.unlock()

        let now = Date().addingTimeInterval(offset)
        // Đếm ngược khi còn ≤ 60 phút tới giờ sale (giữ "ĐÃ MỞ" thêm 30 giây)
        var sale: UpcomingSale? = nil
        if let u = events.upcoming(at: now, grace: 30), u.date.timeIntervalSince(now) <= 3600 {
            sale = u
        }
        guard let pixelBuffer = drawFrame(now: now, millis: millis, sale: sale),
              let sample = Self.makeSampleBuffer(pixelBuffer) else { return }
        if displayLayer.status == .failed { displayLayer.flush() }
        displayLayer.enqueue(sample)
    }

    private func drawFrame(now: Date, millis: Bool, sale: UpcomingSale?) -> CVPixelBuffer? {
        let w = Int(frameSize.width), h = Int(frameSize.height)
        let attrs: [String: Any] = [
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        var out: CVPixelBuffer?
        guard CVPixelBufferCreate(kCFAllocatorDefault, w, h, kCVPixelFormatType_32BGRA,
                                  attrs as CFDictionary, &out) == kCVReturnSuccess,
              let pb = out else { return nil }

        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }

        guard let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(pb), width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }

        ctx.setFillColor(UIColor.black.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        // Lật trục để vẽ chữ theo toạ độ UIKit
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)

        UIGraphicsPushContext(ctx)
        let accent = UIColor(AccentChoice.current.color)
        let maxWidth = CGFloat(w) - 40

        // Dòng 1: giờ hiện tại
        var big: CGFloat = sale == nil ? (millis ? 104 : 130) : (millis ? 80 : 96)
        func timeText(_ size: CGFloat) -> NSMutableAttributedString {
            let t = NSMutableAttributedString(
                string: ClockFormat.hms(now),
                attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: size, weight: .bold),
                             .foregroundColor: accent])
            if millis {
                t.append(NSAttributedString(
                    string: "." + ClockFormat.millis(now),
                    attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: size * 0.6, weight: .semibold),
                                 .foregroundColor: UIColor.white.withAlphaComponent(0.7)]))
            }
            return t
        }
        var line1 = timeText(big)
        if line1.size().width > maxWidth {
            big *= maxWidth / line1.size().width
            line1 = timeText(big)
        }

        // Dòng 2: đếm ngược tới giờ sale
        var line2: NSAttributedString? = nil
        if let sale = sale {
            let remain = sale.date.timeIntervalSince(now)
            let text: String
            let color: UIColor
            if remain > 0 {
                text = "\(sale.event.name) · còn \(formatDuration(ceil(remain), centis: false))"
                color = remain <= 10 ? .systemRed : UIColor.white.withAlphaComponent(0.85)
            } else {
                text = "\(sale.event.name) · ĐÃ MỞ!"
                color = .systemGreen
            }
            var size: CGFloat = 50
            var t = NSAttributedString(string: text, attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: size, weight: .semibold),
                .foregroundColor: color])
            if t.size().width > maxWidth {
                size *= maxWidth / t.size().width
                t = NSAttributedString(string: text, attributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: size, weight: .semibold),
                    .foregroundColor: color])
            }
            line2 = t
        }

        let s1 = line1.size()
        let s2 = line2?.size() ?? .zero
        let gap: CGFloat = line2 == nil ? 0 : 4
        var y = (CGFloat(h) - s1.height - s2.height - gap) / 2
        line1.draw(at: CGPoint(x: (CGFloat(w) - s1.width) / 2, y: y))
        if let line2 = line2 {
            y += s1.height + gap
            line2.draw(at: CGPoint(x: (CGFloat(w) - s2.width) / 2, y: y))
        }
        UIGraphicsPopContext()
        return pb
    }

    private static func makeSampleBuffer(_ pb: CVPixelBuffer) -> CMSampleBuffer? {
        var format: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault,
                                                     imageBuffer: pb,
                                                     formatDescriptionOut: &format)
        guard let format = format else { return nil }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 30),
                                        presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
                                        decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault,
                                                 imageBuffer: pb,
                                                 formatDescription: format,
                                                 sampleTiming: &timing,
                                                 sampleBufferOut: &sample)
        if let sample = sample,
           let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true),
           CFArrayGetCount(attachments) > 0 {
            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
            CFDictionarySetValue(dict,
                                 Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
        }
        return sample
    }

    // MARK: Âm thanh im lặng để app tiếp tục chạy nền khi đang nổi

    private func startSilentAudio() {
        guard silentPlayer == nil else { return }
        let player = try? AVAudioPlayer(data: Self.silentWAV())
        player?.numberOfLoops = -1
        player?.volume = 0
        player?.play()
        silentPlayer = player
    }

    private func stopSilentAudio() {
        silentPlayer?.stop()
        silentPlayer = nil
    }

    private static func silentWAV(seconds: Int = 1, rate: Int = 8000) -> Data {
        let dataSize = seconds * rate * 2
        var d = Data()
        func str(_ s: String) { d.append(s.data(using: .ascii)!) }
        func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
        func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
        str("RIFF"); u32(UInt32(36 + dataSize)); str("WAVE")
        str("fmt "); u32(16); u16(1); u16(1); u32(UInt32(rate)); u32(UInt32(rate * 2)); u16(2); u16(16)
        str("data"); u32(UInt32(dataSize))
        d.append(Data(count: dataSize))
        return d
    }
}

extension PiPClock: AVPictureInPictureControllerDelegate {
    func pictureInPictureControllerWillStartPictureInPicture(_ c: AVPictureInPictureController) {
        startSilentAudio()
    }
    func pictureInPictureControllerDidStartPictureInPicture(_ c: AVPictureInPictureController) {
        DispatchQueue.main.async { self.isActive = true }
    }
    func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) {
        stopSilentAudio()
        DispatchQueue.main.async { self.isActive = false }
    }
    func pictureInPictureController(_ c: AVPictureInPictureController,
                                    failedToStartPictureInPictureWithError error: Error) {
        stopSilentAudio()
        DispatchQueue.main.async {
            self.isActive = false
            self.errorMessage = "Không bật được: \(error.localizedDescription)"
        }
    }
    func pictureInPictureController(_ c: AVPictureInPictureController,
                                    restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
        completionHandler(true)
    }
}

extension PiPClock: AVPictureInPictureSampleBufferPlaybackDelegate {
    func pictureInPictureController(_ c: AVPictureInPictureController, setPlaying playing: Bool) {}
    func pictureInPictureControllerTimeRangeForPlayback(_ c: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity) // phát trực tiếp
    }
    func pictureInPictureControllerIsPlaybackPaused(_ c: AVPictureInPictureController) -> Bool { false }
    func pictureInPictureController(_ c: AVPictureInPictureController,
                                    didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}
    func pictureInPictureController(_ c: AVPictureInPictureController,
                                    skipByInterval skipInterval: CMTime,
                                    completion completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}

// MARK: - View chứa layer (bắt buộc phải nằm trên màn hình để PiP khởi động)

struct PiPPreview: UIViewRepresentable {
    func makeUIView(context: Context) -> PiPHostView { PiPHostView() }
    func updateUIView(_ uiView: PiPHostView, context: Context) {}
}

final class PiPHostView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        layer.addSublayer(PiPClock.shared.displayLayer)
        PiPClock.shared.setup()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layoutSubviews() {
        super.layoutSubviews()
        PiPClock.shared.displayLayer.frame = bounds
    }
}
