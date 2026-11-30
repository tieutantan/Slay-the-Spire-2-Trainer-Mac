import SwiftUI

@MainActor
struct CardTogglesView: View {
    @ObservedObject var model: CardToggleSettings
    let language: TrainerLanguage
    let needsGameRestart: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TrainerPanelHeading(title: language.text("Thẻ bài", "Cards"),
                                symbol: "rectangle.on.rectangle", tint: TrainerPalette.lavender)

            cardToggle(language.text("Xoá nhiều thẻ", "Multi-card removal"), setting: .merchantRemoval,
                       detail: language.text("Áp dụng từ lần mua dịch vụ xoá thẻ tiếp theo trong run solo.",
                                             "Applies the next time you buy card removal in a solo run."))
            cardToggle(language.text("Thẻ cấp tối đa", "Max card level"), setting: .maxUpgrade,
                       detail: language.text("Tự nâng thẻ đang có và thẻ mới nhận trong run solo.",
                                             "Maxes out current cards and new cards in a solo run."))

            if needsGameRestart && model.enabled.contains(.maxUpgrade) {
                TrainerRestartNotice(language: language)
            }

            if !model.error.isEmpty {
                Label(language.text("Không lưu được cài đặt thẻ bài.", "Could not save card settings.") + " " + model.error,
                      systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.error)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
