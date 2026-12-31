import AppKit
import SwiftUI

/// `Tailscale Switch --render-docs <folder>` draws the README's pictures. It never contacts Tailscale.
@MainActor func renderPictures(to folder: URL) throws {
    func cards(on: Bool, _ status: TailscaleStatus) -> some View {
        HStack(spacing: 20) {
            ForEach([true, false], id: \.self) { compact in
                CardFace(isOn: on, status: status, compact: compact)
                    .frame(width: compact ? 160 : 344, height: 160)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
    }
    try writePicture("connected", to: folder) { cards(on: true, .running) }
    try writePicture("disconnected", to: folder) { cards(on: false, .stopped) }
}

/// `--render-icon <AppIcon.appiconset folder>` draws every size of the app icon.
@MainActor func renderIcon(to folder: URL) throws {
    for side in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let unit = CGFloat(side)
            let icon = LinkMark(connected: true, waiting: false, reduceMotion: true)
                .frame(width: unit * 0.46, height: unit * 0.46)
                .frame(width: unit * 0.805, height: unit * 0.805)
                .background(Palette.on, in: RoundedRectangle(cornerRadius: unit * 0.18, style: .continuous))
                .frame(width: unit, height: unit)
            try writePNG(icon, scale: CGFloat(scale), to: folder.appendingPathComponent("\(side)-\(scale)x.png"))
        }
    }
}

/// Writes one README picture: the cards on a soft background, at 2x.
@MainActor private func writePicture<V: View>(_ name: String, to folder: URL, @ViewBuilder _ cards: () -> V) throws {
    let picture = cards()
        .padding(36)
        .background(LinearGradient(colors: [Color(red: 0.42, green: 0.55, blue: 0.72), Color(red: 0.85, green: 0.66, blue: 0.56)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .environment(\.colorScheme, .dark)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try writePNG(picture, scale: 2, to: folder.appendingPathComponent("\(name).png"))
    print("Wrote \(name).png")
}

@MainActor private func writePNG(_ view: some View, scale: CGFloat, to file: URL) throws {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    guard let image = renderer.cgImage,
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw CocoaError(.fileWriteUnknown) }
    try data.write(to: file)
}
