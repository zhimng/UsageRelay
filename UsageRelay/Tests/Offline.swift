import CloudKit
import Foundation

@main enum Offline {
  static func main() async throws {
    let now = ISO8601DateFormatter().date(from: "2026-10-10T00:01:00Z")!
    let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: base) }
    let file = base.appendingPathComponent("widget-snapshot.json")
    let data = Data(
      """
      {"enabledProviders":["codex","deepseek","gemini","antigravity"],"entries":[
      {"provider":"codex","updatedAt":"2026-10-10T00:00:00Z","primary":{"windowMinutes":300,"usedPercent":0},"resetDescription":"PRIVATE"},
      {"provider":"deepseek","updatedAt":"2026-10-10T00:00:00Z","balanceText":"¥0.00","primary":{"usedPercent":100}},
      {"provider":"antigravity","updatedAt":"2026-10-10T00:00:00Z","primary":{"windowMinutes":10080,"usedPercent":90},"secondary":{"windowMinutes":300,"usedPercent":20}}]}
      """.utf8)
    let fixture = Data(
      """
      {"enabledProviders":["claude","antigravity","deepseek"],"entries":[
      {"provider":"claude","updatedAt":"2026-10-10T00:00:00Z","primary":{"windowMinutes":300,"usedPercent":0},"quotaOwnerKey":"PRIVATE",
       "tokenUsage":{"sessionTokens":42},"dailyUsage":[{"dayKey":"2026-10-09","totalTokens":10},{"dayKey":"PRIVATE"}]},
      {"provider":"antigravity","updatedAt":"2026-10-10T00:00:00Z","usageRows":[
      {"id":"antigravity-quota-summary-gemini-5h","window":{"windowMinutes":300,"usedPercent":8}},
      {"id":"antigravity-quota-summary-gemini-weekly","percentLeft":25},
      {"id":"antigravity-quota-summary-3p-5h"},
      {"id":"antigravity-quota-summary-3p-weekly","window":{"windowMinutes":10080,"usedPercent":100}}]},
      {"provider":"deepseek","updatedAt":"2026-10-10T00:00:00Z","usageRows":[]}]}
      """.utf8)
    let extra = try convert(fixture, now: now)
    precondition(extra.count == 3 && extra[0].partial && extra[0].limits.first?.used == 0)
    precondition(extra[0].dailyUsage?.count == 1 && extra[0].tokenUsage?.sessionTokens == 42)
    precondition(extra[1].limits.map(\.family) == ["Gemini", "Gemini", "Claude"])
    precondition(extra[1].limits.map(\.used) == [8, 75, 100])
    precondition(extra[1].unavailable == ["Claude 5 小时"])
    precondition(extra[2].state == "missing" && extra[2].balance == nil)
    let filtered = try JSONEncoder().encode(extra)
    precondition(!String(decoding: filtered, as: UTF8.self).contains("PRIVATE"))
    let readings = try convert(data, now: now)
    precondition(
      readings.count == 4 && readings[0].limits.first?.used == 0 && readings[0].state == "present")
    precondition(
      readings[1].state == "missing" && readings[2].limits.map(\.minutes) == [300, 10080])
    precondition(readings[3].balance == "¥0.00" && readings[3].limits.isEmpty)
    try isolation(now)
    try invalidWindows(now)
    try modelGroups(now)
    health(now)
    try await outbox(readings, now)
    let old = try convert(data, now: now.addingTimeInterval(1000))
    precondition(old[0].state == "stale")
    let future = try convert(data, now: now.addingTimeInterval(-120))
    precondition(future[0].state == "missing")
    let packet = Packet(schema: 1, rows: readings, device: "Mac")
    let record = try Cloud.record(packet)
    let encoded = try packet.encoded()
    let returned = try Cloud.packet(record)
    precondition(
      returned == packet && !String(decoding: encoded, as: UTF8.self).contains("PRIVATE"))
    for bad in [Packet(schema: 2, rows: readings), Packet(schema: 1, rows: [])] {
      precondition((try? Cloud.packet(Cloud.record(bad))) == nil)
    }
    precondition(CloudProblem(CKError(.notAuthenticated)) == .signedOut)
    precondition(CloudProblem(CKError(.networkFailure)) == .offline)
    precondition(CloudProblem(CKError(.quotaExceeded)) == .full)
    try data.write(to: file, options: .atomic)
    _ = try Folder.read(base)
    let other = base.appendingPathComponent("other.json")
    try FileManager.default.moveItem(at: file, to: other)
    try FileManager.default.createSymbolicLink(at: file, withDestinationURL: other)
    precondition((try? Folder.read(base)) == nil)
    try Data("{}".utf8).write(to: file, options: .atomic)
    precondition((try? Folder.read(base)) == nil)
    try Data(count: 4 * 1024 * 1024 + 1).write(to: file, options: .atomic)
    precondition((try? Folder.read(base)) == nil)
    print(
      "PASS: windows, missing, balance, time, privacy, schema, regular file, symlink, malformed, oversized, entry isolation, invalid windows, model groups, health, outbox"
    )
  }
  static let stamp = #""updatedAt":"2026-10-10T00:00:00Z""#
  static let reset = #""resetsAt":"2026-10-12T00:00:00Z""#
  static func rows(_ enabled: String, _ entries: String, _ now: Date) throws -> [Reading] {
    try convert(Data(#"{"enabledProviders":[\#(enabled)],"entries":[\#(entries)]}"#.utf8), now: now)
  }
  static func isolation(_ now: Date) throws {
    let good =
      #"{"provider":"codex",\#(stamp),"primary":{"windowMinutes":300,"usedPercent":5,\#(reset)}}"#
    // Unsupported or unidentifiable bad entries leave the supported ones untouched.
    let mixed = try rows(#""codex""#, #"{"provider":"cursor"},null,7,{},\#(good)"#, now)
    precondition(mixed.count == 1 && mixed[0].state == "present" && !mixed[0].partial)
    // A bad supported entry is missing on its own.
    let bad = #"{"provider":"claude",\#(stamp),"primary":{"usedPercent":"PRIVATE"}}"#
    let split = try rows(#""codex","claude""#, bad + "," + good, now)
    precondition(split.map(\.state) == ["present", "missing"])
    // A bad duplicate still makes the provider ambiguous.
    let twice = try rows(#""codex""#, #"{"provider":"codex"},\#(good)"#, now)
    precondition(twice[0].state == "missing")
    // Nothing decodable means the format changed.
    do {
      _ = try rows(#""codex""#, #"{"provider":"codex"}"#, now)
      fatalError("undecodable entries")
    } catch Failure.invalid {}
    let none = try rows(#""codex""#, "", now)
    precondition(none[0].state == "missing")
  }
  static func invalidWindows(_ now: Date) throws {
    let weekly = #""secondary":{"windowMinutes":10080,"usedPercent":5,\#(reset)}"#
    for (window, label) in [
      (#"{"windowMinutes":300,"usedPercent":101}"#, "5 小时"),
      (#"{"windowMinutes":300,"usedPercent":-1}"#, "5 小时"),
      (#"{"windowMinutes":1440}"#, "1440 分钟"),
      (#"{"usedPercent":5}"#, "未知时长"),
      (#"{"windowMinutes":0,"usedPercent":5}"#, "未知时长"),
    ] {
      let row = try rows(
        #""codex""#, #"{"provider":"codex",\#(stamp),"primary":\#(window),\#(weekly)}"#, now)[0]
      precondition(row.state == "present" && row.limits.map(\.minutes) == [10080])
      precondition(row.partial && row.invalidWindows == [label] && row.unavailable == nil)
    }
    // Absent and empty windows are not errors.
    for window in ["null", "{}"] {
      let row = try rows(
        #""codex""#, #"{"provider":"codex",\#(stamp),"primary":\#(window),\#(weekly)}"#, now)[0]
      precondition(!row.partial && row.invalidWindows == nil)
    }
  }
  static func health(_ now: Date) {
    func row(_ id: String, age: Double = 60) -> Reading {
      Reading(
        provider: id, sampled: now.addingTimeInterval(-age),
        limits: [.init(minutes: 300, used: 5, reset: nil)], balance: nil, state: "present")
    }
    let none = Reading(provider: "gemini", sampled: nil, limits: [], balance: nil, state: "missing")
    func check(
      _ rows: [Reading], connected: Bool = true, problem: Failure? = nil,
      delivery: Health.Delivery? = nil
    ) -> Health {
      Health(
        connected: connected, rows: rows, checked: rows.isEmpty ? nil : now, problem: problem,
        delivery: delivery ?? .done(now), now: now)
    }
    precondition(check([], connected: false).title == "先连接 CodexBar")
    precondition(check([]).title == "正在读取")
    precondition(check([row("codex")], delivery: .waiting).title == "正在上传")
    // An old service next to a new one is fine, all of them old is not.
    precondition(check([row("codex", age: 5000), row("claude"), none]).title == "已同步到 iCloud")
    precondition(check([row("codex", age: 900)]).title == "已同步到 iCloud")
    precondition(check([row("codex", age: 7300)]).detail.contains("2 小时没有更新"))
    precondition(check([none]).title == "没有读数")
    // A failed read outranks a failed upload, which outranks old readings.
    let read = check([row("codex")], problem: .file, delivery: .failed(.offline))
    precondition(read.trouble && read.title == "读取失败" && read.detail.contains("读到的结果"))
    precondition(!check([], connected: false, problem: .directory).detail.contains("读到的结果"))
    let sent = check([row("codex", age: 7300)], delivery: .failed(.signedOut))
    precondition(sent.trouble && sent.detail.hasPrefix("没有登录 iCloud。"))
    let broken = DecodingError.valueNotFound(Int.self, .init(codingPath: [], debugDescription: ""))
    precondition(Failure(broken) == .invalid && Failure(Failure.empty) == .empty)
    precondition(Failure(CocoaError(.fileNoSuchFile)) == .bookmark)
  }
  actor Fake: SnapshotTransport {
    private(set) var count = 0
    var broken = false
    func setBroken(_ value: Bool) { broken = value }
    func send(_ packet: Packet) async throws -> Packet {
      count += 1
      return broken ? Packet(schema: 1, rows: []) : packet
    }
  }
  static func outbox(_ rows: [Reading], _ now: Date) async throws {
    let fake = Fake()
    let outbox = Outbox(fake)
    let packet = Packet(schema: 1, rows: rows)
    var aged = rows
    aged[0].state = "stale"
    // Not confirmed, so it is sent again. After that only a real change is sent.
    await fake.setBroken(true)
    do {
      _ = try await outbox.deliver(packet)
      fatalError("unconfirmed packet")
    } catch CloudProblem.invalid {}
    await fake.setBroken(false)
    let sent = try await outbox.deliver(packet)
    let same = try await outbox.deliver(packet)
    let older = try await outbox.deliver(Packet(schema: 1, rows: aged))
    let fewer = try await outbox.deliver(Packet(schema: 1, rows: Array(rows.dropLast())))
    let count = await fake.count
    precondition(sent && !same && !older && fewer && count == 3)
  }
  static func modelGroups(_ now: Date) throws {
    func read(_ usage: String) throws -> Reading {
      try rows(
        #""antigravity""#,
        #"{"provider":"antigravity",\#(stamp),"primary":{"windowMinutes":300,"usedPercent":5,\#(reset)},"secondary":{"usedPercent":9},"usageRows":[\#(usage)]}"#,
        now)[0]
    }
    let all = ["Gemini 5 小时", "Gemini 每周", "Claude 5 小时", "Claude 每周"]
    let gemini =
      #"{"id":"antigravity-quota-summary-gemini-5h","window":{"windowMinutes":300,"usedPercent":8,\#(reset)}}"#
    // Every ID renamed: ungrouped fallback stays, all groups are reported.
    let renamed = try read(#"{"id":"PRIVATE-gemini-5h","percentLeft":5}"#)
    precondition(renamed.limits.map(\.used) == [5] && renamed.limits[0].family == nil)
    precondition(renamed.partial && renamed.unavailable == all)
    let encoded = try JSONEncoder().encode(renamed)
    precondition(!String(decoding: encoded, as: UTF8.self).contains("PRIVATE"))
    // Some IDs renamed: known groups stay, absent ones are reported.
    let some = try read(gemini + #",{"id":"antigravity-quota-summary-new-5h","percentLeft":5}"#)
    precondition(some.limits.map(\.used) == [8] && some.unavailable == Array(all.dropFirst()))
    // Groups that are simply not offered, or unrelated rows, are not errors.
    let only = try read(gemini + #",{"id":"other","percentLeft":5}"#)
    precondition(!only.partial && only.unavailable == nil && only.invalidWindows == nil)
    let empty = try read("")
    precondition(empty.unavailable == nil && empty.invalidWindows == ["未知时长"])
  }
}
extension Reading {
  fileprivate var partial: Bool { !gaps.isEmpty || limits.contains { $0.reset == nil } }
}
