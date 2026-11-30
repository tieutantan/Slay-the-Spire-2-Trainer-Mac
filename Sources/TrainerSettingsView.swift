import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct TrainerSettingsView: View {
    @Binding var language: TrainerLanguage
    @ObservedObject var cards: CardToggleSettings
    @Environment(\.dismiss) private var dismiss
    @TrainerState private var showsLanguageOptions = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(language.text("Cài đặt", "Settings"))
                    .font(.title2.bold())
                    .foregroundStyle(TrainerPalette.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(language.text("Xong", "Done")) { dismiss() }
                    .buttonStyle(TrainerActionStyle(tint: TrainerPalette.lavender, width: 74))
                    .keyboardShortcut(.cancelAction)
            }

            HStack {
                let title = language.text("Ngôn ngữ trainer", "Trainer language")
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(TrainerPalette.ink)
                    .accessibilityHidden(true)
                Spacer()
                Button {
                    showsLanguageOptions.toggle()
                } label: {
                    HStack {
                        Text(language.name)
                            .foregroundStyle(TrainerPalette.ink)
                        Spacer()
                        Image(systemName: showsLanguageOptions ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(TrainerPalette.lavender)
                            .accessibilityHidden(true)
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 11)
                    .frame(width: 172, height: 36)
                    .trainerInset(cornerRadius: 8, border: showsLanguageOptions ? TrainerPalette.lavender : TrainerPalette.border)
                    .contentShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title)
                .accessibilityValue(language.name)
                .popover(isPresented: $showsLanguageOptions, arrowEdge: .bottom) {
                    languageOptions
                }
            }
            .trainerPanel()
            .fixedSize(horizontal: false, vertical: true)

            modPanel
                .trainerPanel()
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(width: 568)
        .background(TrainerPalette.background)
    }

    private var languageOptions: some View {
        VStack(spacing: 4) {
            ForEach(TrainerLanguage.allCases, id: \.self) { option in
                let selected = option == language
                Button {
                    language = option
                    showsLanguageOptions = false
                } label: {
                    HStack {
                        Text(option.name)
                        Spacer()
                        if selected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .accessibilityHidden(true)
                        }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selected ? TrainerPalette.lavender : TrainerPalette.ink)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(TrainerPalette.lavender.opacity(selected ? 0.12 : 0), in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(5)
        .frame(width: 172)
        .background(TrainerPalette.panel)
    }

    private var modPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            TrainerPanelHeading(title: language.text("Quản lý mod", "Mod management"),
                                symbol: "shippingbox", tint: TrainerPalette.lavender)

            HStack(spacing: 12) {
                Text(cards.hasGame
                     ? (cards.game.path as NSString).abbreviatingWithTildeInPath
                     : ModStatus.gameMissing.title(in: language))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button(language.text("Chọn game…", "Select game…"), action: chooseGame)
                    .buttonStyle(TrainerActionStyle(tint: TrainerPalette.lavender, width: 100))
            }

            ForEach(BundledMod.allCases, id: \.self) { mod in
                modRow(mod)
            }

            if let error = cards.modError(in: language) {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.error)
                    .fixedSize(horizontal: false, vertical: true)
            } else if cards.restartRequired {
                Label(language.text("Nếu game đang mở, hãy thoát hẳn rồi mở lại.",
                                    "If the game is running, quit and reopen it."),
                      systemImage: "arrow.clockwise")
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.gold)
            }
        }
    }

    private func modRow(_ mod: BundledMod) -> some View {
        let status = cards.modStatus(mod)
        let title = mod.title(in: language)
        let installTitle = switch status {
        case .installed: language.text("Cài lại mod", "Reinstall mod")
        case .outdated: language.text("Cập nhật mod", "Update mod")
        default: language.text("Cài mod", "Install mod")
        }
        let removeTitle = language.text("Gỡ mod", "Remove mod")

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(TrainerPalette.ink)
                if cards.hasGame {
                    Text(status.title(in: language))
                        .font(.system(size: 12))
                        .foregroundStyle(status == .outdated ? TrainerPalette.gold : TrainerPalette.muted)
                }
            }
            Spacer()
            Button(installTitle) { cards.installMod(mod) }
                .buttonStyle(TrainerActionStyle(tint: status == .outdated ? TrainerPalette.gold : TrainerPalette.mint, width: 108))
                .accessibilityLabel("\(installTitle) \(title)")
                .disabled(!cards.hasGame)
            Button(removeTitle) { cards.uninstallMod(mod) }
                .buttonStyle(TrainerActionStyle(tint: TrainerPalette.error, width: 92))
                .accessibilityLabel("\(removeTitle) \(title)")
                .disabled(status != .installed && status != .incomplete && status != .outdated)
        }
        .padding(10)
        .trainerInset(cornerRadius: 11)
    }

    private func chooseGame() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = cards.game.deletingLastPathComponent()
        panel.message = language.text("Chọn SlayTheSpire2.app trong thư viện Steam của bạn.",
                                      "Select SlayTheSpire2.app in your Steam library.")
        panel.prompt = language.text("Chọn game", "Select game")
        if panel.runModal() == .OK, let game = panel.url {
            cards.selectGame(game)
        }
    }
}
