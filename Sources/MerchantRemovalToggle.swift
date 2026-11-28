import SwiftUI

struct MerchantRemovalToggle: View {
    @StateObject private var model = MerchantRemovalSetting()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TrainerPanelHeading(title: "Thương nhân", symbol: "storefront", tint: TrainerPalette.lavender)

            Toggle(isOn: Binding(get: { model.enabled }, set: model.update)) {
                Text("Xoá nhiều thẻ")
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

            Text("Áp dụng từ lần mua dịch vụ xoá thẻ tiếp theo trong run solo.")
                .font(.system(size: 12))
                .foregroundStyle(TrainerPalette.muted)
                .fixedSize(horizontal: false, vertical: true)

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
}

private final class MerchantRemovalSetting: ObservableObject {
    private let modName = "MerchantMultiRemove"
    private let enabledFile = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Application Support/Slay the Spire 2 Trainer/merchant-multi-remove.enabled")
    @Published private(set) var enabled = false
    @Published private(set) var error = ""

    func reload() {
        enabled = FileManager.default.fileExists(atPath: enabledFile.path)
        do { try installMod() } catch { self.error = error.localizedDescription }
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

    func update(_ value: Bool) {
        let files = FileManager.default
        do {
            if value {
                try installMod()
                try files.createDirectory(at: enabledFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data().write(to: enabledFile, options: .atomic)
            } else if files.fileExists(atPath: enabledFile.path) {
                try files.removeItem(at: enabledFile)
            }
            enabled = value
            error = ""
        } catch {
            self.error = error.localizedDescription
        }
    }
}
