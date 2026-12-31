import AppIntents
import OSLog
import SwiftUI
import WidgetKit

// Two intents with no parameters, on purpose. A single intent with a Bool parameter reached
// `perform` validation with the value nil, so the system cancelled the click and the widget
// was stranded mid-transition.
struct ConnectTailscaleIntent: AppIntent {
    static let title: LocalizedStringResource = "Connect Tailscale"
    static let isDiscoverable = false
    func perform() async throws -> some IntentResult { await apply(true); return .result() }
}

struct DisconnectTailscaleIntent: AppIntent {
    static let title: LocalizedStringResource = "Disconnect Tailscale"
    static let isDiscoverable = false
    func perform() async throws -> some IntentResult { await apply(false); return .result() }
}

/// Never throws: only a finished action makes WidgetKit reload and show the true state.
private func apply(_ on: Bool) async {
    do {
        try await TailscaleClient.setRunning(on)
        log.notice("connect=\(on, privacy: .public) ok")
    } catch {
        log.error("connect=\(on, privacy: .public) failed: \(error, privacy: .public)")
    }
}

private let log = Logger(subsystem: "local.tailscaleswitch", category: "toggle")

struct StatusEntry: TimelineEntry {
    let date: Date
    let status: TailscaleStatus
}

struct StatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> StatusEntry { StatusEntry(date: .now, status: .stopped) }

    func getSnapshot(in context: Context, completion: @escaping (StatusEntry) -> Void) {
        if context.isPreview { return completion(StatusEntry(date: .now, status: .running)) }
        Task { completion(StatusEntry(date: .now, status: await TailscaleClient.status())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StatusEntry>) -> Void) {
        Task {
            let status = await TailscaleClient.status()
            let next: TimeInterval = status == .starting ? 10 : 15 * 60
            completion(Timeline(entries: [StatusEntry(date: .now, status: status)], policy: .after(.now + next)))
        }
    }
}

/// WidgetKit owns the click and flips `isOn` at once, so this style only draws.
/// Closures such as `configuration.isOn.toggle()` don't run in widgets.
struct CardToggleStyle: ToggleStyle {
    let status: TailscaleStatus
    let compact: Bool

    func makeBody(configuration: Configuration) -> some View {
        CardFace(isOn: configuration.isOn, status: status, compact: compact)
    }
}

struct TailscaleSwitchWidgetView: View {
    let entry: StatusEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if entry.status.canToggle {
                (entry.status.wantsRunning ? toggle(DisconnectTailscaleIntent()) : toggle(ConnectTailscaleIntent()))
                    .toggleStyle(CardToggleStyle(status: entry.status, compact: family == .systemSmall))
            } else {
                CardFace(isOn: false, status: entry.status, compact: family == .systemSmall)
                    .widgetURL(URL(string: "tailscaleswitch://open-tailscale"))
            }
        }
        .containerBackground(Palette.off, for: .widget)
    }

    /// Both cases return the same view type, so the card keeps its identity and animates between states.
    private func toggle(_ intent: some AppIntent) -> Toggle<Text> {
        Toggle("Tailscale", isOn: entry.status.wantsRunning, intent: intent)
    }
}

@main
struct TailscaleSwitchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TailscaleSwitch", provider: StatusProvider()) {
            TailscaleSwitchWidgetView(entry: $0)
        }
        .configurationDisplayName("Tailscale Switch")
        .description("Click to connect or disconnect Tailscale.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
