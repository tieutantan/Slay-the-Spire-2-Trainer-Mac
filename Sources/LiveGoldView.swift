import SwiftUI

@MainActor
struct LiveGoldView: View {
    @Bindable var model: LiveGoldModel
    let language: TrainerLanguage
    @FocusState private var editingGold: Bool

    var body: some View {
        let currentGold = model.gold?.formatted(.number.locale(language.locale))
        let newGoldTitle = language.text("Gold mới", "New gold")

        VStack(alignment: .leading, spacing: 14) {
            TrainerPanelHeading(title: language.text("Chỉnh gold", "Edit gold"),
                                symbol: "circle.hexagongrid.fill", tint: TrainerPalette.gold)

            VStack(alignment: .leading, spacing: 2) {
                Text(language.text("Gold hiện tại", "Current gold"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.muted)

                Text(currentGold ?? "—")
                    .font(.system(size: 39, weight: .semibold, design: .monospaced))
                    .foregroundStyle(model.gold == nil ? TrainerPalette.muted : TrainerPalette.gold)
                    .accessibilityLabel(currentGold ?? language.text("Chưa có dữ liệu", "No data yet"))
            }
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .trainerInset(cornerRadius: 11)

            VStack(alignment: .leading, spacing: 6) {
                Text(newGoldTitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.muted)
                    .accessibilityHidden(true)

                HStack(spacing: 10) {
                    TextField(newGoldTitle, text: $model.input,
                              prompt: Text(language.text("Nhập số gold", "Enter amount")).foregroundStyle(TrainerPalette.muted))
                        .focused($editingGold)
                        .trainerAmountField(focused: editingGold, tint: TrainerPalette.gold)
                        .onSubmit(model.apply)

                    Button(action: model.apply) {
                        if model.pending == nil {
                            Label(language.text("Áp dụng ngay", "Apply now"), systemImage: "arrow.right")
                                .labelStyle(.titleAndIcon)
                        } else {
                            Text(language.text("Đang gửi…", "Sending…"))
                        }
                    }
                    .buttonStyle(TrainerActionStyle(tint: TrainerPalette.gold, width: 126))
                    .disabled(model.amount == nil || model.pending != nil)
                }
                .disabled(model.gold == nil)
            }

            if let feedback {
                Label(feedback.text, systemImage: feedback.symbol)
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task {
            while !Task.isCancelled {
                model.refresh()
                try? await Task.sleep(for: .milliseconds(350))
            }
        }
    }

    private var feedback: (text: String, symbol: String)? {
        if let message = model.message {
            return (message.text(in: language), model.pending == nil ? "info.circle" : "clock")
        }
        if model.gold == nil {
            return model.connected
                ? (language.text("Vào một run solo để chỉnh gold.",
                                 "Start a solo run to edit gold."), "info.circle")
                : (language.text("Mở game và bật mod Merchant Multi Remove. Nếu vừa cài hoặc cập nhật trainer, hãy khởi động lại game.",
                                 "Open the game and enable Merchant Multi Remove. If you just installed or updated the trainer, restart the game."), "info.circle")
        }
        return nil
    }
}
