import SwiftUI

// Every color has a day and a night value.
extension Color {
  static let ground = Color(day: 0xF5F7F8, night: 0x0D1012)
  static let ink = Color(day: 0x12181B, night: 0xF3F5F6)
  static let dim = Color(day: 0x5A656C, night: 0x9BA4AA)
  static let rule = Color(day: 0xDDE2E5, night: 0x23292D)
  static let track = Color(day: 0xD6DDE1, night: 0x262D32)
  static let past = Color(day: 0x9AA6AD, night: 0x4A555C)
  // Amber cannot be read on a light ground, so the day value is a deep orange.
  static let alert = Color(day: 0xB04E00, night: 0xFFB224)
  static let mark = Color(day: 0x7D8A91, night: 0x7D8A91)
  static let well = Color(day: 0xE6EBED, night: 0x1A2024)
  static let chip = Color(day: 0xFFFFFF, night: 0x333D43)

  private init(day: UInt32, night: UInt32) {
    #if canImport(UIKit)
      self.init(uiColor: UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? night : day)) })
    #else
      self.init(
        nsColor: NSColor(name: nil) {
          NSColor(Color(hex: $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? night : day))
        })
    #endif
  }
  private init(hex: UInt32) {
    self.init(
      red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
      blue: Double(hex & 255) / 255)
  }
}
enum Appearance: String, CaseIterable {
  case auto, light, dark
  var title: String {
    switch self {
    case .auto: String(localized: "自动")
    case .light: String(localized: "日间")
    case .dark: String(localized: "夜间")
    }
  }
}
struct Rule: View {
  var body: some View { Color.rule.frame(height: 1).accessibilityHidden(true) }
}
// Two texts side by side, stacked when they do not fit.
struct Pair<A: View, B: View>: View {
  var alignment = VerticalAlignment.firstTextBaseline
  @ViewBuilder let a: A
  @ViewBuilder let b: B
  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(alignment: alignment, spacing: 12) {
        a.lineLimit(1)
        Spacer(minLength: 0)
        b.lineLimit(1)
      }
      VStack(alignment: .leading, spacing: 4) {
        a
        b
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
struct Fact: View {
  let label: String
  let value: String
  var body: some View {
    VStack(spacing: 0) {
      Rule()
      Pair {
        Text(label).foregroundStyle(Color.dim)
      } b: {
        Text(value).monospacedDigit()
      }.font(.subheadline).padding(.vertical, 12)
    }.accessibilityElement(children: .combine)
  }
}
struct Title: View {
  let text: String
  var strong: String? = nil
  var body: some View {
    var value = AttributedString(text)
    if let strong, let range = value.range(of: strong) { value[range].foregroundColor = .alert }
    let title = Text(value)
    return ViewThatFits(in: .horizontal) {
      title.font(.title.bold()).lineLimit(1)
      title.font(.title2.bold()).lineLimit(1)
      title.font(.title.bold()).fixedSize(horizontal: false, vertical: true)
    }.accessibilityAddTraits(.isHeader)
  }
}
// The filled part is the shown share, the mark is where time stands.
struct Gauge: View {
  let value: Double
  var mark: Double? = nil
  var color = Color.ink
  var track = Color.track
  var height: CGFloat = 6
  var body: some View {
    GeometryReader { geo in
      track
      color.frame(width: geo.size.width * min(1, max(0, value)))
      if let mark {
        Color.mark.frame(width: 2, height: height + 8)
          .offset(x: min(geo.size.width - 2, geo.size.width * mark), y: -4)
      }
    }.frame(height: height).accessibilityHidden(true)
  }
}
struct Segments<Value: Hashable>: View {
  let options: [(Value, String)]
  @Binding var selection: Value
  var body: some View {
    HStack(spacing: 4) {
      ForEach(options, id: \.0) { value, title in
        let on = value == selection
        Button {
          selection = value
        } label: {
          Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 14)
            .frame(minHeight: 38).foregroundStyle(on ? Color.ink : .dim)
            .background(
              on ? Color.chip : .clear,
              in: RoundedRectangle(cornerRadius: 7)
            ).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
      }
    }.padding(3).background(Color.well, in: RoundedRectangle(cornerRadius: 9)).dynamicTypeSize(...DynamicTypeSize.accessibility1)
  }
}
struct Switch: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Button {
      configuration.isOn.toggle()
    } label: {
      HStack {
        configuration.label
        Spacer(minLength: 12)
        Capsule().fill(configuration.isOn ? Color.ink : .past).frame(width: 48, height: 28)
          .overlay(alignment: configuration.isOn ? .trailing : .leading) {
            Circle().fill(configuration.isOn ? Color.ground : .dim).padding(2)
          }
      }.contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityRepresentation {
      Toggle(isOn: configuration.$isOn) { configuration.label }
    }
  }
}
protocol PageTab: Hashable, CaseIterable { var title: String { get } }
// Scrolling page with the text tab bar.
struct Page<Tab: PageTab, Content: View>: View {
  @Binding var tab: Tab
  @ViewBuilder let content: Content
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) { content }.padding(.horizontal, 22)
        .padding(.top, 12).padding(.bottom, 24).frame(maxWidth: .infinity, alignment: .leading)
    }.background(Color.ground).safeAreaInset(edge: .bottom, spacing: 0) {
      VStack(spacing: 0) {
        Rule()
        HStack(spacing: 0) {
          ForEach(Array(Tab.allCases), id: \.self) { item in
            Button {
              tab = item
            } label: {
              Text(item.title).font(.subheadline.weight(item == tab ? .bold : .medium))
                .foregroundStyle(item == tab ? Color.ink : .dim)
                .frame(maxWidth: .infinity, minHeight: 50).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(item == tab ? .isSelected : [])
              .accessibilityIdentifier("tab-\(item)")
          }
        }.padding(.horizontal, 20).dynamicTypeSize(...DynamicTypeSize.accessibility1)
      }.background(Color.ground)
    }
  }
}
