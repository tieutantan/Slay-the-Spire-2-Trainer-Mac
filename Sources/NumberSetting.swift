import Combine
import Foundation

@MainActor
final class NumberSetting: ObservableObject {
    enum Kind {
        case openingEnergy
        case starsPerTurn
        case rewardCardCount

        var fileName: String {
            switch self {
            case .openingEnergy: "opening-energy"
            case .starsPerTurn: "stars-per-turn"
            case .rewardCardCount: "reward-card-count"
            }
        }

        var range: ClosedRange<Int32> {
            switch self {
            case .openingEnergy: 0...999_999_999
            case .starsPerTurn: 0...999
            case .rewardCardCount: 1...999
            }
        }

        func title(in language: TrainerLanguage) -> String {
            switch self {
            case .openingEnergy:
                language.text("Năng lượng mỗi lượt", "Energy per turn")
            case .starsPerTurn:
                language.text("Sao mỗi lượt", "Stars per turn")
            case .rewardCardCount:
                language.text("Số lá bài chọn sau trận", "Reward card choices")
            }
        }

        func detail(in language: TrainerLanguage) -> String {
            switch self {
            case .openingEnergy:
                language.text("Đặt năng lượng cơ bản mỗi lượt từ trận solo tiếp theo. Hiệu ứng từ lá bài và vật phẩm vẫn được áp dụng.",
                              "Sets base energy per turn starting next solo combat. Card and item effects still apply.")
            case .starsPerTurn:
                language.text("Đặt số sao cơ bản đầu mỗi lượt solo của The Regent. Hiệu ứng lá bài và vật phẩm sau đó được tính trên số sao này.",
                              "Sets base stars at the start of each solo Regent turn, before turn-start card and item effects.")
            case .rewardCardCount:
                language.text("Đặt tổng số lá bài hiện để chọn sau khi thắng Kẻ địch hoặc Tinh anh solo.",
                              "Sets total card choices shown after winning solo Enemy or Elite combats.")
            }
        }

        func prompt(in language: TrainerLanguage) -> String {
            switch self {
            case .openingEnergy, .starsPerTurn:
                language.text("Mặc định của game", "Game default")
            case .rewardCardCount:
                language.text("Mặc định (3 lá)", "Default (3 cards)")
            }
        }

        func savedFeedback(value: String, rawValue: Int32, in language: TrainerLanguage) -> String {
            switch self {
            case .openingEnergy:
                return language.text(
                    "Đã lưu \(value) năng lượng. Xoá số rồi bấm \(language.applyLabel) để về mặc định.",
                    "Saved \(value) energy. Clear the amount and click \(language.applyLabel) to restore the default."
                )
            case .starsPerTurn:
                return language.text("Đã lưu \(value) sao mỗi lượt.", "Saved \(value) \(rawValue == 1 ? "star" : "stars") per turn.")
            case .rewardCardCount:
                let unit = rawValue == 1 ? "card choice" : "card choices"
                return language.text(
                    "Đã lưu hiển thị \(value) lá bài. Xoá số rồi bấm \(language.applyLabel) để về mặc định.",
                    "Saved \(value) \(unit). Clear the amount and click \(language.applyLabel) to restore the default."
                )
            }
        }

        func defaultFeedback(in language: TrainerLanguage) -> String {
            switch self {
            case .openingEnergy, .starsPerTurn:
                language.text("Đang dùng mặc định của game.", "Using the game default.")
            case .rewardCardCount:
                language.text("Đang dùng mặc định của game (3 lá).", "Using the game default (3 cards).")
            }
        }
    }

    let kind: Kind
    private let setting: URL

    init(kind: Kind, folder: URL = TrainerFiles.folder) {
        self.kind = kind
        setting = folder.appending(path: kind.fileName)
    }

    @Published var input = "" {
        didSet { saveError = false }
    }
    @Published private var savedValue: Int32?
    @Published private var saveError = false

    private var trimmedInput: String {
        input.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedValue: Int32? {
        guard let amount = Int32(trimmedInput), kind.range.contains(amount) else { return nil }
        return amount
    }

    private var validInput: Bool {
        trimmedInput.isEmpty || parsedValue != nil
    }

    var canSave: Bool {
        validInput && (parsedValue != savedValue || saveError)
    }

    var hasFeedbackError: Bool {
        saveError || !validInput
    }

    func feedback(in language: TrainerLanguage) -> String {
        if saveError {
            return language.text("Không lưu được cài đặt. Hãy thử lại.", "Could not save the setting. Try again.")
        }
        if !validInput {
            let min = kind.range.lowerBound.formatted(.number.locale(language.locale))
            let max = kind.range.upperBound.formatted(.number.locale(language.locale))
            return language.text("Nhập số nguyên từ \(min) đến \(max).", "Enter a whole number from \(min) to \(max).")
        }
        if let savedValue {
            let value = savedValue.formatted(.number.locale(language.locale))
            return kind.savedFeedback(value: value, rawValue: savedValue, in: language)
        }
        return kind.defaultFeedback(in: language)
    }

    func load() {
        input = (try? String(contentsOf: setting, encoding: .utf8)) ?? ""
        savedValue = parsedValue
        input = savedValue.map { String($0) } ?? ""
    }

    func save() {
        guard canSave else { return }
        do {
            let value = parsedValue
            try TrainerFiles.writeSetting(Data((value.map { String($0) } ?? "").utf8), to: setting)
            savedValue = value
            saveError = false
        } catch {
            saveError = true
        }
    }
}
