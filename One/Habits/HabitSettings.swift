import SwiftUI

struct HabitSettings: View {
    let habits: HabitModel
    let calendar: Calendar

    @State private var removing: Habit?

    var body: some View {
        Form {
            if let problem = habits.problem {
                Section {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }
            }

            HabitSection(
                habits: habits, kind: .build, calendar: calendar, title: "続けたい習慣", prompt: "読書、運動など",
                footer: "やった日に印を付ける。選ばない曜日は休みで、連続は途切れない。全部外すと休みになり、記録は残る。",
                remove: { removing = $0 }
            )
            HabitSection(
                habits: habits, kind: .quit, calendar: calendar, title: "やめたい習慣", prompt: "夜更かし、間食など",
                footer: "選んだ曜日は、何もしなくてもチェックが入る。やってしまった日だけ、押して外す。",
                remove: { removing = $0 }
            )
        }
        .alert("「\(removing?.name ?? "")」を消しますか？", isPresented: isConfirmingRemoval, presenting: removing) { habit in
            Button("消す", role: .destructive) { habits.remove(habit.id) }
            Button("やめる", role: .cancel) {}
        } message: { _ in
            Text("これまでの記録も消える。記録を残したまま休むなら、曜日を全部外す。")
        }
    }

    private var isConfirmingRemoval: Binding<Bool> {
        Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })
    }
}

private struct HabitSection: View {
    let habits: HabitModel
    let kind: Habit.Kind
    let calendar: Calendar
    let title: String
    let prompt: String
    let footer: String
    let remove: (Habit) -> Void

    @State private var newName = ""

    var body: some View {
        Section {
            ForEach(habits.book.habits(kind)) { habit in
                row(habit)
            }
            HStack {
                TextField("新しい習慣", text: $newName, prompt: Text("新しい習慣（\(prompt)）"))
                    .labelsHidden()
                    .onSubmit(add)
                Button("足す", action: add)
                    .disabled(trimmedNewName.isEmpty)
            }
        } header: {
            Text(title)
        } footer: {
            Text(footer)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func row(_ habit: Habit) -> some View {
        HStack(spacing: 10) {
            TextField("名前", text: Binding(get: { habit.name }, set: { habits.rename(habit.id, to: $0) }))
                .labelsHidden()
            WeekdayPicker(
                selected: habit.weekdays(on: habits.today),
                calendar: calendar,
                set: { habits.setWeekday($0, $1, for: habit.id) }
            )
            Button { remove(habit) } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("消す")
        }
    }

    private var trimmedNewName: String { newName.trimmingCharacters(in: .whitespaces) }

    private func add() {
        guard !trimmedNewName.isEmpty else { return }
        habits.add(name: trimmedNewName, kind: kind)
        newName = ""
    }
}

private struct WeekdayPicker: View {
    let selected: Set<Int>
    let calendar: Calendar
    let set: (Int, Bool) -> Void

    var body: some View {
        HStack(spacing: 3) {
            ForEach(weekdays, id: \.self) { weekday in
                let isOn = selected.contains(weekday)
                Button { set(weekday, !isOn) } label: {
                    Text(calendar.veryShortStandaloneWeekdaySymbols[weekday - 1])
                        .font(.caption)
                        .foregroundStyle(isOn ? .white : .secondary)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(isOn ? Color.accentColor : Color.secondary.opacity(0.15)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(calendar.standaloneWeekdaySymbols[weekday - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    private var weekdays: [Int] { (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 } }
}
