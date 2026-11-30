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
                Label("Game đang dùng mod cũ. Thoát hẳn rồi mở lại game.", systemImage: "arrow.clockwise")
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.gold)
                    .fixedSize(horizontal: false, vertical: true)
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
            .background(TrainerPalette.inset, in: RoundedRectangle(cornerRadius: 11))
            .overlay {
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(TrainerPalette.border, lineWidth: 1)
                    .allowsHitTesting(false)
            }

            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(TrainerPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private enum CardToggle: String, CaseIterable {
    case merchantRemoval = "merchant-multi-remove.enabled"
    case maxUpgrade = "max-card-upgrade.enabled"
}

@MainActor
private final class CardToggleSettings: ObservableObject {
    private let modName = "MerchantMultiRemove"
    private let folder = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Application Support/Slay the Spire 2 Trainer")
    @Published private(set) var enabled: Set<CardToggle> = []
    @Published private(set) var error = ""

    func reload() {
        enabled = Set(CardToggle.allCases.filter {
            FileManager.default.fileExists(atPath: folder.appending(path: $0.rawValue).path)
        })
        do {
            try installMod()
            error = ""
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func installMod() throws {
        let files = FileManager.default
        let game = files.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/Steam/steamapps/common/Slay the Spire 2/SlayTheSpire2.app")
        let executableDir = game.appending(path: "Contents/MacOS")
        guard files.fileExists(atPath: executableDir.path),
              let resource = Bundle.main.url(forResource: modName, withExtension: nil) else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy game hoặc mod đi kèm trainer."])
        }
        let mods = executableDir.appending(path: "mods")
        let installed = mods.appending(path: modName)
        try files.createDirectory(at: mods, withIntermediateDirectories: true)
        if !files.fileExists(atPath: installed.path) {
            let staged = mods.appending(path: ".merchant-\(UUID().uuidString)")
            defer { try? files.removeItem(at: staged) }
            try files.copyItem(at: resource, to: staged)
            try files.moveItem(at: staged, to: installed)
        } else {
            for ext in ["json", "dll"] {
                let name = "\(modName).\(ext)"
                let data = try Data(contentsOf: resource.appending(path: name))
                let target = installed.appending(path: name)
                if (try? Data(contentsOf: target)) != data {
                    try data.write(to: target, options: .atomic)
                }
            }
        }
    }

    func update(_ setting: CardToggle, enabled value: Bool) {
        let files = FileManager.default
        let enabledFile = folder.appending(path: setting.rawValue)
        do {
            if value {
                try installMod()
                try files.createDirectory(at: folder, withIntermediateDirectories: true)
                try Data().write(to: enabledFile, options: .atomic)
                enabled.insert(setting)
            } else {
                if files.fileExists(atPath: enabledFile.path) {
                    try files.removeItem(at: enabledFile)
                }
                enabled.remove(setting)
            }
            error = ""
        } catch {
            self.error = error.localizedDescription
        }
    }
}
