import Foundation

enum TailscaleStatus: Equatable {
    case stopped, starting, running
    case needsLogin      // signed out, or waiting for admin approval
    case unavailable     // the Tailscale app isn't running

    var wantsRunning: Bool { self == .running || self == .starting }
    var canToggle: Bool { self != .needsLogin && self != .unavailable }
}

/// Talks to the local API that Tailscale's own CLI and widgets use. Loopback only.
enum TailscaleClient {
    private static let folder = "/Library/Tailscale"

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.connectionProxyDictionary = [:]
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    static func request(_ path: String, method: String = "GET", timeout: TimeInterval = 4) throws -> URLRequest {
        // `ipnport` is a symlink whose target *is* the port number. Both values change when
        // Tailscale restarts, so read them every time.
        let port = try FileManager.default.destinationOfSymbolicLink(atPath: "\(folder)/ipnport")
        let token = try String(contentsOfFile: "\(folder)/sameuserproof-\(port)", encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: "http://127.0.0.1:\(port)/localapi/v0/\(path)") else { throw URLError(.badURL) }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method
        request.setValue("Basic " + Data(":\(token)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
        return request
    }

    static func status() async -> TailscaleStatus {
        guard let request = try? request("status?peers=false"),
              let (data, _) = try? await session.data(for: request) else { return .unavailable }
        return status(from: data)
    }

    static func status(from data: Data) -> TailscaleStatus {
        struct Reply: Decodable { let BackendState: String }
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data) else { return .unavailable }
        switch reply.BackendState {
        case "Running": return .running
        case "Starting": return .starting
        case "Stopped": return .stopped
        case "NeedsLogin", "NeedsMachineAuth": return .needsLogin
        default: return .unavailable
        }
    }

    /// Same change as `tailscale up` / `tailscale down`; every other preference is left alone.
    /// Returns once the tunnel settles, or after about six seconds.
    static func setRunning(_ on: Bool) async throws {
        var request = try request("prefs", method: "PATCH")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["WantRunning": on, "WantRunningSet": true])
        let (_, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }

        for _ in 0..<40 {
            let now = await status()
            if now == (on ? .running : .stopped) || !now.canToggle { return }
            try await Task.sleep(for: .milliseconds(150))
        }
    }

    /// Yields whenever Tailscale announces a state change, from any source.
    static func stateChanges() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let task = Task {
                while !Task.isCancelled {
                    if let request = try? request("watch-ipn-bus?mask=2", timeout: .greatestFiniteMagnitude),
                       let (bytes, _) = try? await session.bytes(for: request) {
                        do {
                            for try await line in bytes.lines where line.contains("\"State\":") { continuation.yield() }
                        } catch {}
                    }
                    continuation.yield() // the stream dropped: Tailscale quit or restarted
                    try? await Task.sleep(for: .seconds(5))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
