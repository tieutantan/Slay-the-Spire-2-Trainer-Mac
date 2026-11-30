import Foundation

enum CardToggleTests {
    @MainActor
    static func run(in folder: URL) throws {
        let files = FileManager.default
        let settings = folder.appending(path: "settings")
        let defaultGame = folder.appending(path: "default/SlayTheSpire2.app")
        let game = folder.appending(path: "other library/SlayTheSpire2.app")
        let mods = game.appending(path: "Contents/MacOS/mods")
        let trainerMod = BundledMod.tanSoloTrainer
        let resource = folder.appending(path: "TanSoloTrainer")
        let installed = mods.appending(path: "TanSoloTrainer")
        let dll = "TanSoloTrainer.dll"
        let manifest = "TanSoloTrainer.json"
        let model = CardToggleSettings(folder: settings, game: defaultGame, resources: folder)
        model.reload()
        model.installMod(trainerMod)
        precondition(!model.hasGame && model.modStatus(trainerMod) == .gameMissing && model.modError(in: .vietnamese) != nil)

        try files.createDirectory(at: mods, withIntermediateDirectories: true)
        let info = try PropertyListSerialization.data(fromPropertyList: [
            "CFBundleIdentifier": "com.megacrit.SlayTheSpire2",
            "CFBundleExecutable": "Slay the Spire 2",
            "CFBundlePackageType": "APPL",
        ], format: .xml, options: 0)
        try info.write(to: game.appending(path: "Contents/Info.plist"))
        let executable = game.appending(path: "Contents/MacOS/Slay the Spire 2")
        try Data().write(to: executable)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)

        try files.createDirectory(at: resource, withIntermediateDirectories: false)
        try Data("old".utf8).write(to: resource.appending(path: dll))
        let otherMod = mods.appending(path: "AnotherMod")
        try files.createDirectory(at: otherMod, withIntermediateDirectories: false)

        model.selectGame(game)
        model.selectGame(defaultGame)
        precondition(model.hasGame && model.modStatus(trainerMod) == .notInstalled && model.modError(in: .vietnamese) != nil)
        precondition(model.game.path == game.path)
        precondition(model.modStatus(trainerMod).title(in: .vietnamese) == "Chưa cài")
        precondition(model.modStatus(trainerMod).title(in: .english) == "Not installed")
        precondition(model.modError(in: .vietnamese) == "Hãy chọn ứng dụng SlayTheSpire2.app của game.")
        precondition(model.modError(in: .english) == "Select the SlayTheSpire2.app game bundle.")

        model.installMod(trainerMod)
        precondition(model.modStatus(trainerMod) == .notInstalled && model.modError(in: .vietnamese) != nil)
        precondition(!files.fileExists(atPath: installed.path))
        try Data("old manifest".utf8).write(to: resource.appending(path: manifest))

        model.reload()
        model.update(.merchantRemoval, enabled: true)
        model.update(.maxUpgrade, enabled: true)
        precondition(model.enabled == [.merchantRemoval, .maxUpgrade] && model.error.isEmpty)
        precondition(!files.fileExists(atPath: installed.path))

        let legacy = mods.appending(path: "MerchantMultiRemove")
        try files.createDirectory(at: legacy, withIntermediateDirectories: false)
        try Data("legacy".utf8).write(to: legacy.appending(path: "MerchantMultiRemove.dll"))
        try Data("legacy".utf8).write(to: legacy.appending(path: "MerchantMultiRemove.json"))

        model.installMod(trainerMod)
        precondition(model.modStatus(trainerMod) == .installed && model.modError(in: .vietnamese) == nil && model.restartRequired)
        precondition(!files.fileExists(atPath: legacy.path))
        precondition((try? Data(contentsOf: installed.appending(path: dll))) == Data("old".utf8))
        precondition((try? Data(contentsOf: installed.appending(path: manifest))) == Data("old manifest".utf8))

        try Data("updated".utf8).write(to: resource.appending(path: dll))
        try files.removeItem(at: resource.appending(path: manifest))
        model.installMod(trainerMod)
        precondition(model.modStatus(trainerMod) == .outdated && model.modError(in: .vietnamese) != nil)
        precondition(model.modStatus(trainerMod).title(in: .vietnamese) == "Có bản cập nhật")
        precondition(model.modStatus(trainerMod).title(in: .english) == "Update available")
        precondition((try? Data(contentsOf: installed.appending(path: dll))) == Data("old".utf8))
        precondition((try? Data(contentsOf: installed.appending(path: manifest))) == Data("old manifest".utf8))
        try Data("updated manifest".utf8).write(to: resource.appending(path: manifest))

        try files.createDirectory(at: legacy, withIntermediateDirectories: false)
        try Data("keep".utf8).write(to: legacy.appending(path: "custom.txt"))
        model.reload()
        precondition(model.modStatus(trainerMod) == .outdated)
        precondition((try? Data(contentsOf: installed.appending(path: dll))) == Data("old".utf8))
        model.installMod(trainerMod)
        precondition(model.modStatus(trainerMod) == .installed && model.modError(in: .vietnamese) == nil)
        precondition(files.fileExists(atPath: legacy.appending(path: "custom.txt").path))
        try files.removeItem(at: legacy)
        precondition((try? Data(contentsOf: installed.appending(path: dll))) == Data("updated".utf8))
        precondition((try? Data(contentsOf: installed.appending(path: manifest))) == Data("updated manifest".utf8))

        let unexpected = installed.appending(path: "keep.txt")
        try Data().write(to: unexpected)
        model.uninstallMod(trainerMod)
        precondition(model.modStatus(trainerMod) == .installed && model.modError(in: .vietnamese) != nil)
        precondition(files.fileExists(atPath: unexpected.path))
        try files.removeItem(at: unexpected)

        let vietnamese = BundledMod.vietnamese
        let translationResource = folder.appending(path: "VietnameseLanguage")
        let translationInstall = mods.appending(path: "VietnameseLanguage")
        try files.createDirectory(at: translationResource, withIntermediateDirectories: false)
        let translationFiles = ["VietnameseLanguage.dll", "VietnameseLanguage.json", "VietnameseLanguage.pck"]
        for name in translationFiles.dropLast() {
            try Data(name.utf8).write(to: translationResource.appending(path: name))
        }
        model.installMod(vietnamese)
        precondition(model.modStatus(vietnamese) == .notInstalled && model.modError(in: .vietnamese) != nil)
        precondition(model.modStatus(trainerMod) == .installed && !files.fileExists(atPath: translationInstall.path))

        let pck = "VietnameseLanguage.pck"
        try Data(pck.utf8).write(to: translationResource.appending(path: pck))
        model.installMod(vietnamese)
        precondition(model.modStatus(vietnamese) == .installed && model.modError(in: .vietnamese) == nil)
        for name in translationFiles {
            precondition((try? Data(contentsOf: translationInstall.appending(path: name))) == Data(name.utf8))
        }

        try files.removeItem(at: translationInstall.appending(path: pck))
        model.reload()
        precondition(model.modStatus(vietnamese) == .incomplete)
        try Data("updated translation".utf8).write(to: translationResource.appending(path: pck))
        model.installMod(vietnamese)
        precondition(model.modStatus(vietnamese) == .installed && model.modError(in: .vietnamese) == nil)
        precondition((try? Data(contentsOf: translationInstall.appending(path: pck))) == Data("updated translation".utf8))

        let reloaded = CardToggleSettings(folder: settings, game: defaultGame, resources: nil)
        reloaded.reload()
        precondition(reloaded.game.path == game.path && reloaded.modStatus(trainerMod) == .installed)
        precondition(reloaded.modStatus(vietnamese) == .installed)
        reloaded.uninstallMod(trainerMod)
        precondition(reloaded.modStatus(trainerMod) == .notInstalled && reloaded.modError(in: .vietnamese) == nil && reloaded.restartRequired)
        precondition(reloaded.modStatus(vietnamese) == .installed)
        precondition(!files.fileExists(atPath: installed.path) && files.fileExists(atPath: otherMod.path))
        precondition(reloaded.enabled == [.merchantRemoval, .maxUpgrade])
        reloaded.update(.merchantRemoval, enabled: false)
        reloaded.reload()
        precondition(reloaded.enabled == [.maxUpgrade] && reloaded.error.isEmpty)
        precondition(!files.fileExists(atPath: installed.path))

        model.installMod(trainerMod)
        model.uninstallMod(vietnamese)
        precondition(model.modStatus(vietnamese) == .notInstalled && model.modError(in: .vietnamese) == nil)
        precondition(!files.fileExists(atPath: translationInstall.path) && files.fileExists(atPath: otherMod.path))
        precondition(model.modStatus(trainerMod) == .installed)
    }
}
