import SwiftUI

@MainActor
struct NumberSettingView: View {
    let kind: NumberSetting.Kind
    let symbol: String
    let tint: Color
    let language: TrainerLanguage
    let needsGameRestart: Bool

    @StateObject private var model: NumberSetting
    @FocusState private var editingValue: Bool

    init(
        kind: NumberSetting.Kind,
        symbol: String,
        tint: Color,
        language: TrainerLanguage,
        needsGameRestart: Bool
    ) {
        self.kind = kind
        self.symbol = symbol
        self.tint = tint
        self.language = language
        self.needsGameRestart = needsGameRestart
        _model = StateObject(wrappedValue: NumberSetting(kind: kind))
    }

    var body: some View {
        let title = kind.title(in: language)
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                TrainerPanelHeading(title: title, symbol: symbol, tint: tint)

                Text(kind.detail(in: language))
                    .font(.system(size: 12))
                    .foregroundStyle(TrainerPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    TextField(title, text: $model.input,
                              prompt: Text(kind.prompt(in: language)).foregroundStyle(TrainerPalette.muted))
                        .focused($editingValue)
                        .trainerAmountField(focused: editingValue, tint: tint)
                        .onSubmit(model.save)

                    Button(language.applyLabel, action: model.save)
                        .buttonStyle(TrainerActionStyle(tint: tint, width: 74))
                        .disabled(!model.canSave)
                }

                Text(model.feedback(in: language))
                    .font(.system(size: 12))
                    .foregroundStyle(model.hasFeedbackError ? TrainerPalette.error : TrainerPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)

                if needsGameRestart {
                    TrainerRestartNotice(language: language)
                }
            }
            .frame(width: 298)
        }
        .onAppear(perform: model.load)
    }
}
