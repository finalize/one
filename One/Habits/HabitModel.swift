import Foundation

@MainActor
@Observable
final class HabitModel {
    /// 小窓の習慣の欄の形。
    struct Layout {
        let maxRows: Int
        let showsTiles: Bool

        /// 望ましい順。画面に収まる最初のものを使う。
        static let candidates = [true, false].flatMap { showsTiles in
            [5, 4, 3, 2, 1].map { Layout(maxRows: $0, showsTiles: showsTiles) }
        }
    }

    private(set) var book = HabitBook()
    /// 記録を読めない・保存できないわけ。
    private(set) var problem: String?
    /// 小窓の習慣の欄の行数。日を選ぶたびに変えると予定の位置がずれるので、小窓を開くときにだけ決める。
    private(set) var rows = 0
    private(set) var showsTiles = false
    /// タイルに出す習慣。nil は全部を合わせたもの。
    var tiledHabit: Habit.ID?
    /// 開くたびに変わる。タイルを、前に送った位置でなく今日の週から見せるため。
    private(set) var opening = 0

    var onEdit: (() -> Void)?

    private let store: HabitStore
    /// 読めなかったファイルを移せなかったときは保存しない。上書きすると記録が消える。
    private var canSave = true

    init(store: HabitStore = .standard) {
        self.store = store
        do {
            book = try store.load()
        } catch {
            log.error("習慣の記録を読めなかった: \(String(describing: error), privacy: .public)")
            setAsideUnreadableFile()
        }
    }

    var today: HabitDay { HabitDay(Date(), timeZone: .autoupdatingCurrent) }

    func startOpening() { opening += 1 }

    func lay(out layout: Layout) {
        showsTiles = layout.showsTiles && !book.habits.isEmpty
        guard !book.habits.isEmpty else {
            rows = 0
            return
        }
        let week = sequence(first: today, next: \.next).prefix(7)
        let most = week.map { book.listed(on: $0).count }.max() ?? 0
        rows = min(max(most, 1), layout.maxRows)
    }

    func toggle(_ id: Habit.ID, on day: HabitDay) {
        change(id) { $0.toggle(on: day, today: today) }
    }

    func add(name: String, kind: Habit.Kind) {
        book.habits.append(Habit(name: name, kind: kind, from: today))
        save()
    }

    func rename(_ id: Habit.ID, to name: String) {
        change(id) { $0.name = name }
    }

    func setWeekday(_ weekday: Int, _ isOn: Bool, for id: Habit.ID) {
        change(id) { habit in
            var weekdays = habit.weekdays(on: today)
            if isOn { weekdays.insert(weekday) } else { weekdays.remove(weekday) }
            habit.setWeekdays(weekdays, from: today)
        }
    }

    func remove(_ id: Habit.ID) {
        book.habits.removeAll { $0.id == id }
        if tiledHabit == id { tiledHabit = nil }
        save()
    }

    private func change(_ id: Habit.ID, _ body: (inout Habit) -> Void) {
        guard let index = book.habits.firstIndex(where: { $0.id == id }) else { return }
        let before = book.habits[index]
        body(&book.habits[index])
        if book.habits[index] != before { save() }
    }

    private func save() {
        guard canSave else { return }
        do {
            try store.save(book)
            problem = nil
        } catch {
            log.error("習慣の記録を保存できなかった: \(String(describing: error), privacy: .public)")
            problem = "記録を保存できなかった。\(error.localizedDescription)"
        }
    }

    private func setAsideUnreadableFile() {
        do {
            let kept = try store.setAside()
            log.notice("読めない記録を移した: \(kept.path(percentEncoded: false), privacy: .public)")
            problem = "前の記録を読めなかったので、空から始めた。前の記録は \(kept.path(percentEncoded: false)) に残してある。"
        } catch {
            log.error("読めない記録を移せなかった: \(String(describing: error), privacy: .public)")
            canSave = false
            problem = "記録を読めない。上書きしないよう、これからの記録も保存していない。\(store.file.path(percentEncoded: false)) を確かめて、One を起動し直す。"
        }
    }
}
