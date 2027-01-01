/// タイルの並び。GitHub の草と同じく、縦が曜日、横が週。
struct HabitTiles {
    /// 週ごとの日。古い順で、最後の週は今日で終わる。
    let weeks: [[HabitDay]]

    init(endingOn today: HabitDay, firstWeekday: Int, count: Int) {
        let daysIntoWeek = (today.weekday - firstWeekday + 7) % 7
        let recent = sequence(first: today, next: \.previous).prefix((count - 1) * 7 + daysIntoWeek + 1)
        let days = Array(recent.reversed())
        weeks = stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
    }

    /// 月の名前を付ける週。
    var months: [(week: Int, month: Int)] {
        weeks.enumerated().compactMap { index, days in
            days.first(where: \.isFirstOfMonth).map { (index, $0.month) }
        }
    }
}
