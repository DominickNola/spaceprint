import Foundation
import Network

struct DiscoveredAbletonHost: Identifiable, Equatable {
    let id: String
    let displayName: String
    let endpoint: NWEndpoint?
    let hostAddress: String?
    let port: UInt16
}

enum BeamConnectionState: Equatable {
    case searching
    case connected(hostName: String, baseURL: URL)
    case beaming(spaceName: String)
    case beamed(spaceName: String)
    case error(String)
}

@MainActor
final class AbletonBeamer: ObservableObject {
    @Published var state: BeamConnectionState = .searching
    @Published var discoveredHosts: [DiscoveredAbletonHost] = []
    @Published var manualHost: String = UserDefaults.standard.string(forKey: "spaceprint.manualHost") ?? ""
    @Published var manualPort: String = UserDefaults.standard.string(forKey: "spaceprint.manualPort") ?? "9742"

    private var browser: NWBrowser?
    private var resolvedBaseURL: URL?
    private var connectedHostName: String = "MAC MINI"

    func startDiscovery() {
        stopDiscovery()
        state = .searching

        let params = NWParameters()
        params.includePeerToPeer = true
        let descriptor = NWBrowser.Descriptor.bonjour(type: "_spaceprint._tcp", domain: "local.")
        let newBrowser = NWBrowser(for: descriptor, using: params)

        newBrowser.browseResultsChangedHandler = { [weak self] results, _ in
            Task { @MainActor in
                self?.handleBrowseResults(results)
            }
        }
        newBrowser.start(queue: .main)
        browser = newBrowser

        // Also try manual override if user configured one
        if !manualHost.trimmingCharacters(in: .whitespaces).isEmpty {
            Task { await connectManual(host: manualHost, port: manualPort) }
        }
    }

    func stopDiscovery() {
        browser?.cancel()
        browser = nil
    }

    private func handleBrowseResults(_ results: Set<NWBrowser.Result>) {
        var hosts: [DiscoveredAbletonHost] = []
        for result in results {
            if case let .service(name, _, _, _) = result.endpoint {
                hosts.append(DiscoveredAbletonHost(
                    id: name,
                    displayName: name,
                    endpoint: result.endpoint,
                    hostAddress: nil,
                    port: 9742
                ))
            }
        }
        discoveredHosts = hosts

        if let first = hosts.first, let endpoint = first.endpoint {
            resolveAndConnect(serviceName: first.displayName, endpoint: endpoint)
        } else if resolvedBaseURL == nil {
            state = .searching
        }
    }

    private func resolveAndConnect(serviceName: String, endpoint: NWEndpoint) {
        let connection = NWConnection(to: endpoint, using: .tcp)
        connection.stateUpdateHandler = { [weak self] connState in
            if case .ready = connState,
               let remote = connection.currentPath?.remoteEndpoint,
               case let .hostPort(host, port) = remote {
                let rawHost = "\(host)".components(separatedBy: "%").first ?? "\(host)"
                let formattedHost = rawHost.contains(":") ? "[\(rawHost)]" : rawHost
                let urlStr = "http://\(formattedHost):\(port.rawValue)"
                connection.cancel()
                if let url = URL(string: urlStr) {
                    Task { @MainActor in
                        await self?.verifyHealth(baseURL: url, fallbackName: serviceName)
                    }
                }
            }
        }
        connection.start(queue: .main)
    }

    func connectManual(host: String, port: String) async {
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPort = port.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(trimmedHost, forKey: "spaceprint.manualHost")
        UserDefaults.standard.set(trimmedPort, forKey: "spaceprint.manualPort")
        manualHost = trimmedHost
        manualPort = trimmedPort

        guard !trimmedHost.isEmpty, let url = URL(string: "http://\(trimmedHost):\(trimmedPort)") else {
            return
        }
        await verifyHealth(baseURL: url, fallbackName: trimmedHost.uppercased())
    }

    private func verifyHealth(baseURL: URL, fallbackName: String) async {
        let healthURL = baseURL.appendingPathComponent("health")
        var req = URLRequest(url: healthURL)
        req.timeoutInterval = 3.0
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let host = json["host"] as? String {
                connectedHostName = host.replacingOccurrences(of: ".local", with: "").uppercased()
            } else {
                connectedHostName = fallbackName.uppercased()
            }
            resolvedBaseURL = baseURL
            state = .connected(hostName: connectedHostName, baseURL: baseURL)
        } catch {
            if resolvedBaseURL == nil {
                state = .searching
            }
        }
    }

    /// Beams a processed stereo 24-bit WAV straight to the Ableton Max for Live receiver.
    func beam(capture: SpaceCapture, wavData: Data, autoLoad: Bool = true) async -> Bool {
        guard let baseURL = resolvedBaseURL else {
            state = .error("No Ableton receiver found on Wi-Fi")
            return false
        }

        state = .beaming(spaceName: capture.name)
        var req = URLRequest(url: baseURL.appendingPathComponent("ir"))
        req.httpMethod = "POST"
        req.timeoutInterval = 15.0
        req.setValue("audio/wav", forHTTPHeaderField: "Content-Type")
        req.setValue(capture.name, forHTTPHeaderField: "X-Spaceprint-Name")
        req.setValue(capture.id.uuidString, forHTTPHeaderField: "X-Spaceprint-Id")
        req.setValue(String(format: "%.2f", capture.rt60Seconds), forHTTPHeaderField: "X-Spaceprint-RT60")
        req.setValue(String(format: "%.1f", capture.preDelayMs), forHTTPHeaderField: "X-Spaceprint-PreDelay")
        req.setValue(capture.captureMode.protocolTag, forHTTPHeaderField: "X-Spaceprint-Source")
        req.setValue(capture.location, forHTTPHeaderField: "X-Spaceprint-Location")
        req.setValue(autoLoad ? "true" : "false", forHTTPHeaderField: "X-Spaceprint-Load")
        req.httpBody = wavData

        do {
            let (_, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                state = .error("Ableton receiver rejected upload")
                return false
            }
            state = .beamed(spaceName: capture.name)
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            state = .connected(hostName: connectedHostName, baseURL: baseURL)
            return true
        } catch {
            state = .error("Beam failed: \(error.localizedDescription)")
            return false
        }
    }
}
