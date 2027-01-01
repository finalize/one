import SwiftUI

struct HabitSettings: View {
    let habits: HabitModel
    let calendar: Calendar

    @State private var newName = ""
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

            Section {
                ForEach(habits.book.habits) { habit in
                    row(habit)
                }
                HStack {
                    TextField("新しい習慣", text: $newName, prompt: Text("新しい習慣（読書、運動など）"))
                        .labelsHidden()
                        .onSubmit(add)
                    Button("足す", action: add)
                        .disabled(trimmedNewName.isEmpty)
                }
            } footer: {
                Text("する曜日を選ぶ。全部外すと休みになり、それまでの記録は残る。曜日を変えても、過ぎた日の達成や連続は変わらない。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .alert("「\(removing?.name ?? "")」を消しますか？", isPresented: isConfirmingRemoval, presenting: removing) { habit in
            Button("消す", role: .destructive) { habits.remove(habit.id) }
            Button("やめる", role: .cancel) {}
        } message: { _ in
            Text("これまでの記録も消える。記録を残してやめるなら、曜日を全部外す。")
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
            Button { removing = habit } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("消す")
        }
    }

    private var trimmedNewName: String { newName.trimmingCharacters(in: .whitespaces) }

    private func add() {
        guard !trimmedNewName.isEmpty else { return }
        habits.add(name: trimmedNewName)
        newName = ""
    }

    private var isConfirmingRemoval: Binding<Bool> {
        Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })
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
