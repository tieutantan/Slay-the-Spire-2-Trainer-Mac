import Combine
import Foundation

enum CardToggle: String, CaseIterable {
    case merchantRemoval = "merchant-multi-remove.enabled"
    case maxUpgrade = "max-card-upgrade.enabled"
}

enum BundledMod: String, CaseIterable {
    case merchantMultiRemove = "MerchantMultiRemove"
    case vietnamese = "VietnameseLanguage"

    var title: String {
        switch self {
        case .merchantMultiRemove: "Merchant Multi Remove"
        case .vietnamese: "Tiếng Việt"
        }
    }

    var files: [String] {
        let extensions = self == .vietnamese ? ["dll", "json", "pck"] : ["dll", "json"]
        return extensions.map { "\(rawValue).\($0)" }
    }
}

enum ModStatus: String {
    case gameMissing = "Chưa tìm thấy game"
    case notInstalled = "Chưa cài"
    case incomplete = "Bản cài thiếu tệp"
    case installed = "Đã cài"
}

@MainActor
final class CardToggleSettings: ObservableObject {
    private let folder: URL
    private let resources: URL?
    @Published private(set) var game: URL
    @Published private var modStatuses: [BundledMod: ModStatus] = [:]
    @Published private(set) var modError = ""
    @Published private(set) var restartRequired = false
    @Published private(set) var enabled: Set<CardToggle> = []
    @Published private(set) var error = ""

    var hasGame: Bool { !modStatuses.isEmpty }
    private var gameLocation: URL { folder.appending(path: "game-location") }
    private var modsDirectory: URL { game.appending(path: "Contents/MacOS/mods") }

    init(
        folder: URL = TrainerFiles.folder,
        game: URL = FileManager.default.homeDirectoryForCurrentUser.appending(
            path: "Library/Application Support/Steam/steamapps/common/Slay the Spire 2/SlayTheSpire2.app"
        ),
        resources: URL? = Bundle.main.resourceURL
    ) {
        self.folder = folder
        self.resources = resources
        let savedPath = try? String(contentsOf: folder.appending(path: "game-location"), encoding: .utf8)
        self.game = savedPath.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? game
    }

    func reload() {
        enabled = Set(CardToggle.allCases.filter {
            FileManager.default.fileExists(atPath: folder.appending(path: $0.rawValue).path)
        })
        refreshModStatus()
    }

    func selectGame(_ game: URL) {
        do {
            try validateGame(game)
            try TrainerFiles.writeSetting(Data(game.path.utf8), to: gameLocation)
            if self.game.path != game.path {
                self.game = game
                restartRequired = false
            }
            modError = ""
        } catch {
            modError = error.localizedDescription
        }
        refreshModStatus()
    }

    func modStatus(_ mod: BundledMod) -> ModStatus {
        modStatuses[mod, default: .gameMissing]
    }

    func installMod(_ mod: BundledMod) {
        let files = FileManager.default
        do {
            try validateGame(game)
            guard let resource = resources?.appending(path: mod.rawValue) else {
                throw CocoaError(.fileNoSuchFile, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy mod đi kèm trainer."])
            }
            let destination = modsDirectory.appending(path: mod.rawValue)
            let existing = try existingMod(mod, at: destination)
            let staged = modsDirectory.appending(path: ".trainer-\(UUID().uuidString)")
            try files.createDirectory(at: staged, withIntermediateDirectories: true)
            defer { try? files.removeItem(at: staged) }
            for name in mod.files {
                try files.copyItem(at: resource.appending(path: name), to: staged.appending(path: name))
            }
            if existing {
                _ = try files.replaceItemAt(destination, withItemAt: staged, options: .usingNewMetadataOnly)
            } else {
                try files.moveItem(at: staged, to: destination)
            }
            restartRequired = true
            modError = ""
        } catch {
            modError = "\(mod.title) – \(error.localizedDescription)"
        }
        refreshModStatus()
    }

    func uninstallMod(_ mod: BundledMod) {
        do {
            try validateGame(game)
            let destination = modsDirectory.appending(path: mod.rawValue)
            if try existingMod(mod, at: destination) {
                try FileManager.default.removeItem(at: destination)
                restartRequired = true
            }
            modError = ""
        } catch {
            modError = "\(mod.title) – \(error.localizedDescription)"
        }
        refreshModStatus()
    }

    private func refreshModStatus() {
        let files = FileManager.default
        guard (try? validateGame(game)) != nil else {
            modStatuses = [:]
            return
        }
        modStatuses = Dictionary(uniqueKeysWithValues: BundledMod.allCases.map { mod -> (BundledMod, ModStatus) in
            let destination = modsDirectory.appending(path: mod.rawValue)
            guard (try? files.attributesOfItem(atPath: destination.path)) != nil else {
                return (mod, .notInstalled)
            }
            let complete = mod.files.allSatisfy { name in
                (try? destination.appending(path: name).resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            }
            return (mod, complete ? .installed : .incomplete)
        })
    }

    private func validateGame(_ game: URL) throws {
        guard let bundle = Bundle(url: game), bundle.bundleIdentifier == "com.megacrit.SlayTheSpire2",
              let executable = bundle.executableURL,
              FileManager.default.isExecutableFile(atPath: executable.path) else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSLocalizedDescriptionKey: "Hãy chọn ứng dụng SlayTheSpire2.app của game."])
        }
    }

    private func existingMod(_ mod: BundledMod, at destination: URL) throws -> Bool {
        let files = FileManager.default
        let attributes: [FileAttributeKey: Any]
        do {
            attributes = try files.attributesOfItem(atPath: destination.path)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return false
        }
        let modFiles = mod.files
        guard attributes[.type] as? FileAttributeType == .typeDirectory,
              try files.contentsOfDirectory(at: destination, includingPropertiesForKeys: [.isRegularFileKey]).allSatisfy({
                  (modFiles.contains($0.lastPathComponent) || $0.lastPathComponent == ".DS_Store") &&
                      (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
              }) else {
            throw CocoaError(.fileWriteFileExists, userInfo: [NSLocalizedDescriptionKey: "Thư mục \(mod.rawValue) có dữ liệu ngoài bản cài của trainer."])
        }
        return true
    }

    func update(_ setting: CardToggle, enabled value: Bool) {
        let files = FileManager.default
        let enabledFile = folder.appending(path: setting.rawValue)
        do {
            if value {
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
