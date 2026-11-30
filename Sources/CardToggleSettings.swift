import Combine
import Foundation

enum CardToggle: String, CaseIterable {
    case merchantRemoval = "merchant-multi-remove.enabled"
    case maxUpgrade = "max-card-upgrade.enabled"
}

enum BundledMod: String, CaseIterable {
    case tanSoloTrainer = "TanSoloTrainer"
    case vietnamese = "VietnameseLanguage"

    func title(in language: TrainerLanguage) -> String {
        switch self {
        case .tanSoloTrainer: "Tan Solo Trainer"
        case .vietnamese: language.text("Tiếng Việt", "Vietnamese Language")
        }
    }

    var files: [String] {
        let extensions = self == .vietnamese ? ["dll", "json", "pck"] : ["dll", "json"]
        return extensions.map { "\(rawValue).\($0)" }
    }
}

enum ModStatus {
    case gameMissing, notInstalled, incomplete, outdated, installed

    func title(in language: TrainerLanguage) -> String {
        switch self {
        case .gameMissing: language.text("Chưa tìm thấy game", "Game not found")
        case .notInstalled: language.text("Chưa cài", "Not installed")
        case .incomplete: language.text("Bản cài thiếu tệp", "Missing files")
        case .outdated: language.text("Có bản cập nhật", "Update available")
        case .installed: language.text("Đã cài", "Installed")
        }
    }
}

@MainActor
final class CardToggleSettings: ObservableObject {
    private enum ModError: Error {
        case invalidGame
        case missingResources
        case unexpectedFiles(String)

        func text(in language: TrainerLanguage) -> String {
            switch self {
            case .invalidGame:
                language.text("Hãy chọn ứng dụng SlayTheSpire2.app của game.", "Select the SlayTheSpire2.app game bundle.")
            case .missingResources:
                language.text("Không tìm thấy mod đi kèm trainer.", "The bundled mod could not be found.")
            case .unexpectedFiles(let folder):
                language.text("Thư mục \(folder) có dữ liệu ngoài bản cài của trainer.",
                              "The \(folder) folder contains files outside the trainer's installation.")
            }
        }
    }

    private let folder: URL
    private let resources: URL?
    @Published private(set) var game: URL
    @Published private var modStatuses: [BundledMod: ModStatus] = [:]
    @Published private var modFailure: (mod: BundledMod?, error: Error)?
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
            modFailure = nil
        } catch {
            modFailure = (nil, error)
        }
        refreshModStatus()
    }

    func modStatus(_ mod: BundledMod) -> ModStatus {
        modStatuses[mod, default: .gameMissing]
    }

    func modError(in language: TrainerLanguage) -> String? {
        guard let modFailure else { return nil }
        let detail = (modFailure.error as? ModError)?.text(in: language) ?? modFailure.error.localizedDescription
        if let mod = modFailure.mod {
            return "\(mod.title(in: language)) – \(detail)"
        }
        return detail
    }

    func installMod(_ mod: BundledMod) {
        let files = FileManager.default
        do {
            try validateGame(game)
            guard let resource = resources?.appending(path: mod.rawValue) else {
                throw ModError.missingResources
            }
            let destination = modsDirectory.appending(path: mod.rawValue)
            let existing = try existingDirectoryMatches(files: mod.files, name: mod.rawValue, at: destination)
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
            if mod == .tanSoloTrainer {
                removeLegacyModFolder()
            }
            restartRequired = true
            modFailure = nil
        } catch {
            modFailure = (mod, error)
        }
        refreshModStatus()
    }

    func uninstallMod(_ mod: BundledMod) {
        do {
            try validateGame(game)
            let destination = modsDirectory.appending(path: mod.rawValue)
            if try existingDirectoryMatches(files: mod.files, name: mod.rawValue, at: destination) {
                try FileManager.default.removeItem(at: destination)
                restartRequired = true
            }
            modFailure = nil
        } catch {
            modFailure = (mod, error)
        }
        refreshModStatus()
    }

    private func removeLegacyModFolder() {
        let legacy = modsDirectory.appending(path: "MerchantMultiRemove")
        if (try? existingDirectoryMatches(
            files: ["MerchantMultiRemove.dll", "MerchantMultiRemove.json"],
            name: "MerchantMultiRemove",
            at: legacy
        )) == true {
            try? FileManager.default.removeItem(at: legacy)
        }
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
            guard complete else { return (mod, .incomplete) }
            let upToDate = resources.map { base in
                let resource = base.appending(path: mod.rawValue)
                return mod.files.allSatisfy { name in
                    files.contentsEqual(atPath: destination.appending(path: name).path,
                                        andPath: resource.appending(path: name).path)
                }
            } ?? true
            return (mod, upToDate ? .installed : .outdated)
        })
    }

    private func validateGame(_ game: URL) throws {
        guard let bundle = Bundle(url: game), bundle.bundleIdentifier == "com.megacrit.SlayTheSpire2",
              let executable = bundle.executableURL,
              FileManager.default.isExecutableFile(atPath: executable.path) else {
            throw ModError.invalidGame
        }
    }

    private func existingDirectoryMatches(files expectedFiles: [String], name: String, at destination: URL) throws -> Bool {
        let files = FileManager.default
        let attributes: [FileAttributeKey: Any]
        do {
            attributes = try files.attributesOfItem(atPath: destination.path)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return false
        }
        guard attributes[.type] as? FileAttributeType == .typeDirectory,
              try files.contentsOfDirectory(at: destination, includingPropertiesForKeys: [.isRegularFileKey]).allSatisfy({
                  (expectedFiles.contains($0.lastPathComponent) || $0.lastPathComponent == ".DS_Store") &&
                      (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
              }) else {
            throw ModError.unexpectedFiles(name)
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
