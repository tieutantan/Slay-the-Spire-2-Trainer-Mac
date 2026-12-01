import Foundation
import Observation
import os

enum LiveGoldModelTests {
    @MainActor
    static func run(in folder: URL) throws {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: false)

        let state = folder.appending(path: "live-state")
        let request = folder.appending(path: "live-request")
        let model = LiveGoldModel(folder: folder)
        model.refresh()
        precondition(model.connection == .offline)

        try Data("\n\n".utf8).write(to: state, options: .atomic)
        model.refresh()
        precondition(model.connection == .waitingForRun && model.gold == nil)

        try Data("run\n12\n".utf8).write(to: state, options: .atomic)
        model.refresh()
        precondition(model.connection == .inRun && model.gold == 12)
        precondition(!model.supportsOpeningEnergy && !model.supportsMaxCardUpgrade && !model.supportsRewardCardCount && !model.supportsStarsPerTurn)

        let capabilities = "\nenergy-capacity-refill\nmax-card-upgrade\nreward-card-count-2\nbase-stars-per-turn"
        let heartbeat = Data(("run\n12\n" + capabilities).utf8)
        try heartbeat.write(to: state, options: .atomic)
        model.refresh()
        precondition(model.supportsOpeningEnergy && model.supportsMaxCardUpgrade && model.supportsRewardCardCount && model.supportsStarsPerTurn)

        for invalid in ["", "-1", "1.5", "2147483648"] {
            model.input = invalid
            model.apply()
            precondition(model.pending == nil && !files.fileExists(atPath: request.path))
        }
        model.input = " 0 "

        let heartbeatChanges = OSAllocatedUnfairLock(initialState: 0)
        withObservationTracking {
            _ = (model.gold, model.input, model.connection, model.supportsOpeningEnergy, model.supportsMaxCardUpgrade, model.supportsRewardCardCount)
        } onChange: {
            heartbeatChanges.withLock { $0 += 1 }
        }
        try heartbeat.write(to: state, options: .atomic)
        model.refresh()
        precondition(heartbeatChanges.withLock { $0 } == 0, "An unchanged heartbeat notified SwiftUI")

        model.apply()
        let payload = try String(contentsOf: request, encoding: .utf8).components(separatedBy: "\n")
        precondition(payload.count == 4 && payload[0] == "run" && payload[2] == "0")
        precondition(UUID(uuidString: payload[1]) != nil && payload[1] == model.pending)
        precondition(Int(payload[3]) != nil)
        precondition(model.message?.text(in: .vietnamese) == "Đang gửi tới game…")
        precondition(model.message?.text(in: .english) == "Sending to the game…")
        model.input = "100"
        model.apply()
        precondition((try? String(contentsOf: request, encoding: .utf8)) == payload.joined(separator: "\n"))
        model.input = " 0 "
        try files.removeItem(at: request)

        let connectionChanges = OSAllocatedUnfairLock(initialState: 0)
        withObservationTracking {
            _ = (model.connection, model.supportsOpeningEnergy, model.supportsMaxCardUpgrade, model.supportsRewardCardCount)
        } onChange: {
            connectionChanges.withLock { $0 += 1 }
        }
        try Data(("run\n0\n" + payload[1] + capabilities).utf8).write(to: state, options: .atomic)
        model.refresh()
        precondition(model.gold == 0 && model.pending == nil && model.input == " 0 ")
        precondition(model.message?.text(in: .english) == "The game applied the new gold amount.")
        precondition(connectionChanges.withLock { $0 } == 0, "A gold change notified the header")

        model.input = "99"
        try Data(("another-run\n15\n" + capabilities).utf8).write(to: state, options: .atomic)
        model.apply()
        precondition(!files.fileExists(atPath: request.path) && model.input.isEmpty && model.gold == 15)

        try files.setAttributes([.modificationDate: Date().addingTimeInterval(-10)], ofItemAtPath: state.path)
        model.refresh()
        precondition(model.connection == .offline && model.gold == nil)

        try Data("run\n12".utf8).write(to: state, options: .atomic)
        model.refresh()
        precondition(model.connection == .offline)

        try heartbeat.write(to: state, options: .atomic)
        model.refresh()
        try files.createDirectory(at: request, withIntermediateDirectories: false)
        model.input = "20"
        model.apply()
        precondition(model.pending == nil && model.message != nil)
    }
}
