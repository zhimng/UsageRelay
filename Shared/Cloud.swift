import CloudKit
import Foundation
import os

enum CloudProblem: Error, Equatable {
  case signedOut, offline, full, invalid, other(Int)
  init(_ error: Error) {
    if let known = error as? CloudProblem {
      self = known
      return
    }
    // Names records and containers only, never amounts.
    Logger(subsystem: "UsageRelay", category: "cloud").error("\(error, privacy: .public)")
    guard let error = error as? CKError else {
      self = error is DecodingError || error is CocoaError ? .invalid : .other(0)
      return
    }
    // A batch reports the record's own error inside a partial failure.
    if error.code == .partialFailure, let inner = error.partialErrorsByItemID?.values.first {
      self.init(inner)
      return
    }
    switch error.code {
    case .notAuthenticated, .accountTemporarilyUnavailable: self = .signedOut
    case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy:
      self = .offline
    case .quotaExceeded: self = .full
    default: self = .other(error.code.rawValue)
    }
  }
  var text: String {
    switch self {
    case .signedOut: String(localized: "没有登录 iCloud")
    case .offline: String(localized: "连不上 iCloud")
    case .full: String(localized: "iCloud 空间已满")
    case .invalid: String(localized: "数据版本不符")
    case .other(let code): String(localized: "iCloud 出错（\(code)）")
    }
  }
}

// One record in the user's private database, overwritten by every upload.
struct Cloud: Sendable {
  static let identifier = "iCloud.com.zhiming.usagerelay"
  static let recordID = CKRecord.ID(recordName: "latest")
  static let type = "UsageSnapshot"

  static func record(_ packet: Packet) throws -> CKRecord {
    let record = CKRecord(recordType: type, recordID: recordID)
    record["payload"] = try packet.encoded() as NSData
    return record
  }
  static func packet(_ record: CKRecord) throws -> Packet {
    guard let data = record["payload"] as? Data else { throw CloudProblem.invalid }
    return try Packet.decode(data)
  }
  private func database() async throws -> CKDatabase {
    let container = CKContainer(identifier: Self.identifier)
    guard try await container.accountStatus() == .available else { throw CloudProblem.signedOut }
    return container.privateCloudDatabase
  }
  // Returns the packet as the server stored it.
  func save(_ packet: Packet) async throws -> Packet {
    do {
      let result = try await database().modifyRecords(
        saving: [Self.record(packet)], deleting: [], savePolicy: .allKeys)
      guard let saved = result.saveResults[Self.recordID] else { throw CloudProblem.invalid }
      return try Self.packet(saved.get())
    } catch { throw CloudProblem(error) }
  }
  // Nil when nothing has been uploaded yet.
  func fetch() async throws -> Packet? {
    do { return try Self.packet(await database().record(for: Self.recordID)) } catch {
      if (error as? CKError)?.code == .unknownItem { return nil }
      throw CloudProblem(error)
    }
  }
}
