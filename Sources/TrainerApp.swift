import SwiftUI
import UniformTypeIdentifiers

// Use the State property wrapper on Command Line Tools without the SwiftUI macro plugin.
private typealias TrainerState<Value> = State<Value>

@main
struct TrainerApp: App {
    var body: some Scene {
        Window("Slay the Spire 2 Trainer", id: "trainer") {
            TrainerView()
                .frame(width: 748)
                .preferredColorScheme(.dark)
        }
        .windowResizability(.contentSize)
    }
}

@MainActor
struct TrainerView: View {
    @TrainerState private var gold = LiveGoldModel()
    @TrainerState private var modsExpanded = false
    @StateObject private var cards = CardToggleSettings()
    private static let icon = Bundle.main.url(forResource: "AppIcon", withExtension: "icns")
        .flatMap { NSImage(contentsOf: $0) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            HStack(alignment: .top, spacing: 16) {
                LiveGoldView(model: gold)
                    .frame(maxWidth: .infinity)
                    .trainerPanel()

                CardTogglesView(model: cards, needsGameRestart: gold.connected && !gold.supportsMaxCardUpgrade)
                    .frame(width: 218)
                    .trainerPanel()
            }
            .fixedSize(horizontal: false, vertical: true)

            OpeningEnergyView(needsGameRestart: gold.connected && !gold.supportsOpeningEnergy)
                .trainerPanel()
                .fixedSize(horizontal: false, vertical: true)

            modPanel
                .trainerPanel()
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .background(TrainerPalette.background)
        .onAppear(perform: cards.reload)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            cards.reload()
        }
    }

    private var modPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                modsExpanded.toggle()
            } label: {
                TrainerPanelHeading(title: "Quản lý mod", symbol: "shippingbox", tint: TrainerPalette.lavender)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(modsExpanded ? "Đang mở" : "Đang thu gọn")

            if modsExpanded {
                modControls
            }
        }
    }

    private var modControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(cards.hasGame ? (cards.game.path as NSString).abbreviatingWithTildeInPath : ModStatus.gameMissing.rawValue)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button("Chọn game…", action: chooseGame)
                    .buttonStyle(TrainerActionStyle(tint: TrainerPalette.lavender, width: 100))
            }

            ForEach(BundledMod.allCases, id: \.self) { mod in
                modRow(mod)
            }

            if !cards.modError.isEmpty {
                Label(cards.modError, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.error)
                    .fixedSize(horizontal: false, vertical: true)
            } else if cards.restartRequired {
                Label("Nếu game đang mở, hãy thoát hẳn rồi mở lại.", systemImage: "arrow.clockwise")
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.gold)
            }
        }
    }

    private func modRow(_ mod: BundledMod) -> some View {
        let status = cards.modStatus(mod)
        let installTitle = status == .installed ? "Cài lại mod" : "Cài mod"
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(mod.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(TrainerPalette.ink)
                if cards.hasGame {
                    Text(status.rawValue)
                        .font(.system(size: 12))
                        .foregroundStyle(TrainerPalette.muted)
                }
            }
            Spacer()
            Button(installTitle) { cards.installMod(mod) }
                .buttonStyle(TrainerActionStyle(tint: TrainerPalette.mint, width: 100))
                .accessibilityLabel("\(installTitle) \(mod.title)")
                .disabled(!cards.hasGame)
            Button("Gỡ mod") { cards.uninstallMod(mod) }
                .buttonStyle(TrainerActionStyle(tint: TrainerPalette.error, width: 84))
                .accessibilityLabel("Gỡ mod \(mod.title)")
                .disabled(status != .installed && status != .incomplete)
        }
        .padding(10)
        .trainerInset(cornerRadius: 11)
    }

    private func chooseGame() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = cards.game.deletingLastPathComponent()
        panel.message = "Chọn SlayTheSpire2.app trong thư viện Steam của bạn."
        panel.prompt = "Chọn game"
        if panel.runModal() == .OK, let game = panel.url {
            cards.selectGame(game)
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            if let icon = Self.icon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 68, height: 68)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("TRAINER  /  RUN SOLO")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(TrainerPalette.lavender)

                Text("Slay the Spire 2")
                    .font(.system(size: 36, weight: .bold, design: .serif))
                    .foregroundStyle(TrainerPalette.ink)
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer(minLength: 12)
            connectionBadge
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 21)
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(
                    LinearGradient(
                        colors: [TrainerPalette.banner, TrainerPalette.panel, TrainerPalette.background],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(TrainerPalette.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private var connectionBadge: some View {
        let (title, tint) = switch gold.connection {
        case .offline: ("Chưa kết nối", TrainerPalette.muted)
        case .waitingForRun: ("Chờ vào run solo", TrainerPalette.gold)
        case .inRun: ("Đang trong run", TrainerPalette.mint)
        }

        return Label {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
        } icon: {
            Image(systemName: gold.connected ? "link" : "link.badge.plus")
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(tint.opacity(0.10), in: Capsule())
        .overlay { Capsule().strokeBorder(tint.opacity(0.23), lineWidth: 1) }
        .accessibilityLabel("Trạng thái game: \(title)")
    }
}

enum TrainerPalette {
    static let background = Color(red: 0.066, green: 0.057, blue: 0.10)
    static let panel = Color(red: 0.111, green: 0.094, blue: 0.155)
    static let inset = Color(red: 0.079, green: 0.065, blue: 0.116)
    static let banner = Color(red: 0.23, green: 0.137, blue: 0.33)
    static let border = Color(red: 0.24, green: 0.209, blue: 0.31)
    static let ink = Color(red: 0.98, green: 0.952, blue: 0.93)
    static let muted = Color(red: 0.72, green: 0.68, blue: 0.78)
    static let lavender = Color(red: 0.797, green: 0.697, blue: 1)
    static let gold = Color(red: 1, green: 0.797, blue: 0.427)
    static let mint = Color(red: 0.51, green: 0.88, blue: 0.73)
    static let error = Color(red: 1, green: 0.64, blue: 0.65)
}

struct TrainerPanelHeading: View {
    let title: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)

            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(TrainerPalette.ink)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

struct TrainerRestartNotice: View {
    var body: some View {
        Label("Game đang dùng mod cũ. Thoát hẳn rồi mở lại game.", systemImage: "arrow.clockwise")
            .font(.system(size: 12))
            .foregroundStyle(TrainerPalette.gold)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    func trainerPanel() -> some View {
        self
            .padding(18)
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .background(TrainerPalette.panel, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(TrainerPalette.border, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }

    func trainerAmountField(focused: Bool, tint: Color) -> some View {
        self
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(TrainerPalette.ink)
            .padding(.horizontal, 11)
            .frame(height: 36)
            .trainerInset(cornerRadius: 8, border: focused ? tint : TrainerPalette.border)
    }

    func trainerInset(cornerRadius: CGFloat, border: Color = TrainerPalette.border) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        return background(TrainerPalette.inset, in: shape)
            .overlay {
                shape.strokeBorder(border, lineWidth: 1).allowsHitTesting(false)
            }
    }
}

struct TrainerActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    let tint: Color
    let width: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .frame(width: width, height: 36)
            .foregroundStyle(isEnabled ? TrainerPalette.background : TrainerPalette.muted)
            .background(
                isEnabled ? tint.opacity(configuration.isPressed ? 0.75 : 1) : TrainerPalette.border,
                in: RoundedRectangle(cornerRadius: 8)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}
