import AVFoundation
import ImageIO
import SwiftUI
import UIKit

/// Renders the per-track dynamic background while honoring global light/dark/custom themes:
/// - `autoColor`: airy theme background with a delicate top glow (matches reference screenshot!)
/// - `customColor`: lush tinted gradient using the track's chosen color
/// - `image`: full-bleed blurred artwork / custom background photo
/// - `gif`: smooth frame-by-frame animated GIF
/// - `video`: muted looping AVPlayer Canvas background
struct TrackBackgroundView: View {
    let track: Track
    var dimmed: Bool = true
    @State private var theme = ThemeManager.shared

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)

            ZStack {
                theme.backgroundColor

                switch track.backgroundMode {
                case .autoColor:
                    subtleThemeGlow(hex: track.backgroundColorHex)
                case .customColor:
                    richColorLayer(hex: track.backgroundColorHex)
                case .image:
                    imageLayer(width: w, height: h)
                case .gif:
                    if let url = track.backgroundMediaURL, FileManager.default.fileExists(atPath: url.path) {
                        AnimatedGIFView(url: url)
                            .frame(width: w, height: h)
                            .scaleEffect(CGFloat(max(1.0, track.backgroundScale ?? 1.0)))
                            .offset(
                                x: CGFloat(track.backgroundOffsetX ?? 0) * w,
                                y: CGFloat(track.backgroundOffsetY ?? 0) * h
                            )
                            .frame(width: w, height: h)
                            .clipped()
                            .blur(radius: CGFloat(track.backgroundBlur ?? 0))
                    } else {
                        imageLayer(width: w, height: h)
                    }
                case .video:
                    if let url = track.backgroundMediaURL, FileManager.default.fileExists(atPath: url.path) {
                        LoopingVideoBackgroundView(url: url)
                            .frame(width: w, height: h)
                            .scaleEffect(CGFloat(max(1.0, track.backgroundScale ?? 1.0)))
                            .offset(
                                x: CGFloat(track.backgroundOffsetX ?? 0) * w,
                                y: CGFloat(track.backgroundOffsetY ?? 0) * h
                            )
                            .frame(width: w, height: h)
                            .clipped()
                            .blur(radius: CGFloat(track.backgroundBlur ?? 0))
                    } else {
                        richColorLayer(hex: track.backgroundColorHex)
                    }
                }

                if dimmed && (track.backgroundMode == .image || track.backgroundMode == .gif || track.backgroundMode == .video) {
                    let dim = track.backgroundDim ?? 0.45
                    LinearGradient(
                        colors: [
                            Color.black.opacity(max(0, min(0.95, dim * 0.72))),
                            Color.black.opacity(max(0, min(0.95, dim * 0.90))),
                            Color.black.opacity(max(0, min(0.95, dim * 1.25))),
                            Color.black.opacity(max(0, min(0.98, dim * 1.48)))
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .ignoresSafeArea()
    }

    private func subtleThemeGlow(hex: String) -> some View {
        let tint = Color(hex: hex)
        return ZStack {
            theme.backgroundColor
            RadialGradient(
                colors: [tint.opacity(theme.isDarkBackground ? 0.28 : 0.11), .clear],
                center: .top,
                startRadius: 20,
                endRadius: 380
            )
        }
    }

    private func richColorLayer(hex: String) -> some View {
        let base = Color(hex: hex)
        return ZStack {
            LinearGradient(
                colors: [
                    base.opacity(theme.isDarkBackground ? 0.85 : 0.72),
                    base.opacity(theme.isDarkBackground ? 0.45 : 0.35),
                    base.opacity(theme.isDarkBackground ? 0.92 : 0.85)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [base.opacity(0.45), .clear],
                center: .top,
                startRadius: 40,
                endRadius: 420
            )
            if dimmed {
                let dim = track.backgroundDim ?? (base.luminance > 0.55 ? 0.12 : 0.28)
                Color.black.opacity(max(0, min(0.90, dim)))
            }
        }
    }

    @ViewBuilder
    private func imageLayer(width: CGFloat, height: CGFloat) -> some View {
        let targetURL = track.backgroundMediaURL ?? track.artworkURL
        if let targetURL, let img = UIImage(contentsOfFile: targetURL.path) {
            let blurVal = CGFloat(track.backgroundBlur ?? (track.backgroundMediaURL == nil ? 28 : 4))
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: width, height: height)
                .scaleEffect(CGFloat(max(1.0, track.backgroundScale ?? 1.0)))
                .offset(
                    x: CGFloat(track.backgroundOffsetX ?? 0) * width,
                    y: CGFloat(track.backgroundOffsetY ?? 0) * height
                )
                .frame(width: width, height: height)
                .clipped()
                .blur(radius: blurVal)
                .clipped()
        } else {
            richColorLayer(hex: track.backgroundColorHex)
        }
    }
}

// MARK: - Native Animated GIF View (CGImageSource)
struct AnimatedGIFView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> UIImageView {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.backgroundColor = .clear
        imageView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        imageView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        imageView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        imageView.setContentHuggingPriority(.defaultLow, for: .vertical)
        return imageView
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIImageView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 1, height: proposal.height ?? 1)
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        if context.coordinator.loadedURL == url { return }
        context.coordinator.loadedURL = url
        DispatchQueue.global(qos: .userInitiated).async {
            let animated = Self.decodeGIF(url: url)
            DispatchQueue.main.async {
                uiView.image = animated
                uiView.startAnimating()
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var loadedURL: URL?
    }

    private static func decodeGIF(url: URL) -> UIImage? {
        guard let data = try? Data(contentsOf: url),
              let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return UIImage(contentsOfFile: url.path)
        }
        let count = CGImageSourceGetCount(source)
        guard count > 1 else {
            return UIImage(contentsOfFile: url.path)
        }

        let step = max(1, count / 45)
        var frames: [UIImage] = []
        var duration: Double = 0

        for i in stride(from: 0, to: count, by: step) {
            if let cg = CGImageSourceCreateImageAtIndex(source, i, nil) {
                frames.append(UIImage(cgImage: cg))
                let frameDelay = frameDuration(source: source, index: i) * Double(step)
                duration += max(0.04, frameDelay)
            }
        }
        guard !frames.isEmpty else { return nil }
        return UIImage.animatedImage(with: frames, duration: max(0.5, duration))
    }

    private static func frameDuration(source: CGImageSource, index: Int) -> Double {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let gifProps = props[kCGImagePropertyGIFDictionary] as? [CFString: Any] else {
            return 0.1
        }
        if let unclamped = gifProps[kCGImagePropertyGIFUnclampedDelayTime] as? Double, unclamped > 0 {
            return unclamped
        }
        if let clamped = gifProps[kCGImagePropertyGIFDelayTime] as? Double, clamped > 0 {
            return clamped
        }
        return 0.1
    }
}

// MARK: - Native Muted Looping Video Canvas (Spotify Canvas style)
struct LoopingVideoBackgroundView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PlayerContainerUIView {
        let view = PlayerContainerUIView()
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: PlayerContainerUIView, context: Context) {
        uiView.configure(with: url)
    }

    final class PlayerContainerUIView: UIView {
        private var currentURL: URL?
        private var looper: AVPlayerLooper?
        private var queuePlayer: AVQueuePlayer?
        private let playerLayer = AVPlayerLayer()

        override init(frame: CGRect) {
            super.init(frame: frame)
            playerLayer.videoGravity = .resizeAspectFill
            layer.addSublayer(playerLayer)
        }

        required init?(coder: NSCoder) {
            super.init(coder: coder)
            playerLayer.videoGravity = .resizeAspectFill
            layer.addSublayer(playerLayer)
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            playerLayer.frame = bounds
        }

        func configure(with url: URL) {
            if currentURL == url {
                queuePlayer?.play()
                return
            }
            currentURL = url
            looper?.disableLooping()
            queuePlayer?.pause()

            let item = AVPlayerItem(url: url)
            let player = AVQueuePlayer()
            player.isMuted = true
            player.actionAtItemEnd = .none
            self.looper = AVPlayerLooper(player: player, templateItem: item)
            self.queuePlayer = player
            self.playerLayer.player = player
            player.play()
        }

        deinit {
            looper?.disableLooping()
            queuePlayer?.pause()
        }
    }
}
