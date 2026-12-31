import SwiftUI
import WidgetKit

enum Palette {
    static let off = Color(red: 0.349, green: 0.329, blue: 0.302)   // warm stone, #59544D
    static let on = Color(red: 0.212, green: 0.322, blue: 0.827)    // tunnel blue, #3652D3
    static let secondary = Color.white.opacity(0.82)
}

/// The whole widget as one switch. `isOn` is what was asked for (flips on click);
/// `status` is what Tailscale reports.
struct CardFace: View {
    let isOn: Bool
    let status: TailscaleStatus
    let compact: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.widgetRenderingMode) private var renderingMode

    private let inset: CGFloat = 18
    private var track: CGSize { compact ? CGSize(width: 54, height: 25) : CGSize(width: 74, height: 34) }
    private var connected: Bool { isOn && status == .running }

    private var caption: String {
        switch status {
        case .needsLogin: "Sign in to connect"
        case .unavailable: "Open Tailscale to connect"
        case .running: isOn ? "Connected" : "Disconnecting…"
        case .stopped, .starting: isOn ? "Connecting…" : "Not Connected"
        }
    }

    var body: some View {
        layout
            .padding(inset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { bloom }
            .contentShape(Rectangle())
            .foregroundStyle(.white)
    }

    @ViewBuilder private var layout: some View {
        if compact {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    mark(size: 34)
                    Spacer(minLength: 0)
                    switchIfUsable
                }
                Spacer(minLength: 0)
                labels(title: 17, caption: 13)
            }
        } else {
            HStack(spacing: 16) {
                mark(size: 46)
                labels(title: 21, caption: 15)
                Spacer(minLength: 0)
                switchIfUsable
            }
        }
    }

    private func mark(size: CGFloat) -> some View {
        LinkMark(connected: connected, waiting: isOn && !connected, reduceMotion: reduceMotion)
            .frame(width: size, height: size)
    }

    private func labels(title: CGFloat, caption captionSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Tailscale").font(.system(size: title, weight: .semibold))
            Text(caption)
                .font(.system(size: captionSize, weight: .medium))
                .foregroundStyle(Palette.secondary)
                .id(caption)
                .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
                .animation(.easeOut(duration: 0.3), value: caption)
        }
        .lineLimit(2)
    }

    @ViewBuilder private var switchIfUsable: some View {
        if status.canToggle {
            SwitchGlyph(isOn: isOn, size: track, reduceMotion: reduceMotion)
        }
    }

    /// Colour grows out of the switch and, on the way off, returns into it.
    private var bloom: some View {
        GeometryReader { geo in
            let size = geo.size
            let origin = CGPoint(x: size.width - inset - track.width / 2,
                                 y: compact ? inset + track.height / 2 : size.height / 2)
            // Farthest corner from the switch, with a margin so the edge clears it.
            let radius = hypot(origin.x, max(origin.y, size.height - origin.y)) * 1.06
            // macOS strips colour from desktop widgets behind other windows; there, "on" reads as brighter.
            let fullColor = renderingMode == .fullColor
            ZStack {
                fullColor ? Palette.off : Color.clear
                Circle()
                    .fill(fullColor ? Palette.on : Color.white.opacity(0.28))
                    .frame(width: radius * 2, height: radius * 2)
                    .scaleEffect(reduceMotion || isOn ? 1 : 0.001)
                    .opacity(reduceMotion && !isOn ? 0 : 1)
                    .position(origin)
                    .animation(isOn ? .timingCurve(0.22, 1, 0.36, 1, duration: 0.75)
                                    : .timingCurve(0.4, 0, 0.2, 1, duration: 0.45), value: isOn)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
    }
}

struct SwitchGlyph: View {
    let isOn: Bool
    let size: CGSize
    let reduceMotion: Bool

    var body: some View {
        let gap = size.height * 0.08
        let knob = CGSize(width: size.width * 0.6, height: size.height - gap * 2)
        let travel = (size.width - knob.width) / 2 - gap
        Capsule()
            .fill(.white.opacity(isOn ? 0.34 : 0.2))
            .frame(width: size.width, height: size.height)
            .overlay {
                Capsule()
                    .fill(.white)
                    .frame(width: knob.width, height: knob.height)
                    .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
                    .offset(x: isOn ? travel : -travel)
            }
            .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.32, dampingFraction: 0.82), value: isOn)
    }
}

/// Two devices and the link between them. The link draws itself when the tunnel is really up.
struct LinkMark: View {
    let connected: Bool
    let waiting: Bool
    let reduceMotion: Bool

    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width, dot = side * 0.38
            ZStack {
                Capsule().fill(.white.opacity(0.3))
                    .frame(width: side - dot, height: side * 0.1)
                Capsule().fill(.white)
                    .frame(width: side - dot, height: side * 0.1)
                    .scaleEffect(x: connected || reduceMotion ? 1 : 0.001, anchor: .leading)
                    .opacity(connected ? 1 : 0)
                HStack(spacing: 0) {
                    end(lit: connected || waiting, size: dot)
                    Spacer(minLength: 0)
                    end(lit: connected, size: dot)
                }
            }
            .rotationEffect(.degrees(-45))
            .frame(width: side, height: side)
            .animation(.easeOut(duration: reduceMotion ? 0.15 : 0.35), value: connected)
            .animation(.easeOut(duration: 0.2), value: waiting)
        }
        .accessibilityHidden(true)
    }

    private func end(lit: Bool, size: CGFloat) -> some View {
        // Solid gray, so the link doesn't show through an unlit end.
        Circle().fill(lit ? Color.white : Color(white: 0.66)).frame(width: size, height: size)
    }
}
