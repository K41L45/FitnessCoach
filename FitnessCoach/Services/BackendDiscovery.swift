// BackendDiscovery.swift
// Discovers the Python CrewAI backend on the local network via Bonjour/mDNS.
// The backend publishes "_fitnesscoach._tcp" and embeds its IP in the TXT record.
// Falls back to 127.0.0.1:8000 (works in Xcode Simulator) if nothing is found within 8s.

import Foundation
import Network

@MainActor
final class BackendDiscovery: ObservableObject {

    static let shared = BackendDiscovery()

    /// The resolved base URL used by CrewAIService — changes once discovery succeeds.
    @Published private(set) var resolvedURL: String = "http://127.0.0.1:8000"
    @Published private(set) var isDiscovering: Bool = false

    private var browser: NWBrowser?
    private var resolutionConnection: NWConnection?
    private var timeoutTask: Task<Void, Never>?

    private init() {}

    // MARK: - Start

    func start() {
        guard !isDiscovering else { return }
        isDiscovering = true

        let params = NWParameters()
        params.includePeerToPeer = true

        browser = NWBrowser(
            for: .bonjour(type: "_fitnesscoach._tcp", domain: "local."),
            using: params
        )

        browser?.browseResultsChangedHandler = { [weak self] results, _ in
            guard let result = results.first else { return }
            Task { @MainActor [weak self] in
                self?.handle(result)
            }
        }

        browser?.stateUpdateHandler = { [weak self] state in
            if case .failed = state {
                Task { @MainActor [weak self] in
                    self?.isDiscovering = false
                    print("⚠️ BackendDiscovery: Bonjour failed — using \(self?.resolvedURL ?? "?")")
                }
            }
        }

        browser?.start(queue: .main)

        // 8-second timeout: give up and stay on 127.0.0.1 (simulator/USB forwarding)
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self, self.isDiscovering else { return }
                self.isDiscovering = false
                print("⚠️ BackendDiscovery: no service found in 8s — staying on \(self.resolvedURL)")
            }
        }
    }

    // MARK: - Stop

    func stop() {
        timeoutTask?.cancel()
        timeoutTask = nil
        browser?.cancel()
        browser = nil
        resolutionConnection?.cancel()
        resolutionConnection = nil
        isDiscovering = false
    }

    // MARK: - Handle Browse Result

    private func handle(_ result: NWBrowser.Result) {
        // Primary: read IP and port from the service's TXT record (fastest, no TCP needed)
        if case .bonjour(let txtRecord) = result.metadata {
            let dict = txtRecord.dictionary
            if let ip      = dict["ip"],
               let portStr = dict["port"],
               !ip.isEmpty {
                applyResolved(url: "http://\(ip):\(portStr)")
                return
            }
        }
        // Fallback: connect to the service endpoint and read the resolved IP from the path
        resolveViaConnection(result.endpoint)
    }

    // MARK: - Connection-based Resolution (fallback)

    private func resolveViaConnection(_ endpoint: NWEndpoint) {
        resolutionConnection?.cancel()
        let conn = NWConnection(to: endpoint, using: .tcp)
        resolutionConnection = conn

        conn.stateUpdateHandler = { [weak self] state in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch state {
                case .ready:
                    if let remote = conn.currentPath?.remoteEndpoint,
                       case .hostPort(let host, let port) = remote {
                        let ip: String
                        switch host {
                        case .ipv4(let v4):    ip = "\(v4)"
                        case .ipv6(let v6):    ip = "[\(v6)]"
                        case .name(let n, _):  ip = n
                        @unknown default:      ip = "127.0.0.1"
                        }
                        self.applyResolved(url: "http://\(ip):\(port)")
                    }
                    conn.cancel()
                case .failed:
                    conn.cancel()
                    self.isDiscovering = false
                default:
                    break
                }
            }
        }
        conn.start(queue: .main)
    }

    private func applyResolved(url: String) {
        resolvedURL = url
        print("✅ BackendDiscovery: backend found at \(url)")
        timeoutTask?.cancel()
        browser?.cancel()
        browser = nil
        isDiscovering = false
    }
}
