import AppKit

/// 部品を作ってつなぐ。機能ごとの状態（Model）、カレンダーの小窓、設定の窓、メニューバーの ⌘。
///
/// ここには動きを書かない。⌘ の見た目とクリックは `StatusItemController`、右クリックのメニューは
/// `StatusMenu`、それぞれの機能はそれぞれのフォルダにある。
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // 起動が済んでから作る（下の applicationDidFinishLaunching）。`!` は「使うときには
    // 必ず入っている」という約束で、入っていなければそこで落ちる。
    private var model: AppModel!
    private var input: InputModel!
    private var windows: WindowModel!
    private var trackpad: TrackpadModel!
    private var mirror: MirrorModel!
    private var calendarModel: CalendarModel!
    private var habits: HabitModel!
    private var monitor: MonitorModel!
    private var calendar: CalendarController!
    private var settings: SettingsWindow!
    private var statusItem: StatusItemController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = EditMenu.make()

        windows = WindowModel()
        trackpad = TrackpadModel()
        input = InputModel()
        model = AppModel()
        // ⌘ の見張りも、ドラッグとトラックパッドの見張りも、アクセシビリティの許可が下りてから始める。
        // 許可を見ているのは AppModel なので、下りたらここから3つに伝える。
        model.onTrusted = { [unowned self] in
            input.startWatching()
            windows.trustGranted()
            trackpad.trustGranted()
        }
        model.startCheckingTrust()

        mirror = MirrorModel()
        calendarModel = CalendarModel()
        habits = HabitModel()
        monitor = MonitorModel()
        calendar = CalendarController(model: calendarModel, habits: habits)
        settings = SettingsWindow(
            model: model, input: input, windows: windows, trackpad: trackpad, mirror: mirror, calendar: calendarModel,
            habits: habits, monitor: monitor
        )
        // 小窓はメニューと同じ階層にいて、設定の窓の上に残ってしまうので、閉じてから開く。
        habits.onEdit = { [unowned self] in
            calendar.hide()
            settings.showHabits()
        }
        let menu = StatusMenu(model: model, windows: windows, mirror: mirror, monitor: monitor, settings: settings)
        statusItem = StatusItemController(model: model, input: input, monitor: monitor, calendar: calendar, menu: menu)
    }
}
