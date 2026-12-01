import SwiftUI
import UIKit

/// The player's own Claude API key and model, for live answers from counsel.
struct SettingsView: View {
    @ObservedObject private var settings = AISettings.shared
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var game: GameState
    @State private var confirmReset = false
    @State private var keyDraft = ""
    @State private var testState: TestState = .idle
    @AppStorage("speech.rate2") private var speechRate: Double = 0.58
    @AppStorage("speech.varied") private var variedVoices: Bool = true

    private enum TestState: Equatable {
        case idle, running, ok, failed(String)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(CounselEngine.allCases) { engine in
                        Button {
                            settings.engine = engine
                        } label: {
                            HStack(alignment: .top) {
                                Image(systemName: settings.engine == engine ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(settings.engine == engine ? Theme.gold : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(engine.label).foregroundStyle(.primary)
                                    Text(engine.detail).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    switch OnDeviceCounsel.status {
                    case .available:
                        Label("Apple Intelligence is ready on this iPhone.", systemImage: "checkmark.circle.fill")
                            .font(.caption).foregroundStyle(.green)
                    case .unavailable(let reason):
                        Label(reason, systemImage: "exclamationmark.circle.fill")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    if settings.activeEngine != settings.engine {
                        Text("Right now: \(settings.activeEngine.label), because your choice isn't available.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Answers from counsel")
                } footer: {
                    Text("This decides who answers the questions you type in a bench conference. Suggested questions always work.")
                }

                Section {
                    if settings.hasKey {
                        Label("API key saved on this iPhone", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                        Button("Remove key", role: .destructive) {
                            settings.removeKey()
                            testState = .idle
                        }
                    } else {
                        SecureField("sk-ant-…", text: $keyDraft)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Save key") {
                            settings.saveKey(keyDraft)
                            keyDraft = ""
                            testState = .idle
                        }
                        .disabled(keyDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text("Claude API key (optional)")
                } footer: {
                    Text("Create a key at console.anthropic.com (separate from a Claude Pro plan; billed per use). The key stays in this iPhone's Keychain and is only sent to Anthropic. Without a key, counsel answers from the case file.")
                }

                Section {
                    Picker("Model", selection: $settings.model) {
                        ForEach(CounselModel.allCases) { model in
                            Text(model.label).tag(model)
                        }
                    }
                    Text(settings.model.detail).font(.caption).foregroundStyle(.secondary)
                } header: {
                    Text("Counsel model")
                }

                if settings.hasKey {
                    Section {
                        Button {
                            testState = .running
                            Task { @MainActor in
                                do {
                                    try await ClaudeClient.test()
                                    testState = .ok
                                } catch {
                                    testState = .failed(error.localizedDescription)
                                }
                            }
                        } label: {
                            HStack {
                                Text("Test connection")
                                Spacer()
                                switch testState {
                                case .idle: EmptyView()
                                case .running: ProgressView()
                                case .ok: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                case .failed: Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
                                }
                            }
                        }
                        .disabled(testState == .running)
                        if case .failed(let message) = testState {
                            Text(message).font(.caption).foregroundStyle(.red)
                        }
                    }
                }

                Section {
                    HStack {
                        Image(systemName: "tortoise.fill").foregroundStyle(.secondary)
                        Slider(value: $speechRate, in: 0.4...0.75)
                        Image(systemName: "hare.fill").foregroundStyle(.secondary)
                    }
                    Toggle("A different voice for each speaker", isOn: $variedVoices)
                    ReadAloudButton(id: "settings-sample", lines: {
                        [SpeechReader.Line(text: "The court will come to order. Be seated.", speaker: "Bailiff"),
                         SpeechReader.Line(text: "Your Honor, the State is ready to proceed.", speaker: "Prosecutor"),
                         SpeechReader.Line(text: "The defense is ready, Your Honor.", speaker: "Defense lawyer")]
                    }, title: "Hear a sample")
                } header: {
                    Text("Read aloud")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Every statement, testimony, case summary and calendar matter has a speaker button. Each person keeps the same voice.")
                        if SpeechReader.upgradedVoiceCount == 0 {
                            Text("These are the phone's basic voices. For much more natural ones, download an Enhanced or Premium voice: iPhone Settings, Accessibility, Spoken Content, Voices, English, then pick a voice marked Enhanced or Premium (try Ava, Evan or Zoe). This app uses it automatically.")
                        } else {
                            Text("Using the \(SpeechReader.upgradedVoiceCount) Enhanced or Premium voices installed on this phone. More can be downloaded in iPhone Settings, Accessibility, Spoken Content, Voices.")
                        }
                    }
                }

                Section {
                    NavigationLink {
                        DeveloperDashboardView()
                    } label: {
                        Label("Developer dashboard", systemImage: "waveform.path.ecg")
                    }
                    if DiagnosticsCollector.hasReport {
                        ShareLink(item: DiagnosticsCollector.report()) {
                            Label("Share crash information", systemImage: "square.and.arrow.up")
                        }
                    }
                } header: {
                    Text("If the game crashes")
                } footer: {
                    Text("After a crash, open the dashboard or share the crash information. It lists what the game was doing and the report iOS keeps about the crash.")
                }

                Section {
                    Button(role: .destructive) { confirmReset = true } label: {
                        Label("Leave the Bench and Start Over", systemImage: "door.left.hand.open")
                    }
                } header: {
                    Text("Career")
                } footer: {
                    Text("Starts a brand-new career. Your county, cases and records from this one are erased.")
                }

                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(VersionBadge.text).foregroundStyle(.secondary).monospaced()
                    }
                }
            }
            .benchBackground()
            .confirmationDialog("Leave the bench? This erases your county, cases, and records.",
                                isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Leave the bench", role: .destructive) {
                    dismiss()
                    game.resetCareer()
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
