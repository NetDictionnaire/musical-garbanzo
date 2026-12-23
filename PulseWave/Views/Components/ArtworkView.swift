import SwiftUI
import UIKit

struct ArtworkView: View {
    let track: Track
    var size: CGFloat = 52
    var cornerRadius: CGFloat = 12

    var body: some View {
        let scale = CGFloat(max(1.0, track.artworkScale ?? 1.0))
        let ox = CGFloat(track.artworkOffsetX ?? 0) * size
        let oy = CGFloat(track.artworkOffsetY ?? 0) * size

        Group {
            if let url = track.artworkURL,
               FileManager.default.fileExists(atPath: url.path),
               let img = UIImage(contentsOfFile: url.path) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .scaleEffect(scale)
                    .offset(x: ox, y: oy)
            } else {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(hex: track.backgroundColorHex),
                            Color(hex: track.backgroundColorHex).opacity(0.55),
                            Color(hex: "#151822")
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "waveform")
                        .font(.system(size: max(14, size * 0.34), weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.7)
        )
    }
}
