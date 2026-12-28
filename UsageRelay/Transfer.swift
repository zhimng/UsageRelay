import Foundation

protocol SnapshotTransport: Sendable {
  // Returns the packet as stored, so that the sender can compare it.
  func send(_ packet: Packet) async throws -> Packet
}
struct CloudTransport: SnapshotTransport {
  func send(_ packet: Packet) async throws -> Packet { try await Cloud().save(packet) }
}
// Sends a packet once. A failed one is sent again with the next check.
actor Outbox {
  private let transport: SnapshotTransport
  private var last: [Reading]?
  init(_ transport: SnapshotTransport) { self.transport = transport }
  // The state only reflects age, which the receiver works out itself, so it is not a change.
  private func content(_ packet: Packet) -> [Reading] {
    packet.rows.map {
      var row = $0
      row.state = ""
      return row
    }
  }
  func deliver(_ packet: Packet) async throws -> Bool {
    let content = content(packet)
    guard content != last else { return false }
    guard try await transport.send(packet) == packet else { throw CloudProblem.invalid }
    last = content
    return true
  }
}
