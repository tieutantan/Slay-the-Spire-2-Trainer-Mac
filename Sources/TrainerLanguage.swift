import Foundation

enum TrainerLanguage: String, CaseIterable {
    case vietnamese = "vi"
    case english = "en"

    static let preferenceKey = "trainer-language"

    var name: String {
        text("Tiếng Việt", "English")
    }

    var locale: Locale {
        Locale(identifier: rawValue)
    }

    var applyLabel: String {
        text("Áp dụng", "Apply")
    }

    var supportLabel: String {
        "Buy Me a Coffee"
    }

    func text(_ vietnamese: String, _ english: String) -> String {
        self == .vietnamese ? vietnamese : english
    }
}
