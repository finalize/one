import AppKit
import SwiftUI

/// 設定の窓。上にアイコン付きのタブが並ぶ、システム設定の各アプリでおなじみの形。
///
/// タブは `NSTabViewController` の `.toolbar` の形で組む。SwiftUI の `Settings` シーンが
/// 裏でしていることと同じで、見た目も同じになる。各タブの中身は SwiftUI のまま
/// （機能ごとのフォルダの `…Settings.swift`）、`NSHostingController` で包んで載せる。
@MainActor
final class SettingsWindow {
    private let model: AppModel
    private let input: InputModel
    private let windows: WindowModel
    private let trackpad: TrackpadModel
    private let mirror: MirrorModel
    private let calendar: CalendarModel
    private let habits: HabitModel
    private let monitor: MonitorModel
    /// 閉じても捨てずに持っておく。次に `show()` で開いたとき、前に見ていたタブのまま出る。
    private var window: NSWindow?

    init(
        model: AppModel, input: InputModel, windows: WindowModel, trackpad: TrackpadModel, mirror: MirrorModel,
        calendar: CalendarModel, habits: HabitModel, monitor: MonitorModel
    ) {
        self.model = model
        self.input = input
        self.windows = windows
        self.trackpad = trackpad
        self.mirror = mirror
        self.calendar = calendar
        self.habits = habits
        self.monitor = monitor
    }

    func show() {
        // カレンダーの許可や一覧は、システム設定やカレンダー.app で変わっているかもしれない。
        calendar.refresh()
        let window = window ?? makeWindow()
        self.window = window
        // One はふだん前面のアプリではない。前に出さないと、窓が前にいるアプリの窓の
        // 後ろに隠れる（SwiftUI の Settings で開いていたころに確かめた）。
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func showHabits() {
        show()
        guard let tabs = window?.contentViewController as? NSTabViewController,
              let index = tabs.tabViewItems.firstIndex(where: { $0.label == Self.habitsLabel }) else { return }
        tabs.selectedTabViewItemIndex = index
    }

    private static let habitsLabel = "習慣"

    private func makeWindow() -> NSWindow {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        tabs.addTabViewItem(page("一般", "gearshape", GeneralSettings(model: model, calendar: calendar)))
        tabs.addTabViewItem(page("英かな", "command", InputSettings(input: input)))
        tabs.addTabViewItem(page("ウィンドウ", "uiwindow.split.2x1", WindowSettings(windows: windows)))
        tabs.addTabViewItem(page("トラックパッド", "rectangle.and.hand.point.up.left", TrackpadSettings(trackpad: trackpad)))
        tabs.addTabViewItem(page("鏡", "web.camera", MirrorSettings(mirror: mirror)))
        tabs.addTabViewItem(page("カレンダー", "calendar", CalendarSettings(model: model, calendar: calendar)))
        tabs.addTabViewItem(page(Self.habitsLabel, "checkmark.circle", HabitSettings(habits: habits, calendar: calendar.calendar)))
        tabs.addTabViewItem(page("モニタ", "gauge.with.dots.needle.33percent", MonitorSettings(monitor: monitor)))

        let window = NSWindow(contentViewController: tabs)
        // 大きさは中身が決める。端を掴んで変えられないように、resizable を外す。
        window.styleMask = [.titled, .closable]
        window.title = tabs.tabViewItems.first?.label ?? ""
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    private func page(_ label: String, _ symbol: String, _ content: some View) -> NSTabViewItem {
        let host = NSHostingController(rootView: content.settingsPage())
        // SwiftUI の中身の大きさを、窓の大きさの手がかり（preferredContentSize）として外へ伝える。
        host.sizingOptions = [.preferredContentSize]
        // 窓の題は、選んだタブの中身の題になる。無いと「Untitled」になる。
        host.title = label
        let item = NSTabViewItem(viewController: host)
        item.label = label
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        return item
    }
}
