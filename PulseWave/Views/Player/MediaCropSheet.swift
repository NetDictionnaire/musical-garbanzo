import SwiftData
import SwiftUI
import UIKit

enum CropTarget {
    case artwork
    case background
}

struct MediaCropSheet: View {
    @Bindable var track: Track
    let target: CropTarget

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var theme = ThemeManager.shared

    @State private var scale: Double = 1.0
    @State private var offsetX: Double = 0.0
    @State private var offsetY: Double = 0.0
    @State private var dragStartX: Double = 0.0
    @State private var dragStartY: Double = 0.0
    @State private var pinchStartScale: Double = 1.0
    @State private var previewCircle: Bool = true

    private var cropWidth: CGFloat {
        target == .artwork ? 260 : 210
    }

    private var cropHeight: CGFloat {
        target == .artwork ? 260 : 410
    }

    private var maxNormalizedOffset: Double {
        max(0.0, (scale - 1.0) * 0.52 + 0.08)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Text("Pince pour zoomer et glisse avec un doigt pour recadrer.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)

                    // Interactive masked preview frame
                    ZStack {
                        cropMediaContent
                            .frame(width: cropWidth, height: cropHeight)
                            .scaleEffect(scale)
                            .offset(
                                x: CGFloat(offsetX) * cropWidth,
                                y: CGFloat(offsetY) * cropHeight
                            )
                            .frame(width: cropWidth, height: cropHeight)
                            .clipShape(
                                RoundedRectangle(
                                    cornerRadius: target == .artwork && previewCircle ? cropWidth / 2 : 26,
                                    style: .continuous
                                )
                            )
                            .overlay(
                                RoundedRectangle(
                                    cornerRadius: target == .artwork && previewCircle ? cropWidth / 2 : 26,
                                    style: .continuous
                                )
                                .strokeBorder(AppTheme.accent, lineWidth: 2.5)
                            )
                            .shadow(color: Color.black.opacity(0.22), radius: 14, y: 6)
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture()
                                    .onChanged { value in
                                        let nx = dragStartX + Double(value.translation.width / cropWidth)
                                        let ny = dragStartY + Double(value.translation.height / cropHeight)
                                        let limit = maxNormalizedOffset
                                        offsetX = max(-limit, min(limit, nx))
                                        offsetY = max(-limit, min(limit, ny))
                                    }
                                    .onEnded { _ in
                                        dragStartX = offsetX
                                        dragStartY = offsetY
                                    }
                            )
                            .simultaneousGesture(
                                MagnificationGesture()
                                    .onChanged { value in
                                        let next = max(1.0, min(3.5, pinchStartScale * Double(value)))
                                        scale = next
                                        let limit = maxNormalizedOffset
                                        offsetX = max(-limit, min(limit, offsetX))
                                        offsetY = max(-limit, min(limit, offsetY))
                                    }
                                    .onEnded { _ in
                                        pinchStartScale = scale
                                        dragStartX = offsetX
                                        dragStartY = offsetY
                                    }
                            )
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)

                    if target == .artwork {
                        Picker("Aperçu", selection: $previewCircle) {
                            Text("Rond").tag(true)
                            Text("Arrondi").tag(false)
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal, 12)
                    }

                    // One-handed zoom slider + Reset
                    VStack(spacing: 12) {
                        HStack {
                            Text("Zoom")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Text(String(format: "%.2fx", scale))
                                .font(.caption.monospacedDigit().weight(.bold))
                                .foregroundStyle(AppTheme.accent)
                        }

                        Slider(value: $scale, in: 1.0...3.5)
                            .tint(AppTheme.accent)
                            .onChange(of: scale) { _, _ in
                                pinchStartScale = scale
                                let limit = maxNormalizedOffset
                                offsetX = max(-limit, min(limit, offsetX))
                                offsetY = max(-limit, min(limit, offsetY))
                                dragStartX = offsetX
                                dragStartY = offsetY
                            }

                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                scale = 1.0
                                pinchStartScale = 1.0
                                offsetX = 0
                                offsetY = 0
                                dragStartX = 0
                                dragStartY = 0
                            }
                            HapticManager.selection()
                        } label: {
                            Label("Réinitialiser le cadrage (1x)", systemImage: "arrow.counterclockwise")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                    .pulseCard(elevated: true)
                }
                .padding(16)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(target == .artwork ? "Recadrer la pochette" : "Recadrer le fond")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Appliquer") {
                        saveCrop()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear {
                if target == .artwork {
                    scale = max(1.0, track.artworkScale ?? 1.0)
                    offsetX = track.artworkOffsetX ?? 0
                    offsetY = track.artworkOffsetY ?? 0
                    previewCircle = EffectiveVisualizerConfig.resolve(for: track).shape == .circle
                } else {
                    scale = max(1.0, track.backgroundScale ?? 1.0)
                    offsetX = track.backgroundOffsetX ?? 0
                    offsetY = track.backgroundOffsetY ?? 0
                }
                pinchStartScale = scale
                dragStartX = offsetX
                dragStartY = offsetY
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    @ViewBuilder
    private var cropMediaContent: some View {
        if target == .artwork {
            if let url = track.artworkURL, let img = UIImage(contentsOfFile: url.path) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().fill(Color(hex: track.backgroundColorHex))
            }
        } else {
            switch track.backgroundMode {
            case .gif:
                if let url = track.backgroundMediaURL, FileManager.default.fileExists(atPath: url.path) {
                    AnimatedGIFView(url: url)
                } else {
                    fallbackBackgroundImage
                }
            case .video:
                if let url = track.backgroundMediaURL, FileManager.default.fileExists(atPath: url.path) {
                    LoopingVideoBackgroundView(url: url)
                } else {
                    fallbackBackgroundImage
                }
            default:
                fallbackBackgroundImage
            }
        }
    }

    @ViewBuilder
    private var fallbackBackgroundImage: some View {
        if let url = track.backgroundMediaURL ?? track.artworkURL,
           let img = UIImage(contentsOfFile: url.path) {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
        } else {
            Rectangle().fill(Color(hex: track.backgroundColorHex))
        }
    }

    private func saveCrop() {
        let isDefault = scale <= 1.01 && abs(offsetX) <= 0.005 && abs(offsetY) <= 0.005
        if target == .artwork {
            track.artworkScale = isDefault ? nil : scale
            track.artworkOffsetX = isDefault ? nil : offsetX
            track.artworkOffsetY = isDefault ? nil : offsetY
        } else {
            track.backgroundScale = isDefault ? nil : scale
            track.backgroundOffsetX = isDefault ? nil : offsetX
            track.backgroundOffsetY = isDefault ? nil : offsetY
        }
        try? context.save()
        PulseWaveBackupManager.scheduleAutoBackup(context: context)
        HapticManager.success()
    }
}
