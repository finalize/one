import SwiftUI

enum HabitColor {
    static let done = Color.green

    static func fill(_ progress: HabitBook.Progress?) -> Color {
        guard let progress, progress.done > 0 else { return .clear }
        return done.opacity(progress.isComplete ? 0.5 : 0.2)
    }

    /// 選んでいる日は、地がアクセントの色で埋まるので、縁に出す。
    static func ring(_ progress: HabitBook.Progress?) -> Color {
        guard let progress, progress.done > 0 else { return .clear }
        return done.opacity(progress.isComplete ? 1 : 0.5)
    }
}

struct HabitList: View {
    let habits: HabitModel
    let day: HabitDay
    let today: HabitDay

    private static let rowHeight: CGFloat = 24

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: CGFloat(habits.rows) * Self.rowHeight, alignment: .top)
    }

    @ViewBuilder private var content: some View {
        let listed = habits.book.listed(on: day)
        if listed.isEmpty {
            Text("この日の習慣はありません")
                .foregroundStyle(.secondary)
                .frame(height: Self.rowHeight)
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(listed) { habit in
                        HabitRow(
                            habit: habit,
                            isDone: Binding(get: { habit.isDone(on: day) }, set: { _ in habits.toggle(habit.id, on: day) }),
                            streak: habit.streak(endingOn: day, today: today)
                        )
                        .frame(height: Self.rowHeight)
                        .disabled(day > today)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

private struct HabitRow: View {
    let habit: Habit
    @Binding var isDone: Bool
    let streak: Int

    var body: some View {
        Toggle(isOn: $isDone) {
            HStack(spacing: 8) {
                Text(habit.name.isEmpty ? "（名前なし）" : habit.name)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if streak >= 2 {
                    Text("\(streak)日連続")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .toggleStyle(CircleCheckStyle())
    }
}

/// 行ごと押せる丸いチェック。ただの `Button` にしないのは、VoiceOver に「オン / オフ」を読ませるため。
private struct CircleCheckStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 8) {
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundStyle(configuration.isOn ? HabitColor.done : .secondary)
                configuration.label
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
    }
}
