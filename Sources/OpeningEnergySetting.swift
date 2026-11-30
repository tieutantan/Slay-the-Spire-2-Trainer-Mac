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

    var feedback: String {
        if saveError {
            return "Không lưu được cài đặt. Hãy thử lại."
        }
        if !validInput {
            return "Nhập số nguyên từ 0 đến \(maxEnergy.formatted())."
        }
        if let savedEnergy {
            return "Đã lưu \(savedEnergy.formatted()) năng lượng. Xoá số rồi lưu để về mặc định."
        }
        return "Đang dùng mặc định của game."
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
