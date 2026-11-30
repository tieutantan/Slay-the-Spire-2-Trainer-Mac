import Foundation

enum OpeningEnergyTests {
    @MainActor
    static func run(in folder: URL) throws {
        let files = FileManager.default
        let setting = folder.appending(path: "opening-energy")
        let model = OpeningEnergySetting(folder: folder)
        model.load()
        precondition(model.input.isEmpty && !model.canSave && !model.hasFeedbackError)

        for invalid in ["-1", "1.5", "1000000000", "invalid"] {
            model.input = invalid
            model.save()
            precondition(!model.canSave && model.hasFeedbackError)
            precondition(!files.fileExists(atPath: setting.path))
        }

        model.input = " 0\n"
        model.save()
        precondition((try? String(contentsOf: setting, encoding: .utf8)) == "0")
        model.load()
        precondition(model.input == "0" && !model.canSave && !model.hasFeedbackError)
        precondition(model.feedback(in: .vietnamese) == "Đã lưu 0 năng lượng. Xoá số rồi bấm Áp dụng để về mặc định.")
        precondition(model.feedback(in: .english) == "Saved 0 energy. Clear the amount and click Apply to restore the default.")

        model.input = "999999999"
        model.save()
        let reloaded = OpeningEnergySetting(folder: folder)
        reloaded.load()
        precondition(reloaded.input == "999999999" && !reloaded.canSave)
        reloaded.input = " \n"
        reloaded.save()
        reloaded.load()
        precondition((try? Data(contentsOf: setting)) == Data() && reloaded.input.isEmpty)

        try Data("invalid".utf8).write(to: setting)
        reloaded.load()
        precondition(reloaded.input.isEmpty && !reloaded.hasFeedbackError)

        try files.removeItem(at: setting)
        try files.createDirectory(at: setting, withIntermediateDirectories: false)
        reloaded.input = "7"
        reloaded.save()
        precondition(reloaded.canSave && reloaded.hasFeedbackError)
        try files.removeItem(at: setting)
        reloaded.save()
        precondition(!reloaded.canSave && !reloaded.hasFeedbackError)
        precondition((try? String(contentsOf: setting, encoding: .utf8)) == "7")
    }
}
