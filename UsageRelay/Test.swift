import Foundation

enum Verify {
  static func run(_ action: String) async throws {
    let root = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    let folder = root.appendingPathComponent("Fixture", isDirectory: true)
    let marker = root.appendingPathComponent("test.bookmark")
    let target = folder.appendingPathComponent("widget-snapshot.json")
    func replace(_ value: Int) throws {
      let text = """
        {"enabledProviders":["codex","gemini"],"entries":[{"provider":"codex","updatedAt":"2026-10-10T00:00:00Z","primary":{"windowMinutes":300,"usedPercent":\(value)},"identity":"ignored"}]}
        """
      try Data(text.utf8).write(to: target, options: .atomic)
    }
    if action == "--seed" {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try replace(10)
      try Folder.make(folder).write(to: marker, options: .atomic)
    }
    if action == "--replace" { try replace(55) }
    let live = action == "--verify"
    let saved = live ? UserDefaults.standard.data(forKey: "folder") : try Data(contentsOf: marker)
    guard let saved else { throw Failure.bookmark }
    let (name, rows, _) = try Folder.restore(saved, fixture: !live)
    if !live {
      let value: Double = ["--seed", "--restore"].contains(action) ? 10 : 55
      guard rows.first?.limits.first?.used == value, rows.last?.state == "missing" else {
        throw Failure.invalid
      }
    }
    let states = rows.map { $0.provider + "=" + $0.state }
    guard live else { return print(action, name, states) }
    // Upload the real snapshot and read it back. Prints which windows exist, but no amounts.
    let packet = Packet(schema: 1, rows: rows, device: Host.current().localizedName)
    guard try await Cloud().save(packet) == packet, try await Cloud().fetch() == packet else {
      throw CloudProblem.invalid
    }
    print(action, name, states, "iCloud OK")
    for row in rows {
      let windows = row.limits.map { [$0.family, windowTitle($0.minutes)].compactMap { $0 }.joined(separator: " ") }
      print(row.provider, "windows:", windows, "without reading:", (row.unavailable ?? []) + (row.invalidWindows ?? []))
    }
  }
}
