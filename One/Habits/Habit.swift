import Foundation

/// 暦の1日。`Date`（瞬間）で記録すると、時間帯の違う国で開いたときに、やった日が隣の日へずれる。
struct HabitDay: Hashable, Comparable {
    /// 1970年1月1日が 0。
    private let number: Int

    private init(number: Int) { self.number = number }

    init(_ date: Date, timeZone: TimeZone) {
        let local = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
        number = Int((local / Self.secondsPerDay).rounded(.down))
    }

    /// 「2027-01-01」の形。
    init?(_ text: String) {
        guard let date = try? Date(text, strategy: Self.format) else { return nil }
        self.init(date, timeZone: .gmt)
        // 読み取りは「2027-02-30」を3月2日に直し、後ろの余計な字も読み飛ばす。別の日として保存し直さない。
        guard self.text == text else { return nil }
    }

    var text: String { Date(timeIntervalSince1970: Double(number) * Self.secondsPerDay).formatted(Self.format) }

    /// `Calendar` の `.weekday` と同じ数え方で、1 が日曜、7 が土曜。
    var weekday: Int {
        let daysSinceSunday = (number + Self.epochDaysSinceSunday) % 7
        return (daysSinceSunday + 7) % 7 + 1
    }

    var previous: HabitDay { HabitDay(number: number - 1) }
    var next: HabitDay { HabitDay(number: number + 1) }

    static func < (a: HabitDay, b: HabitDay) -> Bool { a.number < b.number }

    private static let secondsPerDay = 86_400.0
    /// 1970年1月1日は木曜で、日曜から4日。
    private static let epochDaysSinceSunday = 4
    private static let format = Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day()
}

extension HabitDay: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let day = HabitDay(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "日付として読めない: \(text)")
        }
        self = day
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}

struct Habit: Identifiable, Equatable {
    struct Schedule: Equatable {
        let from: HabitDay
        let weekdays: Set<Int>
    }

    static let everyDay = Set(1...7)

    let id: UUID
    var name: String
    /// 古い順。今の曜日だけを持つと、月水金から毎日に変えたとたん、過ぎた火曜や木曜で連続が途切れる。
    private var schedule: [Schedule]
    private var done: Set<HabitDay> = []

    init(id: UUID = UUID(), name: String, from day: HabitDay, weekdays: Set<Int> = everyDay) {
        self.id = id
        self.name = name
        schedule = [Schedule(from: day, weekdays: weekdays)]
    }

    func weekdays(on day: HabitDay) -> Set<Int> {
        schedule.last { $0.from <= day }?.weekdays ?? []
    }

    mutating func setWeekdays(_ weekdays: Set<Int>, from day: HabitDay) {
        schedule.removeAll { $0.from >= day }
        if self.weekdays(on: day) != weekdays {
            schedule.append(Schedule(from: day, weekdays: weekdays))
        }
    }

    func isDone(on day: HabitDay) -> Bool { done.contains(day) }

    func isListed(on day: HabitDay) -> Bool { isDue(on: day) || isDone(on: day) }

    private func isDue(on day: HabitDay) -> Bool { weekdays(on: day).contains(day.weekday) }

    mutating func toggle(on day: HabitDay, today: HabitDay) {
        guard day <= today, isListed(on: day) else { return }
        if done.remove(day) == nil { done.insert(day) }
    }

    func streak(endingOn day: HabitDay, today: HabitDay) -> Int {
        guard let oldest = done.min() else { return 0 }
        var count = 0
        var current = day
        while current >= oldest {
            if isDone(on: current) {
                count += 1
            } else if isDue(on: current), current != today {
                break
            }
            current = current.previous
        }
        return count
    }
}

extension Habit: Codable {
    private enum CodingKeys: String, CodingKey { case id, name, schedule, done }

    /// `Set` のまま書くと、保存するたびに並びが変わって読み比べられない。
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(schedule, forKey: .schedule)
        try container.encode(done.sorted(), forKey: .done)
    }
}

extension Habit.Schedule: Codable {
    private enum CodingKeys: String, CodingKey { case from, weekdays }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(from, forKey: .from)
        try container.encode(weekdays.sorted(), forKey: .weekdays)
    }
}

struct HabitBook: Codable, Equatable {
    struct Progress: Equatable {
        let done: Int
        let total: Int

        var isComplete: Bool { done == total }
    }

    var habits: [Habit] = []

    func listed(on day: HabitDay) -> [Habit] { habits.filter { $0.isListed(on: day) } }

    /// 習慣が1つも出ていない日は nil。「1つもやっていない」（0）とは分ける。
    func progress(on day: HabitDay) -> Progress? {
        let listed = listed(on: day)
        guard !listed.isEmpty else { return nil }
        return Progress(done: listed.filter { $0.isDone(on: day) }.count, total: listed.count)
    }
}
