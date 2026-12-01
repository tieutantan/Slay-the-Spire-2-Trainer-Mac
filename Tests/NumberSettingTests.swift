import Foundation

enum NumberSettingTests {
    @MainActor
    static func run(in folder: URL) throws {
        try runOpeningEnergy(in: folder.appending(path: "energy"))
        let stars = NumberSetting(kind: .starsPerTurn, folder: folder)
        stars.input = "1000"
        precondition(!stars.canSave && stars.hasFeedbackError)
        stars.input = "999"
        stars.save()
        precondition((try? String(contentsOf: folder.appending(path: "stars-per-turn"), encoding: .utf8)) == "999")
        stars.input = ""
        stars.save()
        stars.load()
        precondition(stars.input.isEmpty && !stars.canSave)
        try runRewardCardCount(in: folder.appending(path: "reward-cards"))
    }

    @MainActor
    private static func runOpeningEnergy(in folder: URL) throws {
        let files = FileManager.default
        let setting = folder.appending(path: "opening-energy")
        let model = NumberSetting(kind: .openingEnergy, folder: folder)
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
        let reloaded = NumberSetting(kind: .openingEnergy, folder: folder)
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

    @MainActor
    private static func runRewardCardCount(in folder: URL) throws {
        let files = FileManager.default
        let setting = folder.appending(path: "reward-card-count")
        let model = NumberSetting(kind: .rewardCardCount, folder: folder)
        model.load()
        precondition(model.input.isEmpty && !model.canSave && !model.hasFeedbackError)
        precondition(model.feedback(in: .vietnamese) == "Đang dùng mặc định của game (3 lá).")
        precondition(model.feedback(in: .english) == "Using the game default (3 cards).")

        for invalid in ["0", "-1", "1.5", "1000", "invalid"] {
            model.input = invalid
            model.save()
            precondition(!model.canSave && model.hasFeedbackError)
            precondition(!files.fileExists(atPath: setting.path))
        }
        precondition(model.feedback(in: .vietnamese) == "Nhập số nguyên từ 1 đến 999.")
        precondition(model.feedback(in: .english) == "Enter a whole number from 1 to 999.")

        model.input = " 1\n"
        model.save()
        precondition((try? String(contentsOf: setting, encoding: .utf8)) == "1")
        model.load()
        precondition(model.input == "1" && !model.canSave && !model.hasFeedbackError)
        precondition(model.feedback(in: .vietnamese) == "Đã lưu hiển thị 1 lá bài. Xoá số rồi bấm Áp dụng để về mặc định.")
        precondition(model.feedback(in: .english) == "Saved 1 card choice. Clear the amount and click Apply to restore the default.")

        model.input = "999"
        model.save()
        let reloaded = NumberSetting(kind: .rewardCardCount, folder: folder)
        reloaded.load()
        precondition(reloaded.input == "999" && !reloaded.canSave)
        precondition(reloaded.feedback(in: .english) == "Saved 999 card choices. Clear the amount and click Apply to restore the default.")
        reloaded.input = " \n"
        reloaded.save()
        reloaded.load()
        precondition((try? Data(contentsOf: setting)) == Data() && reloaded.input.isEmpty)

        try Data("0".utf8).write(to: setting)
        reloaded.load()
        precondition(reloaded.input.isEmpty && !reloaded.hasFeedbackError)

        try files.removeItem(at: setting)
        try files.createDirectory(at: setting, withIntermediateDirectories: false)
        reloaded.input = "12"
        reloaded.save()
        precondition(reloaded.canSave && reloaded.hasFeedbackError)
        try files.removeItem(at: setting)
        reloaded.save()
        precondition(!reloaded.canSave && !reloaded.hasFeedbackError)
        precondition((try? String(contentsOf: setting, encoding: .utf8)) == "12")
    }
}
