import SwiftUI

struct ServiceRow: View {
  let item: Outlook.Item
  let now: Date
  var remaining = true
  private var fresh: Bool { item.status == .fresh }
  private func share(_ limit: Reading.Limit) -> Double {
    remaining ? limit.remaining : limit.used
  }
  private var color: Color {
    guard fresh else { return .dim }
    if item.reading.emptyBalance { return .alert }
    guard let limit = item.primary, let sampled = item.reading.sampled else { return .ink }
    return limit.used >= 90 || limit.runsOut(sampled) != nil ? .alert : .ink
  }
  private var readTime: String {
    item.reading.sampled.map { String(localized: "\(Clock.past($0, now)) 的读数") }
      ?? String(localized: "没有读数")
  }
  private func meta(_ limit: Reading.Limit) -> String {
    limit.reset.map { String(localized: "\(limit.window)，\(Clock.time($0, now)) 重置") }
      ?? String(localized: "\(limit.window)，没有重置时间")
  }
  private var side: String {
    if !fresh { return readTime }
    if item.primary?.used ?? 0 >= 100 { return String(localized: "已用完") }
    if let gap = item.gaps.first { return String(localized: "\(gap)没有读数") }
    if let limit = item.expired.first { return String(localized: "\(limit.window)已重置") }
    guard let limit = item.secondary else { return "" }
    let value = Outlook.percent(share(limit))
    return remaining
      ? String(localized: "\(limit.window)剩 \(value)%")
      : String(localized: "\(limit.window)已用 \(value)%")
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Rule()
      VStack(alignment: .leading, spacing: 0) {
        if item.status == .missing {
          heading { Text("没有读数").font(.headline.weight(.medium)) }
          note(String(localized: "CodexBar 这次没有提供数据"))
        } else if let limit = item.primary {
          heading {
            (Text(Outlook.percent(share(limit))).font(.title.weight(.medium).monospaced())
              + Text("%").font(.subheadline.monospaced()))
          }
          Gauge(
            value: share(limit) / 100,
            mark: fresh ? limit.timeLeft(now).map { remaining ? $0 : 1 - $0 } : nil, color: color
          ).padding(.top, 8).padding(.bottom, 9)
          Pair {
            Text(meta(limit))
          } b: {
            Text(side).foregroundStyle(limit.used >= 100 && fresh ? Color.alert : .dim)
          }.font(.footnote).foregroundStyle(Color.dim)
        } else if let balance = item.reading.balance {
          heading { Text(balance).font(.title2.weight(.medium).monospaced()) }
          if !fresh { note(readTime) } else if item.reading.emptyBalance { note(String(localized: "余额已用完")) }
        } else {
          heading { Text("已过重置时间").font(.headline.weight(.medium)) }
          note(String(localized: "额度应已恢复，等待新读数"))
        }
      }.padding(.top, 13).padding(.bottom, 12)
    }.contentShape(Rectangle()).accessibilityElement(children: .combine)
  }
  private func heading(@ViewBuilder _ value: () -> some View) -> some View {
    let value = value().foregroundStyle(item.status == .missing ? Color.dim : color)
    return Pair {
      Text(item.title).font(.headline)
    } b: {
      value
    }
  }
  private func note(_ text: String) -> some View {
    Text(text).font(.footnote).foregroundStyle(Color.dim).padding(.top, 5)
  }
}
