import AVFoundation
import ImageIO
import SwiftUI
import UIKit

/// Renders the per-track Spotify-style dynamic background:
/// - `autoColor` / `customColor`: lush multi-stop dark gradient
/// - `image`: blurred artwork / custom background photo
/// - `gif`: smooth frame-by-frame animated GIF
/// - `video`: muted looping AVPlayer Canvas background
struct TrackBackgroundView: View {
    let track: Track
    var dimmed: Bool = true

    var body: some View {
        ZStack {
            AppTheme.background

            switch track.backgroundMode {
            case .autoColor, .customColor:
                gradientLayer(hex: track.backgroundColorHex)
            case .image:
                imageLayer
            case .gif:
                if let url = track.backgroundMediaURL, FileManager.default.fileExists(atPath: url.path) {
                    AnimatedGIFView(url: url)
                        .scaledToFill()
                        .clipped()
                } else {
                    imageLayer
                }
            case .video:
                if let url = track.backgroundMediaURL, FileManager.default.fileExists(atPath: url.path) {
                    LoopingVideoBackgroundView(url: url)
                } else {
                    gradientLayer(hex: track.backgroundColorHex)
                }
            }

            if dimmed {
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.32),
                        Color.black.opacity(0.45),
                        Color.black.opacity(0.82),
                        AppTheme.background.opacity(0.96)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
    }

    private func gradientLayer(hex: String) -> some View {
        let base = Color(hex: hex)
        return ZStack {
            LinearGradient(
                colors: [
                    base.opacity(0.75),
                    base.opacity(0.32),
                    AppTheme.background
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
        }
    }

    @ViewBuilder
    private var imageLayer: some View {
        let targetURL = track.backgroundMediaURL ?? track.artworkURL
        if let targetURL, let img = UIImage(contentsOfFile: targetURL.path) {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
                .blur(radius: track.backgroundMediaURL == nil ? 28 : 4)
                .clipped()
        } else {
            gradientLayer(hex: track.backgroundColorHex)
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
        return imageView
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

        // Cap frames to keep memory lean on iPhone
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
