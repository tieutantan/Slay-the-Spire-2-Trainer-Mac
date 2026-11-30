import Foundation

enum CardToggleTests {
    @MainActor
    static func run(in folder: URL) throws {
        let files = FileManager.default
        let settings = folder.appending(path: "settings")
        let game = folder.appending(path: "Game.app")
        let executableDir = game.appending(path: "Contents/MacOS")
        let resource = folder.appending(path: "MerchantMultiRemove")
        let installed = executableDir.appending(path: "mods/MerchantMultiRemove")
        let dll = "MerchantMultiRemove.dll"
        let manifest = "MerchantMultiRemove.json"
        let model = CardToggleSettings(folder: settings, game: game, resource: resource)
        model.reload()
        precondition(!model.error.isEmpty && !files.fileExists(atPath: installed.path))

        try files.createDirectory(at: executableDir, withIntermediateDirectories: true)
        try files.createDirectory(at: resource, withIntermediateDirectories: false)
        try Data("old".utf8).write(to: resource.appending(path: dll))
        try Data("{}".utf8).write(to: resource.appending(path: manifest))

        model.reload()
        precondition(model.enabled.isEmpty && model.error.isEmpty)
        precondition((try? Data(contentsOf: installed.appending(path: dll))) == Data("old".utf8))
        let manifestURL = installed.appending(path: manifest)
        precondition((try? Data(contentsOf: manifestURL)) == Data("{}".utf8))

        let oldDate = Date(timeIntervalSince1970: 100)
        try files.setAttributes([.modificationDate: oldDate], ofItemAtPath: manifestURL.path)
        try Data("updated".utf8).write(to: resource.appending(path: dll))
        model.reload()
        precondition((try? Data(contentsOf: installed.appending(path: dll))) == Data("updated".utf8))
        let attributes = try files.attributesOfItem(atPath: manifestURL.path)
        precondition(attributes[.modificationDate] as? Date == oldDate)

        model.update(.merchantRemoval, enabled: true)
        model.update(.maxUpgrade, enabled: true)
        precondition(model.enabled == [.merchantRemoval, .maxUpgrade] && model.error.isEmpty)
        model.update(.merchantRemoval, enabled: false)
        precondition(model.enabled == [.maxUpgrade])

        let reloaded = CardToggleSettings(folder: settings, game: game, resource: resource)
        reloaded.reload()
        precondition(reloaded.enabled == [.maxUpgrade] && reloaded.error.isEmpty)

        let missingMod = CardToggleSettings(folder: settings, game: game, resource: nil)
        missingMod.reload()
        precondition(missingMod.enabled == [.maxUpgrade] && !missingMod.error.isEmpty)
        missingMod.update(.merchantRemoval, enabled: true)
        precondition(missingMod.enabled == [.maxUpgrade] && !missingMod.error.isEmpty)
        precondition(!files.fileExists(atPath: settings.appending(path: CardToggle.merchantRemoval.rawValue).path))
        missingMod.update(.maxUpgrade, enabled: false)
        precondition(missingMod.enabled.isEmpty && missingMod.error.isEmpty)
        precondition(!files.fileExists(atPath: settings.appending(path: CardToggle.maxUpgrade.rawValue).path))
    }
}
