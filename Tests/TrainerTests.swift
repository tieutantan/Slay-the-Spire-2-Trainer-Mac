import Foundation
import SwiftUI

@main
struct TrainerTests {
    @MainActor
    static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }

        precondition(TrainerLanguage.allCases.map(\.name) == ["Tiếng Việt", "English"])
        precondition(TrainerLanguage.allCases.map(\.applyLabel) == ["Áp dụng", "Apply"])
        precondition(TrainerLanguage.allCases.allSatisfy { $0.supportLabel == "Buy Me a Coffee" })
        let suite = folder.lastPathComponent
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let language = AppStorage(wrappedValue: TrainerLanguage.vietnamese, TrainerLanguage.preferenceKey, store: defaults)
        precondition(language.wrappedValue == .vietnamese)
        for option in TrainerLanguage.allCases.reversed() {
            language.projectedValue.wrappedValue = option
            precondition(defaults.string(forKey: TrainerLanguage.preferenceKey) == option.rawValue)
            let restored = AppStorage(wrappedValue: TrainerLanguage.vietnamese, TrainerLanguage.preferenceKey, store: defaults)
            precondition(restored.wrappedValue == option)
        }
        print("PASS Trainer languages")
        try LiveGoldModelTests.run(in: folder.appending(path: "gold"))
        print("PASS Live gold")
        try NumberSettingTests.run(in: folder.appending(path: "numbers"))
        print("PASS Numeric settings")
        try CardToggleTests.run(in: folder.appending(path: "cards"))
        print("PASS Card toggles and mod management")
    }
}
