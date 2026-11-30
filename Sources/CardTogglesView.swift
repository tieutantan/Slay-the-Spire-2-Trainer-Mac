import SwiftUI

@MainActor
struct CardTogglesView: View {
    let needsGameRestart: Bool

    @StateObject private var model = CardToggleSettings()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TrainerPanelHeading(title: "Thẻ bài", symbol: "rectangle.on.rectangle", tint: TrainerPalette.lavender)

            cardToggle("Xoá nhiều thẻ", setting: .merchantRemoval,
                       detail: "Áp dụng từ lần mua dịch vụ xoá thẻ tiếp theo trong run solo.")
            cardToggle("Thẻ cấp tối đa", setting: .maxUpgrade,
                       detail: "Tự nâng thẻ đang có và thẻ mới nhận trong run solo.")

            if needsGameRestart && model.enabled.contains(.maxUpgrade) {
                TrainerRestartNotice()
            }

            if !model.error.isEmpty {
                Label(model.error, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.error)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear(perform: model.reload)
    }

    private func cardToggle(_ title: String, setting: CardToggle, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(
                get: { model.enabled.contains(setting) },
                set: { model.update(setting, enabled: $0) }
            )) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(TrainerPalette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .tint(TrainerPalette.lavender)
            .padding(12)
            .trainerInset(cornerRadius: 11)

            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(TrainerPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
