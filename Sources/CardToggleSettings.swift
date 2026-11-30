import Combine
import Foundation

enum CardToggle: String, CaseIterable {
    case merchantRemoval = "merchant-multi-remove.enabled"
    case maxUpgrade = "max-card-upgrade.enabled"
}

@MainActor
final class CardToggleSettings: ObservableObject {
    private nonisolated static let modName = "MerchantMultiRemove"
    private let folder: URL
    private let executableDir: URL
    private let resource: URL?
    @Published private(set) var enabled: Set<CardToggle> = []
    @Published private(set) var error = ""

    init(
        folder: URL = TrainerFiles.folder,
        game: URL = FileManager.default.homeDirectoryForCurrentUser.appending(
            path: "Library/Application Support/Steam/steamapps/common/Slay the Spire 2/SlayTheSpire2.app"
        ),
        resource: URL? = Bundle.main.url(forResource: CardToggleSettings.modName, withExtension: nil)
    ) {
        self.folder = folder
        executableDir = game.appending(path: "Contents/MacOS")
        self.resource = resource
    }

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
        guard files.fileExists(atPath: executableDir.path), let resource else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy game hoặc mod đi kèm trainer."])
        }
        let mods = executableDir.appending(path: "mods")
        let installed = mods.appending(path: Self.modName)
        try files.createDirectory(at: mods, withIntermediateDirectories: true)
        if !files.fileExists(atPath: installed.path) {
            let staged = mods.appending(path: ".merchant-\(UUID().uuidString)")
            defer { try? files.removeItem(at: staged) }
            try files.copyItem(at: resource, to: staged)
            try files.moveItem(at: staged, to: installed)
        } else {
            for ext in ["json", "dll"] {
                let name = "\(Self.modName).\(ext)"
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
                try TrainerFiles.writeSetting(Data(), to: enabledFile)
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
