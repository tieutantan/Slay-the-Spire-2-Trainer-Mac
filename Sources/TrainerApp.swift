import SwiftUI

// Use the State property wrapper on Command Line Tools without the SwiftUI macro plugin.
typealias TrainerState<Value> = State<Value>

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
    @AppStorage(TrainerLanguage.preferenceKey) private var language: TrainerLanguage = .vietnamese
    @TrainerState private var gold = LiveGoldModel()
    @TrainerState private var showsSettings = false
    @StateObject private var cards = CardToggleSettings()
    private static let icon = Bundle.main.url(forResource: "AppIcon", withExtension: "icns")
        .flatMap { NSImage(contentsOf: $0) }
    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String

    private var outdatedMods: [BundledMod] {
        BundledMod.allCases.filter { cards.modStatus($0) == .outdated }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            if !outdatedMods.isEmpty {
                outdatedModsBanner
                    .trainerPanel()
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(alignment: .top, spacing: 16) {
                LiveGoldView(model: gold, language: language)
                    .frame(maxWidth: .infinity)
                    .trainerPanel()

                CardTogglesView(model: cards, language: language, needsGameRestart: gold.connected && !gold.supportsMaxCardUpgrade)
                    .frame(width: 218)
                    .trainerPanel()
            }
            .fixedSize(horizontal: false, vertical: true)

            NumberSettingView(kind: .openingEnergy, symbol: "bolt.fill", tint: TrainerPalette.mint,
                              language: language, needsGameRestart: gold.connected && !gold.supportsOpeningEnergy)
                .trainerPanel()
                .fixedSize(horizontal: false, vertical: true)

            NumberSettingView(kind: .starsPerTurn, symbol: "star.fill", tint: TrainerPalette.gold,
                              language: language, needsGameRestart: gold.connected && !gold.supportsStarsPerTurn)
                .trainerPanel()
                .fixedSize(horizontal: false, vertical: true)

            NumberSettingView(kind: .rewardCardCount, symbol: "rectangle.stack.fill", tint: TrainerPalette.lavender,
                              language: language, needsGameRestart: gold.connected && !gold.supportsRewardCardCount)
                .trainerPanel()
                .fixedSize(horizontal: false, vertical: true)

            supportFooter
        }
        .padding(22)
        .background(TrainerPalette.background)
        .sheet(isPresented: $showsSettings) {
            TrainerSettingsView(language: $language, cards: cards)
        }
        .onAppear(perform: cards.reload)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            cards.reload()
        }
    }

    private var outdatedModsBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(outdatedMods, id: \.self) { mod in
                HStack(spacing: 12) {
                    Label(
                        language.text("Bản mod \(mod.title(in: language)) trong game đã cũ.",
                                      "The \(mod.title(in: language)) mod in the game is outdated."),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TrainerPalette.gold)

                    Spacer()

                    Button(language.text("Cập nhật mod", "Update mod")) { cards.installMod(mod) }
                        .buttonStyle(TrainerActionStyle(tint: TrainerPalette.gold, width: 118))
                }
            }

            if let error = cards.modError(in: language) {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.error)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var supportFooter: some View {
        HStack(spacing: 14) {
            Text(language.text("Sự ủng hộ của bạn giúp mình tiếp tục cập nhật Trainer.",
                               "Your support helps me keep the Trainer up to date."))
                .font(.system(size: 12))
                .foregroundStyle(TrainerPalette.muted)

            Spacer(minLength: 0)

            Link(destination: URL(string: "https://ko-fi.com/tan1111")!) {
                Label(language.supportLabel, systemImage: "cup.and.saucer")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(TrainerPalette.gold)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(TrainerPalette.gold.opacity(0.08), in: Capsule())
                    .overlay { Capsule().strokeBorder(TrainerPalette.gold.opacity(0.28)).allowsHitTesting(false) }
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .help(language.text("Mở Ko-fi trong trình duyệt", "Open Ko-fi in your browser"))
        }
        .padding(.horizontal, 4)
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
                Text(language.text("TRAINER  /  CHƠI SOLO", "TRAINER  /  SOLO RUN"))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(TrainerPalette.lavender)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Slay the Spire 2")
                        .font(.system(size: 36, weight: .bold, design: .serif))
                        .foregroundStyle(TrainerPalette.ink)
                        .accessibilityAddTraits(.isHeader)

                    if let version = Self.version {
                        Text("v\(version)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(TrainerPalette.muted)
                            .accessibilityLabel(language.text("Phiên bản \(version)", "Version \(version)"))
                    }
                }
            }

            Spacer(minLength: 12)
            connectionBadge

            Button {
                showsSettings = true
            } label: {
                Label(language.text("Cài đặt", "Settings"), systemImage: "gearshape")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(TrainerPalette.lavender)
                    .frame(width: 36, height: 36)
                    .trainerInset(cornerRadius: 9)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(language.text("Cài đặt", "Settings"))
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
        case .offline: (language.text("Chưa kết nối", "Disconnected"), TrainerPalette.muted)
        case .waitingForRun: (language.text("Chờ vào run solo", "Waiting for a solo run"), TrainerPalette.gold)
        case .inRun: (language.text("Đang trong run", "In a run"), TrainerPalette.mint)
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
        .accessibilityLabel(language.text("Trạng thái game: \(title)", "Game status: \(title)"))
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
    let language: TrainerLanguage

    var body: some View {
        Label(
            language.text("Game đang dùng mod cũ. Thoát hẳn rồi mở lại game.",
                          "The game is using an older mod. Quit and reopen the game."),
            systemImage: "arrow.clockwise"
        )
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
