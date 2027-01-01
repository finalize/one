import SwiftUI

enum HabitColor {
    static let achieved = Color.green
    static let slipped = Color.red
}

extension Habit {
    var displayName: String { name.isEmpty ? "（名前なし）" : name }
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
                        HabitRow(habit: habit, day: day, today: today) { habits.toggle(habit.id, on: day) }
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
    let day: HabitDay
    let today: HabitDay
    let toggle: () -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { isAchieved }, set: { _ in toggle() })) {
            HStack(spacing: 8) {
                Text(habit.displayName)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(note)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(hasSlipped ? AnyShapeStyle(HabitColor.slipped) : AnyShapeStyle(.secondary))
                    .fixedSize()
            }
        }
        .toggleStyle(CircleCheckStyle(off: hasSlipped ? ("xmark.circle.fill", HabitColor.slipped) : ("circle", .secondary)))
    }

    private var isFuture: Bool { day > today }
    private var isAchieved: Bool { !isFuture && habit.isAchieved(on: day) }
    private var hasSlipped: Bool { !isFuture && habit.kind == .quit && !isAchieved }

    private var note: String {
        if isFuture { return "" }
        if hasSlipped { return "やってしまった" }
        let streak = habit.streak(endingOn: day, today: today)
        switch habit.kind {
        case .build: return streak >= 2 ? "\(streak)日連続" : ""
        case .quit: return "\(streak)日やっていない"
        }
    }
}

/// 行ごと押せる丸いチェック。ただの `Button` にしないのは、VoiceOver に「オン / オフ」を読ませるため。
private struct CircleCheckStyle: ToggleStyle {
    let off: (icon: String, color: Color)
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 8) {
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : off.icon)
                    .font(.system(size: 15))
                    .foregroundStyle(configuration.isOn ? HabitColor.achieved : off.color)
                configuration.label
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
    }
}
