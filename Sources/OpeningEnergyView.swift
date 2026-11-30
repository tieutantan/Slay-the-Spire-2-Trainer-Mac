import SwiftUI

@MainActor
struct OpeningEnergyView: View {
    let language: TrainerLanguage
    let needsGameRestart: Bool

    @StateObject private var model = OpeningEnergySetting()
    @FocusState private var editingEnergy: Bool

    var body: some View {
        let title = language.text("Năng lượng mỗi lượt", "Energy per turn")
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                TrainerPanelHeading(title: title, symbol: "bolt.fill", tint: TrainerPalette.mint)

                Text(language.text("Đặt mức tối đa và nạp đầy mỗi lượt, từ trận solo tiếp theo.",
                                   "Sets the maximum and refills it every turn, starting next solo combat."))
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    TextField(title, text: $model.input,
                              prompt: Text(language.text("Mặc định của game", "Game default")).foregroundStyle(TrainerPalette.muted))
                        .focused($editingEnergy)
                        .trainerAmountField(focused: editingEnergy, tint: TrainerPalette.mint)
                        .onSubmit(model.save)

                    Button(language.text("Lưu", "Save"), action: model.save)
                        .buttonStyle(TrainerActionStyle(tint: TrainerPalette.mint, width: 74))
                        .disabled(!model.canSave)
                }

                Text(model.feedback(in: language))
                    .font(.system(size: 12))
                    .foregroundStyle(model.hasFeedbackError ? TrainerPalette.error : TrainerPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)

                if needsGameRestart {
                    TrainerRestartNotice(language: language)
                }
            }
            .frame(width: 298)
        }
        .onAppear(perform: model.load)
    }
}
