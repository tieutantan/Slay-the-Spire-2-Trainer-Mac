import SwiftUI

struct LiveGoldView: View {
    @ObservedObject var model: LiveGoldModel
    @FocusState private var editingGold: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TrainerPanelHeading(title: "Chỉnh gold", symbol: "circle.hexagongrid.fill", tint: TrainerPalette.gold)

            VStack(alignment: .leading, spacing: 2) {
                Text("Gold hiện tại")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.muted)

                Text(model.gold?.formatted() ?? "—")
                    .font(.system(size: 39, weight: .semibold, design: .monospaced))
                    .foregroundStyle(model.gold == nil ? TrainerPalette.muted : TrainerPalette.gold)
                    .accessibilityLabel(model.gold?.formatted() ?? "Chưa có dữ liệu")
            }
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(TrainerPalette.inset, in: RoundedRectangle(cornerRadius: 11))
            .overlay {
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(TrainerPalette.border, lineWidth: 1)
                    .allowsHitTesting(false)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Gold mới")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TrainerPalette.muted)
                    .accessibilityHidden(true)

                HStack(spacing: 10) {
                    TextField("Gold mới", text: $model.input, prompt: Text("Nhập số gold").foregroundStyle(TrainerPalette.muted))
                        .focused($editingGold)
                        .trainerAmountField(focused: editingGold, tint: TrainerPalette.gold)
                        .onSubmit(model.apply)

                    Button(action: model.apply) {
                        if model.pending == nil {
                            Label("Áp dụng ngay", systemImage: "arrow.right")
                                .labelStyle(.titleAndIcon)
                        } else {
                            Text("Đang gửi…")
                        }
                    }
                    .buttonStyle(TrainerActionStyle(tint: TrainerPalette.gold, width: 126))
                    .disabled(model.amount == nil || model.pending != nil)
                }
                .disabled(model.gold == nil)
            }

            if let feedback {
                Label(feedback.text, systemImage: feedback.symbol)
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task {
            while !Task.isCancelled {
                model.refresh()
                try? await Task.sleep(for: .milliseconds(350))
            }
        }
    }

    private var feedback: (text: String, symbol: String)? {
        if !model.message.isEmpty {
            return (model.message, model.pending == nil ? "info.circle" : "clock")
        }
        if model.gold == nil {
            return model.connected
                ? ("Vào một run solo để chỉnh gold.", "info.circle")
                : ("Mở game và bật mod Merchant Multi Remove. Nếu vừa cài hoặc cập nhật trainer, hãy khởi động lại game.", "info.circle")
        }
        return nil
    }
}

@MainActor
final class LiveGoldModel: ObservableObject {
    private let folder = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Application Support/Slay the Spire 2 Trainer")
    @Published var input = ""
    @Published var gold: Int32?
    @Published var connected = false
    @Published private(set) var supportsOpeningEnergy = false
    @Published private(set) var supportsMaxCardUpgrade = false
    @Published var message = ""
    @Published var pending: String?
    private var session = ""
    private var deadline = Date.distantPast
    var amount: Int32? {
        guard let value = Int32(input.trimmingCharacters(in: .whitespacesAndNewlines)), value >= 0 else { return nil }
        return value
    }

    func refresh() {
        let file = folder.appending(path: "live-state")
        let parts = (try? String(contentsOf: file, encoding: .utf8))?.components(separatedBy: "\n")
        let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        let freshParts = (modified?.timeIntervalSinceNow ?? -.infinity) > -4 ? parts : nil
        connected = (freshParts?.count ?? 0) >= 3
        supportsOpeningEnergy = freshParts?.dropFirst(3).first == "energy-capacity-refill"
        supportsMaxCardUpgrade = freshParts?.dropFirst(4).first == "max-card-upgrade"
        let next = connected ? freshParts![0] : ""
        if next != session {
            session = next
            input = ""
            message = ""
        }
        gold = connected ? Int32(freshParts![1]) : nil
        if let pending {
            if connected && freshParts![2] == pending {
                message = "Game đã áp dụng gold."
                self.pending = nil
            } else if Date() > deadline {
                message = "Chưa nhận được xác nhận. Kiểm tra số gold hiện tại trước khi thử lại."
                self.pending = nil
            }
        }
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
            message = "Đang gửi tới game…"
        } catch {
            message = error.localizedDescription
        }
    }
}
