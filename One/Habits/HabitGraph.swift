import SwiftUI

struct HabitGraph: View {
    let habits: HabitModel
    let day: HabitDay
    let today: HabitDay
    let firstWeekday: Int
    let select: (HabitDay) -> Void

    @State private var hovered: HabitDay?

    private static let weekCount = 53
    private static let tile: CGFloat = 9
    fileprivate static let step: CGFloat = 11
    fileprivate static let monthsHeight: CGFloat = 13
    private static let size = CGSize(
        width: CGFloat(weekCount) * step - (step - tile), height: monthsHeight + 7 * step - (step - tile)
    )

    var body: some View {
        let tiles = HabitTiles(endingOn: today, firstWeekday: firstWeekday, count: Self.weekCount)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                picker
                Spacer(minLength: 0)
                Text(hovered.map(describe) ?? "")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(height: 18)
            ScrollView(.horizontal) {
                // 371 枚を1枚ずつ Button にすると、小窓を開くのに 0.2 秒近くかかる（Canvas は 0.02 秒ほど）。
                Canvas { context, _ in draw(tiles, in: context) }
                    .frame(width: Self.size.width, height: Self.size.height)
                    .overlay {
                        PointerArea(
                            moved: { hovered = $0.flatMap(tiles.day) },
                            clicked: { if let day = tiles.day(at: $0) { select(day) } }
                        )
                    }
            }
            .scrollIndicators(.never)
            .defaultScrollAnchor(.trailing)
            .id(habits.opening)
            .frame(height: Self.size.height)
            .accessibilityElement()
            .accessibilityLabel("習慣のタイル")
            .accessibilityValue(describe(day))
        }
    }

    private var picker: some View {
        Picker("タイルに出す習慣", selection: Binding(get: { habits.tiledHabit }, set: { habits.tiledHabit = $0 })) {
            Text("すべて").tag(Habit.ID?.none)
            ForEach(Habit.Kind.allCases, id: \.self) { kind in
                ForEach(habits.book.habits(kind)) { Text($0.displayName).tag(Optional($0.id)) }
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .buttonStyle(.borderless)
        .controlSize(.small)
        .frame(maxWidth: 130, alignment: .leading)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func draw(_ tiles: HabitTiles, in context: GraphicsContext) {
        for (week, month) in tiles.months {
            context.draw(
                Text("\(month)月").font(.system(size: 9)).foregroundStyle(.secondary),
                // 最後の週では字がタイルの右へはみ出して切れるので、右端にそろえる。
                at: CGPoint(x: week == tiles.weeks.count - 1 ? Self.size.width : CGFloat(week) * Self.step, y: 0),
                anchor: week == tiles.weeks.count - 1 ? .topTrailing : .topLeading
            )
        }
        for (week, days) in tiles.weeks.enumerated() {
            for (row, tileDay) in days.enumerated() {
                let rect = CGRect(
                    x: CGFloat(week) * Self.step, y: Self.monthsHeight + CGFloat(row) * Self.step, width: Self.tile, height: Self.tile
                )
                let path = Path(roundedRect: rect, cornerRadius: 2)
                context.fill(path, with: .color(color(habits.book.tile(for: habits.tiledHabit, on: tileDay))))
                if tileDay == day { context.stroke(path, with: .color(.accentColor), lineWidth: 1.5) }
            }
        }
    }

    private func color(_ tile: HabitBook.Tile) -> Color {
        switch tile {
        case .none: .secondary.opacity(0.08)
        case .level(0): .secondary.opacity(0.22)
        case .level(let level): HabitColor.achieved.opacity([0.3, 0.5, 0.75, 1][level - 1])
        case .slipped: HabitColor.slipped.opacity(0.8)
        }
    }

    private func describe(_ day: HabitDay) -> String {
        let date = day.start(in: .autoupdatingCurrent).formatted(.dateTime.month().day().weekday(.abbreviated))
        if day > today { return date }
        guard let habit = habits.book.habits.first(where: { $0.id == habits.tiledHabit }) else {
            return habits.book.progress(on: day).map { "\(date) \($0.done)/\($0.total)" } ?? date
        }
        guard habit.isListed(on: day) else { return date }
        switch habit.kind {
        case .build: return habit.isAchieved(on: day) ? "\(date) やった" : "\(date) やっていない"
        case .quit: return habit.isAchieved(on: day) ? "\(date) 守れた" : "\(date) やってしまった"
        }
    }
}

private extension HabitTiles {
    func day(at point: CGPoint) -> HabitDay? {
        let week = Int(point.x / HabitGraph.step), row = Int(((point.y - HabitGraph.monthsHeight) / HabitGraph.step).rounded(.down))
        guard weeks.indices.contains(week), weeks[week].indices.contains(row) else { return nil }
        return weeks[week][row]
    }
}

/// SwiftUI の `onTapGesture` は、フォーカスを奪わないパネルの ScrollView の中では届かなかった。
private struct PointerArea: NSViewRepresentable {
    let moved: (CGPoint?) -> Void
    let clicked: (CGPoint) -> Void

    func makeNSView(context: Context) -> PointerView { PointerView() }

    func updateNSView(_ view: PointerView, context: Context) {
        view.moved = moved
        view.clicked = clicked
    }

    final class PointerView: NSView {
        var moved: ((CGPoint?) -> Void)?
        var clicked: ((CGPoint) -> Void)?

        override var isFlipped: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            // One は前面のアプリにならないので、既定の「前面のときだけ」では届かない。
            let options: NSTrackingArea.Options = [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect]
            addTrackingArea(NSTrackingArea(rect: .zero, options: options, owner: self))
        }

        override func mouseMoved(with event: NSEvent) { moved?(point(of: event)) }
        override func mouseExited(with event: NSEvent) { moved?(nil) }

        // 送ると、ポインタの下のタイルが入れ替わる。次に動くまで、前の日付を残さない。
        override func scrollWheel(with event: NSEvent) {
            moved?(nil)
            super.scrollWheel(with: event)
        }

        // 受けておかないと mouseUp が来ない。
        override func mouseDown(with event: NSEvent) {}

        override func mouseUp(with event: NSEvent) {
            let point = point(of: event)
            if visibleRect.contains(point) { clicked?(point) }
        }

        private func point(of event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }
    }
}
