import Foundation

// Text comes from Localizable.xcstrings. Dates and numbers follow the language of that text.
enum Language {
  // Translated as "en", so it names the language that is really shown.
  static let chinese = String(localized: "zh-Hans") == "zh-Hans"
  static let locale = chinese ? Locale(identifier: "zh_CN") : Locale.current
  // Chinese sentences follow each other without a space.
  static func join(_ sentences: String...) -> String {
    sentences.filter { !$0.isEmpty }.joined(separator: chinese ? "" : " ")
  }
  static func list(_ names: [String]) -> String {
    guard names.count > 1, let last = names.last else { return names.first ?? "" }
    guard chinese else { return names.formatted(.list(type: .and).locale(locale)) }
    // Latin names get a space around the conjunction.
    let latin = names[names.count - 2].last?.isASCII ?? false
    return names.dropLast().joined(separator: "、") + (latin ? " 和 " : "和") + last
  }
}

enum Clock {
  private static func format(_ chinese: String, _ template: String, _ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Language.locale
    f.calendar = Calendar(identifier: .gregorian)
    // The template follows the 12 or 24 hour setting.
    if Language.chinese {
      f.dateFormat = chinese
    } else {
      f.setLocalizedDateFormatFromTemplate(template)
    }
    return f.string(from: date)
  }
  // An upcoming time: today by the clock, this week by weekday, later by date.
  static func time(_ date: Date, _ now: Date) -> String {
    let c = Calendar.current
    if c.isDate(date, inSameDayAs: now) { return format("HH:mm", "jmm", date) }
    let days =
      c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: date)).day ?? 0
    return (1...6).contains(days)
      ? format("EEE HH:mm", "EEEjmm", date) : format("M月d日 HH:mm", "MMMdjmm", date)
  }
  static func past(_ date: Date, _ now: Date) -> String {
    Calendar.current.isDate(date, inSameDayAs: now)
      ? format("HH:mm", "jmm", date) : format("M月d日 HH:mm", "MMMdjmm", date)
  }
  static func day(_ date: Date) -> String { format("M月d日", "MMMd", date) }
  static func ago(_ date: Date, _ now: Date) -> String {
    let s = now.timeIntervalSince(date)
    return s < 60
      ? String(localized: "刚刚更新") : String(localized: "\(duration(s, whole: true))前更新")
  }
  static func duration(_ interval: TimeInterval, whole: Bool = false) -> String {
    let minutes = max(1, Int((interval / 60).rounded(whole ? .down : .toNearestOrAwayFromZero)))
    let (d, h, m) = (minutes / 1440, minutes / 60 % 24, minutes % 60)
    if d > 0 {
      return h > 0 && !whole ? String(localized: "\(d) 天 \(h) 小时") : String(localized: "\(d) 天")
    }
    if h > 0 {
      return m > 0 && !whole ? String(localized: "\(h) 小时 \(m) 分") : String(localized: "\(h) 小时")
    }
    return String(localized: "\(m) 分钟")
  }
}
