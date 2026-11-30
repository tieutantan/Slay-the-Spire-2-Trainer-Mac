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
                    TrainerRestartNotice()
                }
            }
            .frame(width: 298)
        }
        .onAppear(perform: model.load)
    }
}
