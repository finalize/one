import Foundation

// 習慣の判定（Habit）・タイルの並び（HabitTiles）・保存（HabitStore）を確かめる。
//
// 実装より先に、下の決めごとだけから書いた。落ちたら期待値ではなく実装を疑う。
// 時間帯も今日も引数で渡すので、この Mac の設定にも今の時刻にも依らない。
// 保存は一時フォルダに書く。本物の記録には触らない。
//
// 決めごと（テスト名の先頭の [n] がこの番号）
//  1. 日は、その時間帯での暦の日。時刻は持たない。「2027-01-01」の形で書く。
//  2. 曜日は Calendar の .weekday と同じ数（1 が日曜、7 が土曜）。
//  3. 習慣は作った日から始まる。それより前の日には出ない。
//  4. 出るのは、選んだ曜日の日だけ。
//  5. 曜日を変えると、変えた日から効く。それより前の日は、前の曜日のまま。
//  6. 曜日を全部外すと休みになる。前の日の記録は残る。
//  7. やった日は、する日でなくなっても出す。
//  8. 押すと付き、もう一度押すと外れる。先の日と、出ていない日には付かない。
//  9. 連続は、その日から前へ、やった日を数える。休みの曜日では途切れず、する日にやっていないと途切れる。
// 10. 今日まだやっていないだけでは途切れない。過ぎた日なら途切れる。
// 11. 達成度は、その日に出ている習慣のうち、やった数。1つも出ていない日は無し。
// 12. 保存は JSON。人が読める日付で、日の順に並ぶ。読み戻すと同じになる。
// 13. ファイルが無ければ空。読めないファイルは上書きせず、別の名前で残す。
// 14. やめたい習慣は、する日には何もしなくても守れたことになる。押すと、やってしまった日になる。
// 15. やめたい習慣の連続は、やっていない日を数える。今日も数える。やってしまうと途切れる。
// 16. 種類の無い記録（はじめの版のファイル）は、続けたい習慣として読む。
// 17. 一覧は、続けたい習慣が先、やめたい習慣があと。
// 18. タイルの濃さは 0〜4。守れた割合を4段に切り上げ、いちばん濃い 4 は全部守れた日だけ。
// 19. 習慣1つのタイルは、守れたら 4、続けたい習慣をしていない日は 0、やめたい習慣をやってしまった日は別の印。
// 20. タイルは週ごとの列で、最後の列が今日の週。週の始まりの曜日から並び、今日で終わる。

private var failures = 0

private func check<T: Equatable>(_ name: String, _ actual: T, _ expected: T) {
    let ok = actual == expected
    if !ok { failures += 1 }
    print("\(ok ? "PASS" : "FAIL")  \(name)  期待=\(expected) 実際=\(actual)")
}

/// 「2027-01-01」から日を作る。2027年1月1日は金曜。
private func day(_ text: String) -> HabitDay { HabitDay(text)! }

/// `first` から続く日のうち、習慣が出る日を「●」、出ない日を「・」で並べる。
private func listed(_ habit: Habit, from first: String, count: Int) -> String {
    var d = day(first)
    var line = ""
    for _ in 0..<count {
        line += habit.isListed(on: d) ? "●" : "・"
        d = d.next
    }
    return line
}

private func habit(
    _ name: String = "読書", _ kind: Habit.Kind = .build, from first: String, weekdays: Set<Int> = Habit.everyDay, done: [HabitDay] = []
) -> Habit {
    var h = Habit(name: name, kind: kind, from: day(first), weekdays: weekdays)
    for d in done { h.toggle(on: d, today: day("2099-12-31")) }
    return h
}

private let sunday = 1, monday = 2, tuesday = 3, wednesday = 4, friday = 6

@main
struct HabitTests {
    static func main() throws {
        days()
        schedule()
        toggle()
        streak()
        progress()
        quitting()
        tiles()
        weeks()
        try store()
        try firstVersionFile()

        print(failures == 0 ? "\nすべて通った" : "\n\(failures) 件失敗")
        exit(failures == 0 ? 0 : 1)
    }

    static func days() {
        let tokyo = TimeZone(identifier: "Asia/Tokyo")!
        let newYork = TimeZone(identifier: "America/New_York")!
        // 2026-12-31 15:00 UTC = 東京の 2027-01-01 0:00 = ニューヨークの 2026-12-31 10:00
        let instant = Date(timeIntervalSince1970: 1_798_729_200)

        check("[1] 東京の 0:00 ちょうどは、その日", HabitDay(instant, timeZone: tokyo).text, "2027-01-01")
        check("[1] その1秒前は、前の日", HabitDay(instant.addingTimeInterval(-1), timeZone: tokyo).text, "2026-12-31")
        check("[1] 同じ瞬間でも、ニューヨークではまだ前の日", HabitDay(instant, timeZone: newYork).text, "2026-12-31")
        check("[1] 1970年より前も、切り捨てで前の日になる", HabitDay(Date(timeIntervalSince1970: -1), timeZone: .gmt).text, "1969-12-31")
        for text in ["きのう", "2027-02-30", "2027-1-1", "2027-01-01xyz"] {
            check("[1] 決まった形の、暦にある日付でなければ読まない（\(text)）", HabitDay(text), nil)
        }
        check("[1] うるう日の次は 3月1日", day("2028-02-29").next.text, "2028-03-01")
        check("[1] 1月1日の前は、前の年の大晦日", day("2027-01-01").previous.text, "2026-12-31")

        // 性質: 夏時間のある時間帯で、2026〜2028 年の毎日。Calendar を別の実装として照らす。
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = newYork
        var midnight = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        var wrong: [String] = []
        for _ in 0..<1096 {
            let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: midnight)
            let text = String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
            let next = calendar.date(byAdding: .day, value: 1, to: midnight)!
            let first = HabitDay(midnight, timeZone: newYork)
            let last = HabitDay(next.addingTimeInterval(-1), timeZone: newYork)
            if first.text != text || last != first || first.weekday != parts.weekday! || HabitDay(text) != first {
                wrong.append(text)
            }
            midnight = next
        }
        check("[1][2] 3年ぶんのどの日も、0:00 から 23:59:59 まで同じ日で、日付と曜日が Calendar と合う", wrong, [])
    }

    static func schedule() {
        check("[3] 毎日の習慣は、作った日から出る", listed(habit(from: "2027-01-03"), from: "2027-01-01", count: 5), "・・●●●")

        let mwf = habit(from: "2027-01-03", weekdays: [monday, wednesday, friday])
        check("[4] 月水金だけの習慣（1月3日の日曜から1週間）", listed(mwf, from: "2027-01-03", count: 7), "・●・●・●・")

        var widened = habit(from: "2027-01-04", weekdays: [monday])
        widened.setWeekdays(Habit.everyDay, from: day("2027-01-13"))
        check("[5] 月曜だけから毎日に変えても、変える前の日は月曜だけのまま", listed(widened, from: "2027-01-04", count: 12), "●・・・・・・●・●●●")
        check("[5] 今の曜日は、変えたあとのもの", widened.weekdays(on: day("2027-01-13")), Habit.everyDay)
        check("[5] 変える前の日の曜日は、変える前のもの", widened.weekdays(on: day("2027-01-12")), [monday])

        var twice = habit(from: "2027-01-04")
        twice.setWeekdays([monday], from: day("2027-01-06"))
        twice.setWeekdays([wednesday], from: day("2027-01-06"))
        check("[5] 同じ日に2度変えたら、あとのほうだけが効く", listed(twice, from: "2027-01-04", count: 10), "●●●・・・・・・●")

        var back = habit(from: "2027-01-04")
        let before = back
        back.setWeekdays([monday], from: day("2027-01-06"))
        back.setWeekdays(Habit.everyDay, from: day("2027-01-06"))
        check("[5] 同じ日のうちに元へ戻したら、変えなかったのと同じ", back, before)

        var paused = habit(from: "2027-01-04", done: HabitTests.run("2027-01-04", 2))
        paused.setWeekdays([], from: day("2027-01-06"))
        check("[6] 曜日を全部外すと、その日から出ない。前の日には出る", listed(paused, from: "2027-01-04", count: 5), "●●・・・")
        check("[6] 休みにしても、前の記録は残る", paused.isAchieved(on: day("2027-01-05")), true)

        var changedAfterDone = habit(from: "2027-01-04", done: [day("2027-01-06")])
        changedAfterDone.setWeekdays([monday], from: day("2027-01-06"))
        check("[7] やったあとで、その曜日を外しても、やった日には出る", listed(changedAfterDone, from: "2027-01-04", count: 5), "●●●・・")

        var fresh = habit(from: "2027-01-04")
        fresh.setWeekdays([], from: day("2027-01-04"))
        fresh.setWeekdays([tuesday], from: day("2027-01-04"))
        check("[5] 作った日に曜日を全部外してから選び直せる", listed(fresh, from: "2027-01-04", count: 4), "・●・・")
    }

    static func toggle() {
        let today = day("2027-01-06")
        var h = habit(from: "2027-01-04", weekdays: [monday, wednesday, friday])

        h.toggle(on: today, today: today)
        check("[8] 押すと付く", h.isAchieved(on: today), true)
        h.toggle(on: today, today: today)
        check("[8] もう一度押すと外れる", h.isAchieved(on: today), false)
        h.toggle(on: day("2027-01-04"), today: today)
        check("[8] 過ぎた日にも付けられる", h.isAchieved(on: day("2027-01-04")), true)
        h.toggle(on: day("2027-01-08"), today: today)
        check("[8] 先の日には、する曜日でも付かない", h.isAchieved(on: day("2027-01-08")), false)
        h.toggle(on: day("2027-01-05"), today: today)
        check("[8] する日でない曜日には付かない", h.isAchieved(on: day("2027-01-05")), false)
        h.toggle(on: day("2027-01-01"), today: today)
        check("[8] 作る前の日には付かない", h.isAchieved(on: day("2027-01-01")), false)
    }

    /// `first` から続く `count` 日。
    static func run(_ first: String, _ count: Int) -> [HabitDay] {
        var result = [day(first)]
        while result.count < count { result.append(result.last!.next) }
        return result
    }

    static func streak() {
        let today = day("2027-01-08")  // 金曜

        let five = habit(from: "2027-01-01", done: run("2027-01-04", 5))
        check("[9] 今日まで5日続けてやった", five.streak(endingOn: today, today: today), 5)
        check("[9] 途中の日から見ると、その日までの3日", five.streak(endingOn: day("2027-01-06"), today: today), 3)
        check("[9] 一度もやっていなければ 0", habit(from: "2027-01-01").streak(endingOn: today, today: today), 0)

        let gap = habit(from: "2027-01-01", done: run("2027-01-02", 3) + run("2027-01-06", 3))
        check("[9] 1月5日にやっていないので、そこで途切れて3日", gap.streak(endingOn: today, today: today), 3)

        let notYet = habit(from: "2027-01-01", done: run("2027-01-04", 4))
        check("[10] 今日まだでも、きのうまでの4日は途切れない", notYet.streak(endingOn: today, today: today), 4)
        check("[10] 日が変わると、やらなかった日として途切れる", notYet.streak(endingOn: today, today: today.next), 0)
        check("[10] 今日もきのうもまだなら、きのうで途切れている", notYet.streak(endingOn: today.next, today: today.next), 0)

        // 1月4日(月) 6日(水) 8日(金) 11日(月)
        let mwf = habit(from: "2027-01-04", weekdays: [monday, wednesday, friday], done: HabitTests.days4)
        check("[9] 月水金の習慣は、間の休みでは途切れない", mwf.streak(endingOn: day("2027-01-11"), today: day("2027-01-11")), 4)
        check("[9] 休みの日から見ても、続いている", mwf.streak(endingOn: day("2027-01-12"), today: day("2027-01-12")), 4)
        check("[9] 次のする日を飛ばすと途切れる", mwf.streak(endingOn: day("2027-01-14"), today: day("2027-01-14")), 0)

        var widened = mwf
        widened.setWeekdays(Habit.everyDay, from: day("2027-01-12"))
        check("[5][9] 月水金から毎日に変えても、それまでの連続は消えない", widened.streak(endingOn: day("2027-01-12"), today: day("2027-01-12")), 4)

        var restarted = habit(from: "2027-01-04", done: [day("2027-01-04")])
        restarted.setWeekdays([], from: day("2027-01-04"))
        restarted.setWeekdays(Habit.everyDay, from: day("2027-01-05"))
        restarted.toggle(on: day("2027-01-05"), today: day("2027-01-05"))
        check("[7][9] 足した日にやってから休みにし、翌日に再開しても、2日連続", restarted.streak(endingOn: day("2027-01-05"), today: day("2027-01-05")), 2)

        var narrowed = five
        narrowed.setWeekdays([friday], from: today)
        check("[5][9] 毎日から金曜だけに変えても、それまでの連続は減らない", narrowed.streak(endingOn: today, today: today), 5)
    }

    static let days4 = ["2027-01-04", "2027-01-06", "2027-01-08", "2027-01-11"].map(day)

    static func progress() {
        let monday4 = day("2027-01-04"), tuesday5 = day("2027-01-05"), sunday3 = day("2027-01-03")
        let book = HabitBook(habits: [
            habit("読書", from: "2027-01-04", done: [monday4, tuesday5]),
            habit("運動", from: "2027-01-04", weekdays: [monday], done: [monday4]),
            habit("日記", from: "2027-01-04"),
        ])
        check("[11] 月曜は3つのうち2つ", book.progress(on: monday4), HabitBook.Progress(done: 2, total: 3))
        check("[11] 火曜は、月曜だけの運動を数えず、2つのうち1つ", book.progress(on: tuesday5), HabitBook.Progress(done: 1, total: 2))
        check("[11] やっていない日は、無しではなく 0", book.progress(on: day("2027-01-06")), HabitBook.Progress(done: 0, total: 2))
        check("[11] 作る前の日は無し", book.progress(on: sunday3), nil)
        check("[11] 習慣が1つも無ければ無し", HabitBook().progress(on: monday4), nil)
        check("[11] 全部やった日", HabitBook(habits: [book.habits[0]]).progress(on: monday4)?.isComplete, true)
        check("[11] 1つ残っている日", book.progress(on: monday4)?.isComplete, false)
    }

    static func quitting() {
        let today = day("2027-01-08")  // 金曜

        var smoking = habit("たばこ", .quit, from: "2027-01-04")
        check("[14] 何もしなくても、今日は守れている", smoking.isAchieved(on: today), true)
        check("[14] 開かなかった過ぎた日も、守れている", smoking.isAchieved(on: day("2027-01-05")), true)
        check("[14] 足す前の日は、守れた日に数えない", smoking.isAchieved(on: day("2027-01-03")), false)
        check("[15] 足した日から今日まで5日やっていない", smoking.streak(endingOn: today, today: today), 5)

        smoking.toggle(on: day("2027-01-06"), today: today)
        check("[14] 押すと、やってしまった日になる", smoking.isAchieved(on: day("2027-01-06")), false)
        check("[14] やってしまった日も、一覧には出す", smoking.isListed(on: day("2027-01-06")), true)
        check("[15] やってしまった日のあと、2日やっていない", smoking.streak(endingOn: today, today: today), 2)
        check("[15] やってしまった日から見ると 0", smoking.streak(endingOn: day("2027-01-06"), today: today), 0)
        smoking.toggle(on: day("2027-01-06"), today: today)
        check("[14] もう一度押すと、守れた日に戻る", smoking.streak(endingOn: today, today: today), 5)

        smoking.toggle(on: today, today: today)
        check("[15] 今日やってしまったら、今日で途切れる", smoking.streak(endingOn: today, today: today), 0)

        smoking.toggle(on: today.next, today: today)
        check("[14] 先の日には付けられない", smoking.streak(endingOn: today.next, today: today.next), 1)

        // 平日だけ飲まない。1月8日は金曜、9日と10日は週末、11日は月曜
        let weekdaysOnly = habit("お酒", .quit, from: "2027-01-08", weekdays: [2, 3, 4, 5, 6])
        check("[15] 週末は数えず、途切れもしない", weekdaysOnly.streak(endingOn: day("2027-01-11"), today: day("2027-01-11")), 2)
        check("[14] 休みの曜日は、守れた日に数えない", weekdaysOnly.isAchieved(on: day("2027-01-09")), false)

        var changed = habit("お酒", .quit, from: "2027-01-04", done: [day("2027-01-06")])
        changed.setWeekdays([monday], from: day("2027-01-06"))
        check("[15] やってしまった日の曜日をあとで外しても、その日で途切れる", changed.streak(endingOn: day("2027-01-11"), today: day("2027-01-11")), 1)

        let mixed = HabitBook(habits: [smoking, habit("読書", from: "2027-01-04"), habit("夜更かし", .quit, from: "2027-01-04"), habit("運動", from: "2027-01-04")])
        check("[17] 続けたい習慣が先、やめたい習慣があと。中では足した順", mixed.listed(on: today).map(\.name), ["読書", "運動", "たばこ", "夜更かし"])
        check("[11][14] 達成度には、守れたやめたい習慣も数える", mixed.progress(on: day("2027-01-05")), HabitBook.Progress(done: 2, total: 4))
    }

    static func tiles() {
        let monday4 = day("2027-01-04")
        /// `total` 個のうち `done` 個をやった日の濃さ。
        func level(_ done: Int, of total: Int) -> HabitBook.Tile {
            HabitBook(habits: (0..<total).map { habit(from: "2027-01-04", done: $0 < done ? [monday4] : []) }).tile(for: nil, on: monday4)
        }
        let table: [(done: Int, total: Int, level: Int)] = [
            (0, 3, 0), (1, 5, 1), (1, 4, 1), (1, 3, 2), (1, 2, 2), (3, 5, 3), (3, 4, 3), (4, 5, 3), (9, 10, 3), (1, 1, 4), (5, 5, 4),
        ]
        for row in table {
            check("[18] \(row.total)個のうち\(row.done)個", level(row.done, of: row.total), .level(row.level))
        }

        let reading = habit("読書", from: "2027-01-04", weekdays: [monday, tuesday], done: [monday4])
        let smoking = habit("たばこ", .quit, from: "2027-01-04", done: [monday4])
        let book = HabitBook(habits: [reading, smoking])
        check("[18] 習慣の出ない日は、0 とは別", book.tile(for: nil, on: day("2027-01-03")), HabitBook.Tile.none)
        check("[19] 続けたい習慣をやった日", book.tile(for: reading.id, on: monday4), .level(4))
        check("[19] 続けたい習慣をしていない日", book.tile(for: reading.id, on: day("2027-01-05")), .level(0))
        check("[19] 続けたい習慣の休みの日", book.tile(for: reading.id, on: day("2027-01-06")), HabitBook.Tile.none)
        check("[19] やめたい習慣をやってしまった日", book.tile(for: smoking.id, on: monday4), .slipped)
        check("[19] やめたい習慣を守れた日", book.tile(for: smoking.id, on: day("2027-01-05")), .level(4))
        check("[19] 消した習慣を選んだままなら、全部を合わせたものを出す", book.tile(for: UUID(), on: monday4), book.tile(for: nil, on: monday4))
    }

    static func weeks() {
        let wednesday6 = day("2027-01-06")
        let tiles = HabitTiles(endingOn: wednesday6, firstWeekday: sunday, count: 3)
        check("[20] 日曜始まりの3週。最後の週は水曜の今日で終わる", tiles.weeks.map { $0.map(\.text) }, [
            ["2026-12-20", "2026-12-21", "2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25", "2026-12-26"],
            ["2026-12-27", "2026-12-28", "2026-12-29", "2026-12-30", "2026-12-31", "2027-01-01", "2027-01-02"],
            ["2027-01-03", "2027-01-04", "2027-01-05", "2027-01-06"],
        ])
        check("[20] 月の名前は、1日のある週に付ける", tiles.months.map { "\($0.week):\($0.month)" }, ["1:1"])

        var wrong: [String] = []
        for first in 1...7 {
            var today = day("2027-01-01")
            for _ in 0..<14 {
                let weeks = HabitTiles(endingOn: today, firstWeekday: first, count: 53).weeks
                let all = weeks.flatMap { $0 }
                let isContinuous = zip(all, all.dropFirst()).allSatisfy { $0.next == $1 }
                if weeks.count != 53 || all.last != today || !isContinuous
                    || !weeks.allSatisfy({ $0.first?.weekday == first }) || !weeks.dropLast().allSatisfy({ $0.count == 7 }) {
                    wrong.append("週の始まり\(first) 今日\(today.text)")
                }
                today = today.next
            }
        }
        check("[20] どの曜日始まり・どの曜日の今日でも、53週が1日ずつ続いて今日で終わる", wrong, [])

        for zone in ["Asia/Tokyo", "America/New_York", "Pacific/Auckland"].map({ TimeZone(identifier: $0)! }) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            let mismatched = run("2026-01-01", 1096).filter { d in
                let start = d.start(in: calendar)
                return calendar.startOfDay(for: start) != start || HabitDay(start, timeZone: zone) != d
            }
            check("[20] タイルの日は、月の表と同じその日の 0:00 に戻せる（\(zone.identifier)、3年ぶん）", mismatched.map(\.text), [])
        }
    }

    static func firstVersionFile() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "HabitTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = HabitStore(file: folder.appending(path: "habits.json"))
        try Data("""
        {"habits":[{"id":"00000000-0000-0000-0000-000000000001","name":"読書","done":["2027-01-04"],
        "schedule":[{"from":"2027-01-04","weekdays":[1,2,3,4,5,6,7]}]}]}
        """.utf8).write(to: store.file)

        let habit = (try? store.load())?.habits.first
        check("[16] 種類の無い記録も読める", habit?.name, "読書")
        check("[16] 続けたい習慣になる", habit?.kind, .build)
        check("[16] やった日はそのまま", habit?.isAchieved(on: day("2027-01-04")), true)
        check("[16] やっていない日を、守れたことにしない", habit?.isAchieved(on: day("2027-01-05")), false)
    }

    static func store() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appending(path: "HabitTests-\(UUID().uuidString)")
        defer { try? files.removeItem(at: folder) }
        let store = HabitStore(file: folder.appending(path: "sub/habits.json"))

        check("[13] ファイルが無ければ空", try? store.load(), HabitBook())

        var reading = Habit(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, name: "読書", from: day("2027-01-04"), weekdays: [friday, monday])
        for text in ["2027-01-11", "2027-01-04", "2027-01-08"] { reading.toggle(on: day(text), today: day("2027-01-11")) }
        reading.setWeekdays([sunday], from: day("2027-01-12"))
        let book = HabitBook(habits: [reading, habit("たばこ", .quit, from: "2027-01-04", done: [day("2027-01-05")])])
        try store.save(book)
        check("[12] フォルダが無くても作って保存し、読み戻すと同じ", try store.load(), book)

        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: store.file)) as! [String: Any]
        let first = (root["habits"] as! [[String: Any]])[0]
        check("[12] 名前はそのまま", first["name"] as? String, "読書")
        check("[12] やった日は、日の順の日付", first["done"] as? [String], ["2027-01-04", "2027-01-08", "2027-01-11"])
        let schedule = first["schedule"] as! [[String: Any]]
        check("[12] 曜日は、いつからかと組で残る（いつから）", schedule.map { $0["from"] as? String }, ["2027-01-04", "2027-01-12"])
        check("[12] 曜日は、いつからかと組で残る（曜日の順）", schedule.map { $0["weekdays"] as? [Int] }, [[2, 6], [1]])

        try store.save(HabitBook())
        check("[12] 上書きすると、前の中身は残らない", try store.load(), HabitBook())

        let broken = Data("{ これは JSON ではない".utf8)
        try broken.write(to: store.file)
        var refused = false
        do { _ = try store.load() } catch { refused = true }
        check("[13] 読めないファイルは、空とは区別して失敗にする", refused, true)
        let kept = try store.setAside()
        check("[13] 別の名前に移すと、中身はそのまま残る", try Data(contentsOf: kept), broken)
        check("[13] 移したあとは、空から始められる", try? store.load(), HabitBook())

        let brokenAgain = Data("また壊れた".utf8)
        try brokenAgain.write(to: store.file)
        let keptAgain = try? store.setAside()
        check("[13] 2度目に移しても、1度目に残したものを消さない", try Data(contentsOf: kept), broken)
        check("[13] 2度目に残したものも読める", keptAgain.flatMap { try? Data(contentsOf: $0) }, brokenAgain)
    }
}
