import Foundation

// What the Mac sends and the iPhone shows. Dates travel as Unix milliseconds.
struct Packet: Codable, Equatable {
  let schema: Int
  let rows: [Reading]
  var device: String? = nil
  func encoded() throws -> Data {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .millisecondsSince1970
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(self)
  }
  static func decode(_ data: Data) throws -> Self {
    let d = JSONDecoder()
    d.dateDecodingStrategy = .millisecondsSince1970
    let packet = try d.decode(Self.self, from: data)
    guard packet.schema == 1, !packet.rows.isEmpty,
      Set(packet.rows.map(\.provider)).count == packet.rows.count,
      packet.rows.allSatisfy({ row in
        row.limits.allSatisfy { (0...100).contains($0.used) && $0.minutes > 0 }
          && (row.dailyUsage ?? []).allSatisfy {
            (0...1_000_000_000_000_000).contains($0.totalTokens ?? 0)
          }
          && (row.dailyUsage ?? []).count <= 366
      })
    else { throw CocoaError(.coderInvalidValue) }
    return packet
  }
  var latest: Date? { rows.compactMap(\.sampled).max() }
}
struct Reading: Codable, Equatable {
  struct Limit: Codable, Equatable {
    let minutes: Int
    let used: Double
    let reset: Date?
    var family: String? = nil
  }
  struct Day: Codable, Equatable {
    let dayKey: String
    let totalTokens: Int?
    var costUSD: Double? = nil
  }
  struct Tokens: Codable, Equatable {
    var sessionTokens: Int? = nil
    var sessionCostUSD: Double? = nil
    var last30DaysTokens: Int? = nil
    var last30DaysCostUSD: Double? = nil
    var updatedAt: Date? = nil
  }
  let provider: String
  let sampled: Date?
  let limits: [Limit]
  let balance: String?
  var state: String
  var dailyUsage: [Day]? = nil
  var tokenUsage: Tokens? = nil
  var creditsRemaining: Double? = nil
  var unavailable: [String]? = nil
  var invalidWindows: [String]? = nil

  enum Status { case fresh, stale, missing }
  static let lifetime: TimeInterval = 900
  func status(_ now: Date, _ lifetime: TimeInterval = Reading.lifetime) -> Status {
    guard let sampled, sampled <= now, state != "missing", !limits.isEmpty || balance != nil else {
      return .missing
    }
    return now.timeIntervalSince(sampled) > lifetime ? .stale : .fresh
  }
  // Labels of values the source could not provide, as the Mac sent them.
  private var absent: [String] { (unavailable ?? []) + (invalidWindows ?? []) }
  var gaps: [String] { absent.map(Self.label) }
  // Only the gaps of one model group, without its name.
  func gaps(_ family: String?) -> [String] {
    guard let family else { return gaps }
    return absent.filter { Self.family($0) == family }
      .map { Self.label(String($0.dropFirst(family.count + 1))) }
  }
  // Model groups with separate quotas, also one that has no reading. A single nil when the
  // service has one quota or its groups could not be told apart.
  var families: [String?] {
    guard !limits.isEmpty, limits.allSatisfy({ $0.family != nil }) else { return [nil] }
    return (limits.map(\.family) + absent.map(Self.family)).reduce(into: []) {
      if $1 != nil, !$0.contains($1) { $0.append($1) }
    }
  }
  var emptyBalance: Bool {
    guard let balance else { return false }
    let digits = balance.filter { $0.isNumber || $0 == "." || $0 == "-" }
    return Double(digits).map { $0 <= 0 } ?? false
  }
}
enum Service: String, CaseIterable, Identifiable {
  case claude, codex, gemini, antigravity, deepseek
  var id: String { rawValue }
  var title: String {
    switch self {
    case .codex: "Codex"
    case .claude: "Claude"
    case .gemini: "Gemini"
    case .antigravity: "Antigravity"
    case .deepseek: "DeepSeek"
    }
  }
}
