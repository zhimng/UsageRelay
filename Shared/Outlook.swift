import Foundation

// Judges whether quotas last until they reset. Pure functions of a packet and a time.

extension Reading.Limit {
  private var length: TimeInterval { Double(minutes) * 60 }
  var remaining: Double { 100 - used }
  var start: Date? { reset?.addingTimeInterval(-length) }
  var window: String { Reading.window(minutes) }
  var name: String { Reading.name(family, window) }
  func expired(_ now: Date) -> Bool { reset.map { $0 <= now } ?? false }
  // Share of the window still ahead, 0 to 1.
  func timeLeft(_ now: Date) -> Double? {
    reset.map { min(1, max(0, $0.timeIntervalSince(now) / length)) }
  }
  // When the quota is used up at the average pace of this window. Nil when it cannot be judged:
  // no reset time, already used up, or less than a tenth of the window has passed.
  func projection(_ sampled: Date) -> Date? {
    guard let start, let reset, used < 100, reset > sampled else { return nil }
    let elapsed = sampled.timeIntervalSince(start)
    guard elapsed >= length * 0.1 else { return nil }
    guard used > 0 else { return .distantFuture }
    return sampled.addingTimeInterval(elapsed * remaining / used)
  }
  // Only a projection clearly before the reset counts, small differences are noise.
  func runsOut(_ sampled: Date) -> Date? {
    guard let reset, let date = projection(sampled),
      reset.timeIntervalSince(date) > length * 0.05
    else { return nil }
    return date
  }
}

extension Reading {
  static func window(_ minutes: Int?) -> String {
    switch minutes {
    case 300: String(localized: "5 小时")
    case 10080: String(localized: "每周")
    case let n? where n > 0 && n % 1440 == 0: String(localized: "\(n / 1440) 天窗口")
    case let n? where n > 0: String(localized: "\(n) 分钟窗口")
    default: String(localized: "未知时长")
    }
  }
  // English window names are capitalized only at the start.
  static func name(_ family: String?, _ window: String) -> String {
    family.map { $0 + " " + window.lowercased() } ?? window
  }
  // The Mac sends Chinese labels, for example "Claude 5 小时".
  static func family(_ sent: String) -> String? {
    let words = sent.split(separator: " ")
    return words.count > 1 && Int(words[0]) == nil ? String(words[0]) : nil
  }
  // Shown in the app's language.
  static func label(_ sent: String) -> String {
    let family = family(sent)
    let words = sent.split(separator: " ").dropFirst(family == nil ? 0 : 1)
    let count = words.first.flatMap { Int($0) }
    let minutes: Int? =
      switch words.last {
      case "小时": count.map { $0 * 60 }
      case "分钟": count
      case "每周": 10080
      default: nil
      }
    return name(family, window(minutes))
  }
}

struct Outlook {
  // One quota: a service, or one model group of a service whose groups have separate quotas.
  struct Item: Identifiable {
    let service: Service
    let family: String?
    let reading: Reading
    let status: Reading.Status
    let live: [Reading.Limit]  // Most urgent first.
    let expired: [Reading.Limit]
    let gaps: [String]  // Windows without a reading. The family is left out, the title names it.
    var id: String { service.rawValue + (family.map { "-" + $0.lowercased() } ?? "") }
    var title: String { service.title + (family.map { " " + $0 } ?? "") }
    var primary: Reading.Limit? { live.first }
    var secondary: Reading.Limit? { live.dropFirst().min { $0.remaining < $1.remaining } }
  }
  struct Phrase: Equatable {
    var text: String
    var strong: String? = nil  // The part of text to emphasize.
    var detail: String
  }
  let now: Date
  let items: [Item]
  let latest: Date?
  private let lifetime: TimeInterval

  init(
    packet: Packet, now: Date, hidden: Set<Service> = [], sorted: Bool = true,
    lifetime: TimeInterval = Reading.lifetime
  ) {
    self.now = now
    self.lifetime = lifetime
    latest = packet.latest
    let list = Service.allCases.flatMap { service -> [Item] in
      guard !hidden.contains(service),
        let row = packet.rows.first(where: { $0.provider == service.rawValue })
      else { return [] }
      let sampled = row.sampled ?? now
      return row.families.map { family in
        let limits = row.limits.filter { $0.family == family }
        let status = row.status(now, lifetime)
        return Item(
          service: service, family: family, reading: row,
          // The other group may have a reading when this one has none.
          status: family != nil && limits.isEmpty ? .missing : status,
          live: limits.filter { !$0.expired(now) }.sorted {
            Self.urgency($0, sampled) < Self.urgency($1, sampled)
          },
          expired: limits.filter { $0.expired(now) }, gaps: row.gaps(family))
      }
    }
    items = sorted ? list.sorted { Self.rank($0) < Self.rank($1) } : list
  }

  // Used up first, then what runs out soonest, then what has least left.
  private static func urgency(_ limit: Reading.Limit, _ sampled: Date) -> (Int, Double) {
    if limit.used >= 100 { return (0, -(limit.reset ?? .distantFuture).timeIntervalSince1970) }
    if let date = limit.runsOut(sampled) { return (1, date.timeIntervalSince1970) }
    return (2, limit.remaining)
  }
  private static func rank(_ item: Item) -> (Int, Double) {
    guard item.status != .missing else { return (4, 0) }
    guard let primary = item.primary else { return (item.reading.balance == nil ? 3 : 5, 0) }
    return urgency(primary, item.reading.sampled ?? .distantPast)
  }

  // Falls back to the first quota of the service, when its groups changed or none was named.
  func item(_ id: String) -> Item? {
    items.first { $0.id == id }
      ?? items.first { id.split(separator: "-").first.map(String.init) == $0.service.rawValue }
  }

  var stale: Bool { latest.map { now.timeIntervalSince($0) > lifetime } ?? true }

  private struct Pool {
    let name: String
    let sampled: Date
    let limits: [Reading.Limit]
    let complete: Bool
    var remaining: Double { limits.map(\.remaining).min() ?? 0 }
    var exhausted: [Reading.Limit] { limits.filter { $0.used >= 100 } }
    // Usable again only when every used up limit has reset.
    var recovers: Date? {
      let resets = exhausted.map(\.reset)
      return resets.contains(nil) ? nil : resets.compactMap { $0 }.max()
    }
    var early: (limit: Reading.Limit, date: Date)? {
      limits.compactMap { limit in limit.runsOut(sampled).map { (limit, $0) } }.min { $0.1 < $1.1 }
    }
    var judged: Bool { complete && limits.allSatisfy { $0.projection(sampled) != nil } }
  }
  private var pools: [Pool] {
    items.filter { $0.status == .fresh && !$0.live.isEmpty }.map { item in
      Pool(
        name: item.title, sampled: item.reading.sampled ?? now, limits: item.live,
        complete: item.expired.isEmpty && item.gaps.isEmpty)
    }.sorted { $0.name < $1.name }
  }

  var headline: Phrase { headline() }
  // With clock, the predicted end is a time of day. Widgets cannot count down.
  func headline(clock: Bool = false) -> Phrase {
    if stale {
      let time = latest.map { Clock.past($0, now) }
      return Phrase(
        text: time.map { String(localized: "数据停在 \($0)") } ?? String(localized: "没有可用的读数"),
        strong: time, detail: String(localized: "读数可能已经变化，更新前不做预测。"))
    }
    let pools = pools
    let silent = items.filter { $0.status != .fresh }.map(\.title)
    let note =
      silent.isEmpty ? "" : String(localized: "\(Language.list(silent)) 没有新读数，未参与判断。")
    let out = pools.filter { !$0.exhausted.isEmpty }.sorted {
      ($0.recovers ?? .distantFuture) < ($1.recovers ?? .distantFuture)
    }
    let early = pools.filter { $0.exhausted.isEmpty && $0.early != nil }.sorted {
      $0.early!.date < $1.early!.date
    }
    if let first = out.first {
      let time = first.recovers.map { Clock.time($0, now) }
      let windows = Language.list(
        first.exhausted.enumerated().map { $0 == 0 ? $1.window : $1.window.lowercased() })
      let cause =
        out.count > 1
        ? String(localized: "\(Language.list(out.map(\.name))) 已用完。")
        : String(localized: "\(windows)额度已用完。")
      let best = pools.filter { $0.exhausted.isEmpty && $0.early == nil && $0.remaining >= 10 }
        .max { $0.remaining < $1.remaining }
      let advice =
        best.map { String(localized: "现在可以换 \($0.name)，剩 \(Self.percent($0.remaining))%。") }
        ?? String(localized: "其他服务也没有充足额度。")
      return Phrase(
        text: time.map { String(localized: "\(first.name) \($0) 恢复") }
          ?? String(localized: "\(first.name) 已用完"), strong: time,
        detail: Language.join(cause, advice))
    }
    if let first = early.first, let (limit, date) = first.early, let reset = limit.reset {
      let others = early.dropFirst().map(\.name)
      let rest = pools.filter { $0.name != first.name && $0.early == nil }
      let ahead = Clock.duration(reset.timeIntervalSince(date))
      var also = ""
      if !others.isEmpty {
        also = String(localized: "\(Language.list(others)) 也会提前用完。")
      } else if !rest.isEmpty {
        also =
          rest.allSatisfy(\.judged)
          ? String(localized: "其他服务都撑得到重置。") : String(localized: "其他服务目前够用。")
      }
      let detail = Language.join(
        String(localized: "\(limit.window.lowercased())额度会比重置早 \(ahead)用完。"), also, note)
      let left = date.timeIntervalSince(now)
      if left < 60 {
        return Phrase(
          text: String(localized: "\(first.name) 可能已经用完"), strong: String(localized: "可能已经用完").lowercased(),
          detail: detail)
      }
      let time = clock ? Clock.time(date, now) : Clock.duration(left)
      return Phrase(
        text: clock
          ? String(localized: "\(first.name) 约 \(time) 用完")
          : String(localized: "\(first.name) 约 \(time)后用完"), strong: time, detail: detail)
    }
    guard let tightest = pools.min(by: { $0.remaining < $1.remaining }),
      let limit = tightest.limits.min(by: { $0.remaining < $1.remaining })
    else { return Phrase(text: String(localized: "暂时没有额度读数"), detail: note) }
    let left = Self.percent(limit.remaining) + "%"
    if limit.remaining <= 10 {
      return Phrase(
        text: String(localized: "\(tightest.name) 只剩 \(left)"), strong: left,
        detail: Language.join(
          limit.reset.map { String(localized: "\(limit.window)额度 \(Clock.time($0, now)) 重置。") }
            ?? String(localized: "\(limit.window)额度没有重置时间，无法预测。"), note))
    }
    return Phrase(
      text: pools.allSatisfy(\.judged) && silent.isEmpty
        ? String(localized: "都够用到重置") : String(localized: "目前都够用"),
      detail: Language.join(
        String(localized: "最紧的是 \(tightest.name)，\(limit.window.lowercased())额度剩 \(left)。"), note))
  }

  // Whole numbers that never round a live quota to empty or full.
  static func percent(_ value: Double) -> String {
    if value > 0 && value < 1 { return "<1" }
    if value > 99 && value < 100 { return ">99" }
    return String(Int(value.rounded()))
  }
}
