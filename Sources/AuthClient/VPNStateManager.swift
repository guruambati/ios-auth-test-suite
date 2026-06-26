import Foundation

// MARK: - VPN States

enum VPNState: Equatable {
    case disconnected
    case connecting(server: String)
    case connected(server: String, tunnelIP: String)
    case disconnecting
    case error(code: Int, message: String)
}

// MARK: - VPN Events

enum VPNEvent {
    case connect(server: String)
    case tunnelEstablished(tunnelIP: String)
    case disconnect
    case tunnelDropped
    case serverError(code: Int, message: String)
    case retryTimeout
}

// MARK: - VPN State Manager

final class VPNStateManager {

    private(set) var state: VPNState = .disconnected
    var onStateChange: ((VPNState) -> Void)?

    // Process a VPN event and transition state accordingly.
    // Returns false if the event is invalid for the current state.
    @discardableResult
    func process(event: VPNEvent) -> Bool {
        let next = transition(from: state, on: event)
        guard let next else { return false }
        state = next
        onStateChange?(state)
        return true
    }

    // MARK: - State machine

    private func transition(from current: VPNState, on event: VPNEvent) -> VPNState? {
        switch (current, event) {

        // Idle → connecting
        case (.disconnected, .connect(let server)):
            return .connecting(server: server)

        // Connecting → connected (tunnel handshake complete)
        case (.connecting(let server), .tunnelEstablished(let ip)):
            return .connected(server: server, tunnelIP: ip)

        // Connected → disconnecting (user-initiated)
        case (.connected, .disconnect):
            return .disconnecting

        // Disconnecting → idle
        case (.disconnecting, .tunnelDropped):
            return .disconnected

        // Connected → error (unexpected tunnel drop)
        case (.connected, .tunnelDropped):
            return .error(code: 1001, message: "Tunnel dropped unexpectedly")

        // Connecting → error (server rejected)
        case (.connecting, .serverError(let code, let msg)):
            return .error(code: code, message: msg)

        // Error → retry
        case (.error, .connect(let server)):
            return .connecting(server: server)

        // Error → dismiss
        case (.error, .retryTimeout):
            return .disconnected

        default:
            return nil // invalid event for current state
        }
    }

    // Convenience: whether the tunnel is actively carrying traffic
    var isTunnelActive: Bool {
        if case .connected = state { return true }
        return false
    }
}
