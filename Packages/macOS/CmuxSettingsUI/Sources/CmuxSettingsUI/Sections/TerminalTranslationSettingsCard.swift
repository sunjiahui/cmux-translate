import CmuxSettings
import SwiftUI

/// Controls hover and selection translation in terminal panes.
@MainActor
struct TerminalTranslationSettingsCard: View {
    @State private var enabled: DefaultsValueModel<Bool>
    @State private var hoverEnabled: DefaultsValueModel<Bool>
    @State private var selectionEnabled: DefaultsValueModel<Bool>
    @State private var hoverDelay: DefaultsValueModel<Int>
    @State private var sourceLanguage: DefaultsValueModel<String>
    @State private var targetLanguage: DefaultsValueModel<String>
    @State private var engine: DefaultsValueModel<String>
    @State private var baseURL: DefaultsValueModel<String>
    @State private var model: DefaultsValueModel<String>
    @State private var apiKey: SecretValueModel
    @State private var apiKeyDraft = ""

    private struct LanguageOption: Identifiable {
        let id: String
        let title: String
    }

    private var sourceLanguages: [LanguageOption] {
        [
            .init(id: "auto", title: String(localized: "settings.terminal.translation.language.auto", defaultValue: "Automatic")),
            .init(id: "en", title: String(localized: "settings.terminal.translation.language.en", defaultValue: "English")),
            .init(id: "zh-Hans", title: String(localized: "settings.terminal.translation.language.zhHans", defaultValue: "Simplified Chinese")),
            .init(id: "zh-Hant", title: String(localized: "settings.terminal.translation.language.zhHant", defaultValue: "Traditional Chinese")),
            .init(id: "ja", title: String(localized: "settings.terminal.translation.language.ja", defaultValue: "Japanese")),
            .init(id: "ko", title: String(localized: "settings.terminal.translation.language.ko", defaultValue: "Korean")),
            .init(id: "fr", title: String(localized: "settings.terminal.translation.language.fr", defaultValue: "French")),
            .init(id: "de", title: String(localized: "settings.terminal.translation.language.de", defaultValue: "German")),
            .init(id: "es", title: String(localized: "settings.terminal.translation.language.es", defaultValue: "Spanish")),
            .init(id: "pt", title: String(localized: "settings.terminal.translation.language.pt", defaultValue: "Portuguese")),
            .init(id: "it", title: String(localized: "settings.terminal.translation.language.it", defaultValue: "Italian")),
            .init(id: "ru", title: String(localized: "settings.terminal.translation.language.ru", defaultValue: "Russian")),
            .init(id: "ar", title: String(localized: "settings.terminal.translation.language.ar", defaultValue: "Arabic")),
        ]
    }

    private var targetLanguages: [LanguageOption] {
        Array(sourceLanguages.dropFirst())
    }

    init(
        defaultsStore: UserDefaultsSettingsStore,
        catalog: SettingCatalog,
        secretStore: SecretFileStore,
        errorLog: SettingsErrorLog
    ) {
        _enabled = State(initialValue: DefaultsValueModel(
            store: defaultsStore,
            key: catalog.terminal.translationEnabled
        ))
        _hoverEnabled = State(initialValue: DefaultsValueModel(
            store: defaultsStore,
            key: catalog.terminal.translationHoverEnabled
        ))
        _selectionEnabled = State(initialValue: DefaultsValueModel(
            store: defaultsStore,
            key: catalog.terminal.translationSelectionEnabled
        ))
        _hoverDelay = State(initialValue: DefaultsValueModel(
            store: defaultsStore,
            key: catalog.terminal.translationHoverDelayMilliseconds
        ))
        _sourceLanguage = State(initialValue: DefaultsValueModel(
            store: defaultsStore,
            key: catalog.terminal.translationSourceLanguage
        ))
        _targetLanguage = State(initialValue: DefaultsValueModel(
            store: defaultsStore,
            key: catalog.terminal.translationTargetLanguage
        ))
        _engine = State(initialValue: DefaultsValueModel(
            store: defaultsStore,
            key: catalog.terminal.translationEngine
        ))
        _baseURL = State(initialValue: DefaultsValueModel(
            store: defaultsStore,
            key: catalog.terminal.translationOpenAIBaseURL
        ))
        _model = State(initialValue: DefaultsValueModel(
            store: defaultsStore,
            key: catalog.terminal.translationOpenAIModel
        ))
        _apiKey = State(initialValue: SecretValueModel(
            store: secretStore,
            key: catalog.terminal.translationOpenAIAPIKey,
            errorLog: errorLog
        ))
    }

    var body: some View {
        SettingsCard {
            SettingsCardRow(
                configurationReview: .json("terminal.translation.enabled"),
                String(localized: "settings.terminal.translation.enabled", defaultValue: "Translate Terminal Text"),
                subtitle: String(localized: "settings.terminal.translation.enabled.subtitle", defaultValue: "Translate words under the pointer and selected terminal text. Disabled by default.")
            ) {
                Toggle("", isOn: Binding(get: { enabled.current }, set: { enabled.set($0) }))
                    .labelsHidden()
                    .controlSize(.small)
                    .accessibilityIdentifier("SettingsTerminalTranslationToggle")
            }
            SettingsCardDivider()
            SettingsCardRow(
                configurationReview: .json("terminal.translation.hoverEnabled"),
                String(localized: "settings.terminal.translation.hover", defaultValue: "Translate Word with ⇧⌥"),
                subtitle: String(localized: "settings.terminal.translation.hover.subtitle", defaultValue: "Translate a word while holding ⇧⌥ over it.")
            ) {
                Toggle("", isOn: Binding(get: { hoverEnabled.current }, set: { hoverEnabled.set($0) }))
                    .labelsHidden()
                    .controlSize(.small)
                    .disabled(!enabled.current)
            }
            if hoverEnabled.current {
                SettingsCardDivider()
                SettingsCardRow(
                    configurationReview: .json("terminal.translation.hoverDelayMilliseconds"),
                    String(localized: "settings.terminal.translation.hoverDelay", defaultValue: "Hover Delay"),
                    controlWidth: 220
                ) {
                    Slider(
                        value: Binding(
                            get: { Double(hoverDelay.current) },
                            set: { hoverDelay.set(Int($0.rounded())) }
                        ),
                        in: 200...3000,
                        step: 100
                    )
                    Text(verbatim: "\(hoverDelay.current) ms")
                    .monospacedDigit()
                }
            }
            SettingsCardDivider()
            SettingsCardRow(
                configurationReview: .json("terminal.translation.selectionEnabled"),
                String(localized: "settings.terminal.translation.selection", defaultValue: "Translate Selected Text"),
                subtitle: String(localized: "settings.terminal.translation.selection.subtitle", defaultValue: "Adds Translate Selection to the terminal context menu.")
            ) {
                Toggle("", isOn: Binding(get: { selectionEnabled.current }, set: { selectionEnabled.set($0) }))
                    .labelsHidden()
                    .controlSize(.small)
                    .disabled(!enabled.current)
            }
            if enabled.current {
                SettingsCardDivider()
                SettingsCardNote(String(
                    localized: "settings.terminal.translation.regionHint",
                    defaultValue: "Hold ⇧⌥ and point at a word to translate it, or drag a rectangle to translate a region, like a screenshot."
                ))
            }
            SettingsCardDivider()
            SettingsCardRow(
                configurationReview: .json("terminal.translation.sourceLanguage"),
                String(localized: "settings.terminal.translation.sourceLanguage", defaultValue: "Source Language")
            ) {
                Picker("", selection: Binding(get: { sourceLanguage.current }, set: { sourceLanguage.set($0) })) {
                    ForEach(sourceLanguages) { language in
                        Text(language.title).tag(language.id)
                    }
                }
                .labelsHidden()
                .frame(width: 190)
                .disabled(!enabled.current)
            }
            SettingsCardDivider()
            SettingsCardRow(
                configurationReview: .json("terminal.translation.targetLanguage"),
                String(localized: "settings.terminal.translation.targetLanguage", defaultValue: "Target Language")
            ) {
                Picker("", selection: Binding(get: { targetLanguage.current }, set: { targetLanguage.set($0) })) {
                    ForEach(targetLanguages) { language in
                        Text(language.title).tag(language.id)
                    }
                }
                .labelsHidden()
                .frame(width: 190)
                .disabled(!enabled.current)
            }
            SettingsCardDivider()
            SettingsCardRow(
                configurationReview: .json("terminal.translation.engine"),
                String(localized: "settings.terminal.translation.engine", defaultValue: "Translation Engine")
            ) {
                Picker("", selection: Binding(get: { engine.current }, set: { engine.set($0) })) {
                    Text(String(localized: "settings.terminal.translation.engine.system", defaultValue: "macOS Translation"))
                        .tag("system")
                    Text(String(localized: "settings.terminal.translation.engine.openAI", defaultValue: "OpenAI-Compatible API"))
                        .tag("openAICompatible")
                }
                .labelsHidden()
                .frame(width: 190)
                .disabled(!enabled.current)
            }
            if engine.current == "openAICompatible" {
                SettingsCardNote(String(
                    localized: "settings.terminal.translation.openAI.privacy",
                    defaultValue: "When using this engine, hovered words and selected terminal text are sent from this Mac to the configured API endpoint. Hover requests run automatically after the configured delay."
                ))
                SettingsCardDivider()
                SettingsCardRow(
                    configurationReview: .json("terminal.translation.openAICompatible.baseURL"),
                    String(localized: "settings.terminal.translation.baseURL", defaultValue: "API Base URL")
                ) {
                    TextField("", text: Binding(
                        get: { baseURL.current },
                        set: { baseURL.set($0) }
                    ))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 260)
                }
                SettingsCardDivider()
                SettingsCardRow(
                    configurationReview: .json("terminal.translation.openAICompatible.model"),
                    String(localized: "settings.terminal.translation.model", defaultValue: "Model")
                ) {
                    TextField(
                        String(localized: "settings.terminal.translation.model.placeholder", defaultValue: "Required model ID"),
                        text: Binding(
                            get: { model.current },
                            set: { model.set($0) }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 260)
                }
                SettingsCardDivider()
                SettingsCardRow(
                    configurationReview: .settingsOnly,
                    String(localized: "settings.terminal.translation.apiKey", defaultValue: "API Key"),
                    subtitle: apiKey.current.isEmpty
                        ? String(localized: "settings.terminal.translation.apiKey.subtitleUnset", defaultValue: "Stored in a private file, never in cmux.json.")
                        : String(localized: "settings.terminal.translation.apiKey.subtitleSet", defaultValue: "A private API key is configured.")
                ) {
                    HStack {
                        SecureField(
                            String(localized: "settings.terminal.translation.apiKey.placeholder", defaultValue: "API key"),
                            text: $apiKeyDraft
                        )
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 210)
                        Button(apiKey.current.isEmpty
                            ? String(localized: "settings.terminal.translation.apiKey.set", defaultValue: "Set")
                            : String(localized: "settings.terminal.translation.apiKey.change", defaultValue: "Change")
                        ) {
                            apiKey.set(apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines))
                            apiKeyDraft = ""
                        }
                        .disabled(apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        if !apiKey.current.isEmpty {
                            Button(String(localized: "settings.terminal.translation.apiKey.clear", defaultValue: "Clear")) {
                                apiKey.reset()
                                apiKeyDraft = ""
                            }
                        }
                    }
                }
            }
        }
        .task {
            enabled.startObserving()
            hoverEnabled.startObserving()
            selectionEnabled.startObserving()
            hoverDelay.startObserving()
            sourceLanguage.startObserving()
            targetLanguage.startObserving()
            engine.startObserving()
            baseURL.startObserving()
            model.startObserving()
            apiKey.startObserving()
        }
    }
}
