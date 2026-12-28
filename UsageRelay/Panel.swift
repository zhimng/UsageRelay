import ServiceManagement
import SwiftUI

enum PanelTab: PageTab {
  case sync, settings
  var title: String { self == .sync ? String(localized: "同步") : String(localized: "设置") }
}
struct Panel: View {
  @ObservedObject var store: Store
  @ObservedObject var login: Login
  @State var tab = PanelTab.sync
  @AppStorage("appearance") private var appearance = Appearance.auto
  static func dress() {
    let saved = UserDefaults.standard.string(forKey: "appearance").flatMap(Appearance.init)
    NSApp.appearance =
      switch saved ?? .auto {
      case .auto: nil
      case .light: NSAppearance(named: .aqua)
      case .dark: NSAppearance(named: .darkAqua)
      }
  }
  var body: some View {
    TimelineView(.periodic(from: .now, by: 20)) { tick in
      let now = max(tick.date, store.checked ?? tick.date)
      Page(tab: $tab) {
        // Leaves room for the window buttons.
        Color.clear.frame(height: 20)
        if tab == .sync { sync(now) } else { settings(now) }
      }
    }.foregroundStyle(Color.ink).onChange(of: appearance) { Self.dress() }
  }
  @ViewBuilder private func sync(_ now: Date) -> some View {
    let health = store.health(now)
    Pair {
      Text(Store.device ?? "Mac")
    } b: {
      Text(store.checked.map { String(localized: "\(Clock.past($0, now)) 检查") } ?? "")
    }.font(.footnote).foregroundStyle(Color.dim)
    Title(text: health.title, strong: health.strong).padding(.top, 14)
    Text(health.detail).font(.subheadline).foregroundStyle(Color.dim).lineSpacing(3)
      .fixedSize(horizontal: false, vertical: true).padding(.top, 6).padding(.bottom, 16)
    if let packet = store.packet {
      ForEach(Outlook(packet: packet, now: now).items) { ServiceRow(item: $0, now: now) }
      Rule()
    }
    if !store.saved {
      Button {
        store.choose(.upstream)
      } label: {
        Text("选择快照目录").font(.headline).foregroundStyle(Color.ground)
          .frame(maxWidth: .infinity, minHeight: 40)
          .background(Color.ink, in: RoundedRectangle(cornerRadius: 10))
      }.buttonStyle(.plain)
      Button("我用的是 Mobile 版") { store.choose(.mobile) }.buttonStyle(.plain).font(.subheadline)
        .foregroundStyle(Color.dim).frame(maxWidth: .infinity).padding(.top, 12)
    }
  }
  @ViewBuilder private func settings(_ now: Date) -> some View {
    Title(text: String(localized: "设置")).padding(.top, 14)
    header("同步")
    Fact(
      label: String(localized: "来源"),
      value: store.saved ? "\(store.source) CodexBar" : String(localized: "未连接"))
    Fact(label: "iCloud", value: cloud(now))
    row(store.saved ? "快照目录" : "连接 CodexBar") {
      ForEach(Source.allCases, id: \.rawValue) { source in
        Button(source.title) { store.choose(source) }
      }
      if store.saved { Button("移除授权") { store.forget() }.foregroundStyle(Color.alert) }
    }
    header("显示")
    Rule()
    HStack {
      Text("外观").foregroundStyle(Color.dim)
      Spacer(minLength: 12)
      Segments(options: Appearance.allCases.map { ($0, $0.title) }, selection: $appearance)
    }.font(.subheadline).padding(.vertical, 5)
    header("运行")
    Rule()
    Toggle(
      "开机时启动",
      isOn: Binding {
        login.status == .enabled || login.status == .requiresApproval
      } set: {
        login.set($0)
      }
    ).toggleStyle(Switch()).font(.subheadline).frame(minHeight: 44)
    if login.status == .requiresApproval {
      Button("还需要在系统设置里允许，点这里打开") { SMAppService.openSystemSettingsLoginItems() }
        .buttonStyle(.plain).font(.footnote).foregroundStyle(Color.alert).padding(.bottom, 12)
    } else if login.failed {
      Text("设置失败，请确认 App 在“应用程序”文件夹里。").font(.footnote).foregroundStyle(Color.alert)
        .padding(.bottom, 12)
    }
    row("后台同步") { Button("退出并停止同步") { NSApp.terminate(nil) }.foregroundStyle(Color.alert) }
    Rule()
    Text("关闭窗口后仍会继续同步。需要时从“应用程序”再次打开。").font(.footnote).foregroundStyle(Color.dim)
      .lineSpacing(3).padding(.top, 14)
  }
  private func cloud(_ now: Date) -> String {
    switch store.delivery {
    case .waiting: String(localized: "还没有上传")
    case .done(let date): String(localized: "\(Clock.past(date, now)) 上传")
    case .failed(let problem): problem.text
    }
  }
  private func header(_ text: LocalizedStringKey) -> some View {
    Text(text).font(.footnote.weight(.semibold)).foregroundStyle(Color.dim).padding(.top, 24)
      .padding(.bottom, 8).accessibilityAddTraits(.isHeader)
  }
  private func row(_ label: LocalizedStringKey, @ViewBuilder _ buttons: () -> some View) -> some View {
    VStack(spacing: 0) {
      Rule()
      HStack(spacing: 16) {
        Text(label).foregroundStyle(Color.dim)
        Spacer(minLength: 0)
        buttons().buttonStyle(.plain)
      }.font(.subheadline).frame(minHeight: 44)
    }
  }
}
