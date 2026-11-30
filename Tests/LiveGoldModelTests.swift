import Foundation
import Observation
import os

// Build with swiftc Sources/{TrainerFiles,LiveGoldModel}.swift Tests/LiveGoldModelTests.swift.
@main
struct LiveGoldModelTests {
    @MainActor
    static func main() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appending(path: UUID().uuidString)
        try files.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: folder) }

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
        precondition(!model.supportsOpeningEnergy && !model.supportsMaxCardUpgrade)

        let capabilities = "\nenergy-capacity-refill\nmax-card-upgrade"
        let heartbeat = Data(("run\n12\n" + capabilities).utf8)
        try heartbeat.write(to: state, options: .atomic)
        model.refresh()
        precondition(model.supportsOpeningEnergy && model.supportsMaxCardUpgrade)
        model.input = " 0 "

        let heartbeatChanges = OSAllocatedUnfairLock(initialState: 0)
        withObservationTracking {
            _ = (model.gold, model.input, model.connection, model.supportsOpeningEnergy, model.supportsMaxCardUpgrade)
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
        try files.removeItem(at: request)

        let connectionChanges = OSAllocatedUnfairLock(initialState: 0)
        withObservationTracking {
            _ = (model.connection, model.supportsOpeningEnergy, model.supportsMaxCardUpgrade)
        } onChange: {
            connectionChanges.withLock { $0 += 1 }
        }
        try Data(("run\n0\n" + payload[1] + capabilities).utf8).write(to: state, options: .atomic)
        model.refresh()
        precondition(model.gold == 0 && model.pending == nil && model.input == " 0 ")
        precondition(connectionChanges.withLock { $0 } == 0, "A gold change notified the header")

        model.input = "99"
        try Data(("another-run\n15\n" + capabilities).utf8).write(to: state, options: .atomic)
        model.apply()
        precondition(!files.fileExists(atPath: request.path) && model.input.isEmpty && model.gold == 15)

        try files.setAttributes([.modificationDate: Date().addingTimeInterval(-10)], ofItemAtPath: state.path)
        model.refresh()
        precondition(model.connection == .offline && model.gold == nil)
    }
}
