import Foundation

// What the helper says about itself: is the snapshot readable, current and uploaded.
struct Health: Equatable {
  enum Delivery: Equatable {
    case waiting
    case done(Date)
    case failed(CloudProblem)
  }
  var title: String
  var strong: String? = nil
  var detail: String
  var trouble = false

  init(
    connected: Bool, rows: [Reading], checked: Date?, problem: Failure?, delivery: Delivery,
    now: Date
  ) {
    let latest = rows.compactMap(\.sampled).max()
    if let problem {
      let kept = rows.isEmpty ? "" : String(localized: "下面是 \(Clock.past(checked ?? now, now)) 读到的结果。")
      title = connected ? String(localized: "读取失败") : String(localized: "没有连接成功")
      detail = Language.join(problem.advice, kept)
      trouble = true
    } else if !connected {
      title = String(localized: "先连接 CodexBar")
      detail = String(localized: "选一次 CodexBar 的快照目录，之后会自动读取。只读，不会改动里面的内容。")
    } else if checked == nil {
      title = String(localized: "正在读取")
      detail = String(localized: "读到后会上传到你的 iCloud。")
    } else if latest == nil {
      title = String(localized: "没有读数")
      detail = String(localized: "CodexBar 的快照里没有这些服务的数据。")
      trouble = true
    } else if case .failed(let cloud) = delivery {
      title = String(localized: "没有同步到 iPhone")
      detail = String(localized: "\(cloud.text)。读取正常，每分钟会重试一次。")
      trouble = true
    } else if let latest, now.timeIntervalSince(latest) > Reading.lifetime {
      let time = Clock.past(latest, now)
      title = String(localized: "CodexBar 停在 \(time)")
      strong = time
      let age = Clock.duration(now.timeIntervalSince(latest), whole: true)
      detail = String(localized: "快照 \(age)没有更新，请确认 CodexBar 正在运行。")
    } else if case .done(let date) = delivery {
      title = String(localized: "已同步到 iCloud")
      detail = String(localized: "\(Clock.past(date, now)) 上传。iPhone 打开 App 时会读取。")
    } else {
      title = String(localized: "正在上传")
      detail = String(localized: "正在把读数传到你的 iCloud。")
    }
    if trouble { strong = title }
  }
}
extension Failure {
  // Anything else comes from resolving the bookmark.
  init(_ error: Error) {
    self = error as? Failure ?? (error is DecodingError ? .invalid : .bookmark)
  }
  var advice: String {
    switch self {
    case .directory: String(localized: "选中的不是 CodexBar 快照目录，请重新选择。")
    case .file: String(localized: "目录里找不到快照，或没有读取权限。")
    case .empty: String(localized: "CodexBar 没有启用受支持的服务。")
    case .bookmark: String(localized: "授权已失效，请在设置里重新选择目录。")
    case .invalid: String(localized: "快照格式无法识别，可能是 CodexBar 更新了格式。")
    }
  }
}
