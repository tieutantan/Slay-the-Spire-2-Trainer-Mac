import Combine
import Foundation

@MainActor
final class OpeningEnergySetting: ObservableObject {
    private let setting: URL

    init(folder: URL = TrainerFiles.folder) {
        setting = folder.appending(path: "opening-energy")
    }

    private let maxEnergy: Int32 = 999_999_999

    @Published var input = "" {
        didSet { saveError = false }
    }
    @Published private var savedEnergy: Int32?
    @Published private var saveError = false

    private var trimmedInput: String {
        input.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var energy: Int32? {
        guard let amount = Int32(trimmedInput), (0...maxEnergy).contains(amount) else { return nil }
        return amount
    }

    private var validInput: Bool {
        trimmedInput.isEmpty || energy != nil
    }

    var canSave: Bool {
        validInput && (energy != savedEnergy || saveError)
    }

    var hasFeedbackError: Bool {
        saveError || !validInput
    }

    func feedback(in language: TrainerLanguage) -> String {
        if saveError {
            return language.text("Không lưu được cài đặt. Hãy thử lại.", "Could not save the setting. Try again.")
        }
        if !validInput {
            let limit = maxEnergy.formatted(.number.locale(language.locale))
            return language.text("Nhập số nguyên từ 0 đến \(limit).", "Enter a whole number from 0 to \(limit).")
        }
        if let savedEnergy {
            let value = savedEnergy.formatted(.number.locale(language.locale))
            return language.text("Đã lưu \(value) năng lượng. Xoá số rồi bấm \(language.applyLabel) để về mặc định.",
                                 "Saved \(value) energy. Clear the amount and click \(language.applyLabel) to restore the default.")
        }
        return language.text("Đang dùng mặc định của game.", "Using the game default.")
    }

    func load() {
        input = (try? String(contentsOf: setting, encoding: .utf8)) ?? ""
        savedEnergy = energy
        input = savedEnergy.map { String($0) } ?? ""
    }

    func save() {
        guard canSave else { return }
        do {
            let value = energy
            try TrainerFiles.writeSetting(Data((value.map { String($0) } ?? "").utf8), to: setting)
            savedEnergy = value
            saveError = false
        } catch {
            saveError = true
        }
    }
}
