import Foundation

@main
struct TrainerTests {
    @MainActor
    static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }

        precondition(TrainerLanguage.allCases.map(\.name) == ["Tiếng Việt", "English"])
        print("PASS Trainer languages")
        try LiveGoldModelTests.run(in: folder.appending(path: "gold"))
        print("PASS Live gold")
        try OpeningEnergyTests.run(in: folder.appending(path: "energy"))
        print("PASS Energy settings")
        try CardToggleTests.run(in: folder.appending(path: "cards"))
        print("PASS Card toggles and mod management")
    }
}
