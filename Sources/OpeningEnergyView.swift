import SwiftUI

@MainActor
struct OpeningEnergyView: View {
    let needsGameRestart: Bool

    @StateObject private var model = OpeningEnergySetting()
    @FocusState private var editingEnergy: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                TrainerPanelHeading(title: "Năng lượng mỗi lượt", symbol: "bolt.fill", tint: TrainerPalette.mint)

                Text("Đặt mức tối đa và nạp đầy mỗi lượt, từ trận solo tiếp theo.")
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    TextField("Năng lượng mỗi lượt", text: $model.input, prompt: Text("Mặc định của game").foregroundStyle(TrainerPalette.muted))
                        .focused($editingEnergy)
                        .trainerAmountField(focused: editingEnergy, tint: TrainerPalette.mint)
                        .onSubmit(model.save)

                    Button("Lưu", action: model.save)
                        .buttonStyle(TrainerActionStyle(tint: TrainerPalette.mint, width: 74))
                        .disabled(!model.canSave)
                }

                Text(model.feedback)
                    .font(.system(size: 12))
                    .foregroundStyle(model.hasFeedbackError ? TrainerPalette.error : TrainerPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)

                if needsGameRestart {
                    Label("Game đang dùng mod cũ. Thoát hẳn rồi mở lại game.", systemImage: "arrow.clockwise")
                        .font(.system(size: 12))
                        .foregroundStyle(TrainerPalette.gold)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(width: 298)
        }
        .onAppear(perform: model.load)
    }

}

@MainActor
private final class OpeningEnergySetting: ObservableObject {
    private let setting = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Application Support/Slay the Spire 2 Trainer/opening-energy")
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
            try FileManager.default.createDirectory(at: setting.deletingLastPathComponent(), withIntermediateDirectories: true)
            let value = energy
            try Data((value.map { String($0) } ?? "").utf8).write(to: setting, options: .atomic)
            savedEnergy = value
            saveError = false
        } catch {
            saveError = true
        }
    }
}
