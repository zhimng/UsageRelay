import AppKit
import ServiceManagement

// Reads the snapshot every minute and uploads it when it has changed.
@MainActor final class Store: ObservableObject {
  @Published var packet: Packet?
  @Published var source = ""
  @Published var checked: Date?
  @Published var problem: Failure?
  @Published var delivery = Health.Delivery.waiting
  @Published var checking = false
  private var uploaded: Date?
  @Published var saved = UserDefaults.standard.data(forKey: "folder") != nil
  static let device = Host.current().localizedName
  private let outbox: Outbox
  private var timer: Task<Void, Never>?

  init(transport: SnapshotTransport = CloudTransport()) { outbox = Outbox(transport) }
  func health(_ now: Date) -> Health {
    Health(
      connected: saved, rows: packet?.rows ?? [], checked: checked, problem: problem,
      delivery: delivery, now: now)
  }
  func start() {
    timer = Task { [weak self] in
      while !Task.isCancelled {
        self?.refresh()
        do { try await Task.sleep(for: .seconds(60)) } catch { break }
      }
    }
  }
  func choose(_ source: Source) {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.canCreateDirectories = false
    panel.allowsMultipleSelection = false
    panel.prompt = String(localized: "授权读取")
    panel.message =
      String(localized: "请选择 \(source.title) CodexBar 的快照目录") + "\n" + source.rawValue
    if let home = getpwuid(getuid())?.pointee.pw_dir {
      panel.directoryURL = URL(fileURLWithPath: String(cString: home)).appendingPathComponent(
        "Library/Group Containers/" + source.rawValue, isDirectory: true)
    }
    guard panel.runModal() == .OK, let url = panel.url else { return }
    guard url.lastPathComponent == source.rawValue,
      url.deletingLastPathComponent().lastPathComponent == "Group Containers"
    else {
      problem = .directory
      return
    }
    do { refresh(try Folder.make(url)) } catch { problem = .bookmark }
  }
  // A new bookmark is saved only after it has been read successfully.
  func refresh(_ new: Data? = nil) {
    guard !checking, let data = new ?? UserDefaults.standard.data(forKey: "folder") else { return }
    checking = true
    Task {
      defer { checking = false }
      let packet: Packet
      do {
        let result = try await Task.detached { try Folder.restore(data) }.value
        if let save = result.2 ?? new { UserDefaults.standard.set(save, forKey: "folder") }
        saved = true
        source = result.0
        packet = Packet(schema: 1, rows: result.1, device: Self.device)
        self.packet = packet
        problem = nil
        checked = Date()
      } catch {
        problem = Failure(error)
        return
      }
      do {
        if try await outbox.deliver(packet) { uploaded = Date() }
        delivery = uploaded.map { .done($0) } ?? .waiting
      } catch { delivery = .failed(CloudProblem(error)) }
    }
  }
  func forget() {
    UserDefaults.standard.removeObject(forKey: "folder")
    packet = nil
    source = ""
    checked = nil
    problem = nil
    saved = false
  }
}

@MainActor final class Login: ObservableObject {
  @Published private(set) var status = SMAppService.mainApp.status
  @Published private(set) var failed = false
  func reload() { status = SMAppService.mainApp.status }
  func set(_ on: Bool) {
    do {
      if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
      failed = false
    } catch { failed = true }
    reload()
  }
}
