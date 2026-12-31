import AppKit
import ServiceManagement
import SwiftUI
import WidgetKit

@MainActor final class Model: ObservableObject {
    @Published var status: TailscaleStatus = .unavailable
    @Published var requested: Bool?
    @Published var syncs = SMAppService.mainApp.status == .enabled
    @Published var syncError: String?

    var isOn: Bool { requested ?? status.wantsRunning }

    func watch() async {
        for await _ in TailscaleClient.stateChanges() { await refresh() }
    }

    func refresh() async {
        let new = await TailscaleClient.status()
        guard new != status else { return }
        status = new
        WidgetCenter.shared.reloadAllTimelines()
    }

    func set(_ on: Bool) {
        requested = on
        Task {
            try? await TailscaleClient.setRunning(on)
            await refresh()
            if requested == on { requested = nil }
        }
    }

    func setSync(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            syncError = nil
        } catch {
            syncError = "Couldn't change the login item. Check Login Items in System Settings."
        }
        syncs = SMAppService.mainApp.status == .enabled
    }
}

struct ContentView: View {
    @ObservedObject var model: Model

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            card.frame(width: 344, height: 160).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            Text("To add the widget, right-click the desktop, choose Edit Widgets, and search for Tailscale Switch.")
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 4) {
                Toggle("Keep the widget in sync", isOn: Binding(get: { model.syncs }, set: { model.setSync($0) }))
                Text(model.syncError ?? "Runs quietly from login, so the widget also updates when you connect from Tailscale's own menu.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: 344)
        .padding(24)
    }

    private var card: some View {
        Button {
            if model.status.canToggle { model.set(!model.isOn) } else { openTailscale() }
        } label: {
            CardFace(isOn: model.isOn && model.status.canToggle, status: model.status, compact: false)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
    }
}

func openTailscale() {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "io.tailscale.ipn.macsys")
            ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: "io.tailscale.ipn.macos") else { return }
    NSWorkspace.shared.openApplication(at: url, configuration: .init())
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = Model()
    private var window: NSWindow?
    private var openedByURL = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task { await model.watch() }
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if !atLogin && !openedByURL { showWindow() }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        openedByURL = true
        openTailscale()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    /// Stay alive only if the user asked for background syncing.
    func windowWillClose(_ notification: Notification) {
        if !model.syncs { NSApp.terminate(nil) }
    }

    private func showWindow() {
        if window == nil {
            let new = NSWindow(contentViewController: NSHostingController(rootView: ContentView(model: model)))
            new.title = "Tailscale Switch"
            new.styleMask = [.titled, .closable]
            new.isReleasedWhenClosed = false
            new.delegate = self
            new.center()
            window = new
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

if let flag = CommandLine.arguments.firstIndex(of: "--render-docs"), CommandLine.arguments.count > flag + 1 {
    do { try MainActor.assumeIsolated { try renderPictures(to: URL(fileURLWithPath: CommandLine.arguments[flag + 1])) } }
    catch { print("Couldn't draw the pictures: \(error)"); exit(1) }
    exit(0)
}
if let flag = CommandLine.arguments.firstIndex(of: "--render-icon"), CommandLine.arguments.count > flag + 1 {
    do { try MainActor.assumeIsolated { try renderIcon(to: URL(fileURLWithPath: CommandLine.arguments[flag + 1])) } }
    catch { print("Couldn't draw the icon: \(error)"); exit(1) }
    exit(0)
}
let delegate = MainActor.assumeIsolated { AppDelegate() }
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
