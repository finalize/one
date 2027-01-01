import Foundation

/// 記録は設定と違って消えると取り戻せないので、UserDefaults でなく、中を読めて写しも取れるファイルに置く。
struct HabitStore {
    let file: URL

    static let standard = HabitStore(
        file: URL.applicationSupportDirectory.appending(path: "com.finalize.one/habits.json")
    )

    /// あるのに読めないファイルは失敗にする。空として扱うと、次の保存で記録を消してしまう。
    func load() throws -> HabitBook {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return HabitBook()
        }
        return try JSONDecoder().decode(HabitBook.self, from: data)
    }

    func save(_ book: HabitBook) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(book)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }

    /// 読めないファイルを別の名前で残す。返すのは移した先。
    func setAside() throws -> URL {
        let kept = file.deletingLastPathComponent().appending(path: "habits-unreadable-\(UUID().uuidString).json")
        try FileManager.default.moveItem(at: file, to: kept)
        return kept
    }
}
