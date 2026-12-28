import Foundation

struct Widget: Decodable {
  struct Entry: Decodable {
    struct Window: Codable {
      let windowMinutes: Int?
      let usedPercent: Double?
      let resetsAt: Date?
    }
    struct UsageRow: Decodable {
      let id: String
      let window: Window?
      let percentLeft: Double?
    }
    let usageRows: [UsageRow]?
    let tokenUsage: Reading.Tokens?
    let dailyUsage: [Reading.Day]?
    let creditsRemaining: Double?
    let provider: String
    let updatedAt: Date
    let primary, secondary, tertiary: Window?
    let balanceText: String?
  }
  // One malformed entry must not discard the others, so failures stay local to the item.
  struct Item: Decodable {
    let provider: String?
    let entry: Entry?
    private enum Key: String, CodingKey { case provider }
    init(from decoder: Decoder) throws {
      entry = try? Entry(from: decoder)
      provider =
        entry?.provider
        ?? (try? decoder.container(keyedBy: Key.self).decode(String.self, forKey: .provider))
    }
  }
  let enabledProviders: [String]
  let entries: [Item?]
}
func convert(_ data: Data, now: Date) throws -> [Reading] {
  let decoder = JSONDecoder()
  decoder.dateDecodingStrategy = .iso8601
  let snap = try decoder.decode(Widget.self, from: data)
  let items = snap.entries.compactMap { $0 }
  // If nothing decodes, the source format has changed. Report failure instead of missing data.
  guard snap.entries.isEmpty || items.contains(where: { $0.entry != nil }) else {
    throw Failure.invalid
  }
  return ["codex", "claude", "gemini", "antigravity", "deepseek"].filter(
    snap.enabledProviders.contains
  ).map {
    id in
    let matches = items.filter { $0.provider == id }
    guard matches.count == 1, let e = matches[0].entry, e.updatedAt <= now else {
      return Reading(provider: id, sampled: nil, limits: [], balance: nil, state: "missing")
    }
    var invalidWindows: [String] = []
    var limits = [e.primary, e.secondary, e.tertiary].compactMap { w -> Reading.Limit? in
      guard id != "deepseek", let w,
        w.windowMinutes != nil || w.usedPercent != nil || w.resetsAt != nil
      else { return nil }
      guard let n = w.windowMinutes, n > 0, let u = w.usedPercent, (0...100).contains(u) else {
        invalidWindows.append(windowTitle(w.windowMinutes))
        return nil
      }
      return .init(minutes: n, used: u, reset: w.resetsAt)
    }.sorted { $0.minutes < $1.minutes }
    var unavailable: [String] = []
    if id == "antigravity", let rows = e.usageRows {
      let prefix = "antigravity-quota-summary-"
      var modelLimits: [Reading.Limit] = []
      var known = Set<String>()
      var absent: [String] = []
      for (suffix, family, minutes) in [
        ("gemini-5h", "Gemini", 300), ("gemini-weekly", "Gemini", 10080), ("3p-5h", "Claude", 300),
        ("3p-weekly", "Claude", 10080),
      ] {
        let label = family + " " + windowTitle(minutes)
        let matches = rows.filter { $0.id == prefix + suffix }
        guard !matches.isEmpty else {
          absent.append(label)
          continue
        }
        known.insert(prefix + suffix)
        let row = matches[0]
        let used = row.window?.usedPercent ?? row.percentLeft.map { 100 - $0 }
        guard matches.count == 1, let used, (0...100).contains(used),
          (row.window?.windowMinutes ?? minutes) == minutes
        else {
          unavailable.append(label)
          continue
        }
        modelLimits.append(
          .init(minutes: minutes, used: used, reset: row.window?.resetsAt, family: family))
      }
      if known.isEmpty {
        // Unrecognized rows: keep the ungrouped windows, but report every group as unavailable.
        if !rows.isEmpty { unavailable = absent }
      } else {
        limits = modelLimits
        invalidWindows = []
        // An absent group may simply not apply, unless a summary row went unrecognized.
        if rows.contains(where: { $0.id.hasPrefix(prefix) && !known.contains($0.id) }) {
          unavailable += absent
        }
      }
    }
    var balance: String?
    if id == "deepseek", let b = e.balanceText, b.count < 32,
      b.range(of: #"\A(?:[¥￥$€]|CNY|USD) ?-?[0-9]+(?:\.[0-9]+)?\z"#, options: .regularExpression)
        != nil
    {
      balance = b
    }
    let state =
      limits.isEmpty && balance == nil
      ? "missing" : (now.timeIntervalSince(e.updatedAt) > 900 ? "stale" : "present")
    return Reading(
      provider: id, sampled: e.updatedAt, limits: limits, balance: balance, state: state,
      dailyUsage: e.dailyUsage?.filter {
        $0.dayKey.range(of: #"\A[0-9]{4}-[0-9]{2}-[0-9]{2}\z"#, options: .regularExpression) != nil
      },
      tokenUsage: e.tokenUsage, creditsRemaining: e.creditsRemaining,
      unavailable: unavailable.isEmpty ? nil : unavailable,
      invalidWindows: invalidWindows.isEmpty ? nil : invalidWindows)
  }
}
// Part of what is sent. The receiver translates it, see Reading.label.
func windowTitle(_ minutes: Int?) -> String {
  switch minutes {
  case 300: "5 小时"
  case 10080: "每周"
  case let n? where n > 0: "\(n) 分钟"
  default: "未知时长"
  }
}

enum Source: String, CaseIterable {
  case upstream = "Y5PE65HELJ.com.steipete.codexbar"
  case mobile = "3TUERHN53E.com.steipete.codexbar"
  var title: String { self == .mobile ? "Mobile" : String(localized: "原版") }
}

enum Failure: Error { case directory, file, empty, bookmark, invalid }
struct Folder {
  static func make(_ url: URL) throws -> Data {
    try url.bookmarkData(
      options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
      includingResourceValuesForKeys: nil, relativeTo: nil)
  }
  static func read(_ url: URL) throws -> [Reading] {
    let file = url.appendingPathComponent("widget-snapshot.json")
    let fd = open(file.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
    guard fd >= 0 else { throw Failure.file }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    defer { try? handle.close() }
    var s = stat()
    let cap = 4 * 1024 * 1024
    guard fstat(fd, &s) == 0, (s.st_mode & S_IFMT) == S_IFREG, s.st_uid == getuid(),
      s.st_size > 0, s.st_size <= cap,
      let data = try handle.read(upToCount: cap + 1), data.count == s.st_size
    else { throw Failure.invalid }
    let rows = try convert(data, now: Date())
    guard !rows.isEmpty else { throw Failure.empty }
    return rows
  }
  static func restore(_ bookmark: Data, fixture: Bool = false) throws -> (String, [Reading], Data?)
  {
    var stale = false
    let folder = try URL(
      resolvingBookmarkData: bookmark, options: [.withSecurityScope, .withoutUI],
      relativeTo: nil, bookmarkDataIsStale: &stale)
    let access = folder.startAccessingSecurityScopedResource()
    defer { if access { folder.stopAccessingSecurityScopedResource() } }
    let source = Source(rawValue: folder.lastPathComponent)
    guard fixture || source != nil else { throw Failure.directory }
    let rows = try read(folder)
    return (source?.title ?? "test", rows, stale ? try make(folder) : nil)
  }
}
