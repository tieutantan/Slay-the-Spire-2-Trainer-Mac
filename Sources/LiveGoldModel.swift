import Foundation
import Observation

@MainActor
@Observable
final class LiveGoldModel {
    enum Connection {
        case offline, waitingForRun, inRun
    }

    enum Message {
        case sending, applied, timedOut
        case failure(Error)

        func text(in language: TrainerLanguage) -> String {
            switch self {
            case .sending:
                language.text("Đang gửi tới game…", "Sending to the game…")
            case .applied:
                language.text("Game đã áp dụng gold.", "The game applied the new gold amount.")
            case .timedOut:
                language.text("Chưa nhận được xác nhận. Kiểm tra số gold hiện tại trước khi thử lại.",
                              "No confirmation received. Check your current gold before retrying.")
            case .failure(let error):
                language.text("Không gửi được yêu cầu.", "Could not send the request.") + " " + error.localizedDescription
            }
        }
    }

    private let folder: URL
    @ObservationIgnored private var session = ""
    @ObservationIgnored private var deadline = Date.distantPast

    var input = ""
    private(set) var gold: Int32?
    private(set) var connection: Connection = .offline
    private(set) var supportsStarsPerTurn = false
    private(set) var supportsOpeningEnergy = false
    private(set) var supportsMaxCardUpgrade = false
    private(set) var supportsRewardCardCount = false
    private(set) var message: Message?
    private(set) var pending: String?

    init(folder: URL = TrainerFiles.folder) {
        self.folder = folder
    }

    var connected: Bool { connection != .offline }

    var amount: Int32? {
        guard let value = Int32(input.trimmingCharacters(in: .whitespacesAndNewlines)), value >= 0 else { return nil }
        return value
    }

    func refresh() {
        let parts = readState()
        let nextSession = parts?[0] ?? ""
        if nextSession != session {
            session = nextSession
            input = ""
            message = nil
        }

        let nextGold = parts.flatMap { Int32($0[1]) }
        let nextConnection: Connection = nextGold != nil ? .inRun : (parts == nil ? .offline : .waitingForRun)
        let nextEnergySupport = parts?.dropFirst(3).first == "energy-capacity-refill"
        let nextUpgradeSupport = parts?.dropFirst(4).first == "max-card-upgrade"
        let nextRewardCardCountSupport = parts?.dropFirst(5).first == "reward-card-count-2"
        let nextStarsSupport = parts?.dropFirst(6).first == "base-stars-per-turn"
        if supportsStarsPerTurn != nextStarsSupport { supportsStarsPerTurn = nextStarsSupport }
        if gold != nextGold { gold = nextGold }
        if connection != nextConnection { connection = nextConnection }
        if supportsOpeningEnergy != nextEnergySupport { supportsOpeningEnergy = nextEnergySupport }
        if supportsMaxCardUpgrade != nextUpgradeSupport { supportsMaxCardUpgrade = nextUpgradeSupport }
        if supportsRewardCardCount != nextRewardCardCountSupport { supportsRewardCardCount = nextRewardCardCountSupport }

        if let pending {
            if parts?[2] == pending {
                message = .applied
                self.pending = nil
            } else if Date() > deadline {
                message = .timedOut
                self.pending = nil
            }
        }
    }

    private func readState() -> [String]? {
        let file = folder.appending(path: "live-state")
        guard let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
              modified.timeIntervalSinceNow > -4,
              let state = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        let parts = state.components(separatedBy: "\n")
        return parts.count >= 3 ? parts : nil
    }

    func apply() {
        let expectedSession = session
        refresh()
        guard !session.isEmpty, session == expectedSession, pending == nil, let amount else { return }
        let id = UUID().uuidString
        deadline = Date().addingTimeInterval(5)
        let request = [session, id, String(amount), String(Int(deadline.timeIntervalSince1970))].joined(separator: "\n")
        do {
            try Data(request.utf8).write(to: folder.appending(path: "live-request"), options: .atomic)
            pending = id
            message = .sending
        } catch {
            message = .failure(error)
        }
    }
}
