import SwiftUI

@MainActor
struct LiveGoldView: View {
    @Bindable var model: LiveGoldModel
    @FocusState private var editingGold: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TrainerPanelHeading(title: "Chỉnh gold", symbol: "circle.hexagongrid.fill", tint: TrainerPalette.gold)

            VStack(alignment: .leading, spacing: 2) {
                Text("Gold hiện tại")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.muted)

                Text(model.gold?.formatted() ?? "—")
                    .font(.system(size: 39, weight: .semibold, design: .monospaced))
                    .foregroundStyle(model.gold == nil ? TrainerPalette.muted : TrainerPalette.gold)
                    .accessibilityLabel(model.gold?.formatted() ?? "Chưa có dữ liệu")
            }
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .trainerInset(cornerRadius: 11)

            VStack(alignment: .leading, spacing: 6) {
                Text("Gold mới")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.muted)
                    .accessibilityHidden(true)

                HStack(spacing: 10) {
                    TextField("Gold mới", text: $model.input, prompt: Text("Nhập số gold").foregroundStyle(TrainerPalette.muted))
                        .focused($editingGold)
                        .trainerAmountField(focused: editingGold, tint: TrainerPalette.gold)
                        .onSubmit(model.apply)

                    Button(action: model.apply) {
                        if model.pending == nil {
                            Label("Áp dụng ngay", systemImage: "arrow.right")
                                .labelStyle(.titleAndIcon)
                        } else {
                            Text("Đang gửi…")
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
        if !model.message.isEmpty {
            return (model.message, model.pending == nil ? "info.circle" : "clock")
        }
        if model.gold == nil {
            return model.connected
                ? ("Vào một run solo để chỉnh gold.", "info.circle")
                : ("Mở game và bật mod Merchant Multi Remove. Nếu vừa cài hoặc cập nhật trainer, hãy khởi động lại game.", "info.circle")
        }
        return nil
    }
}
