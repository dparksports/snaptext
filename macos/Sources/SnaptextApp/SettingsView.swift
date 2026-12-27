import SwiftUI
import SnaptextCore

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var permissions: PermissionsManager

    var body: some View {
        TabView {
            GeneralSettingsTab(settings: settings)
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            CaptureTextSettingsTab(settings: settings)
                .tabItem {
                    Label("Text & Speech", systemImage: "text.viewfinder")
                }

            PermissionsSettingsTab(permissions: permissions)
                .tabItem {
                    Label("Permissions", systemImage: "lock.shield")
                }
        }
        .frame(width: 460, height: 340)
        .onAppear {
            permissions.refresh()
        }
    }
}

private struct GeneralSettingsTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section("Clipboard & Pasting") {
                Toggle("Auto-paste after capture (⌘V)", isOn: $settings.autoPaste)
                Text("Requires Accessibility permission. Pastes directly into the active app.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("Append mode", isOn: $settings.appendMode)
                Text("Appends new captures to existing clipboard text instead of replacing it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Feedback & Shortcuts") {
                Toggle("Show floating HUD confirmation", isOn: $settings.showHUD)

                LabeledContent("Capture Screen Text") {
                    Text("⌘⇧2")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Capture Clipboard Image") {
                    Text("⌘⇧O")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Dictate / Transcribe Speech") {
                    Text("⌘⇧D")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding(.vertical, 4)
    }
}

private struct CaptureTextSettingsTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section("Screen OCR Formatting") {
                Toggle("Preserve line breaks", isOn: $settings.preserveLineBreaks)
                Text("Turn off to unwrap lines into clean paragraphs.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("Flag low-confidence lines with [?]", isOn: $settings.flagLowConfidence)
                if settings.flagLowConfidence {
                    HStack {
                        Text("Confidence threshold")
                        Slider(value: $settings.lowConfidenceThreshold, in: 0.3...0.9, step: 0.05)
                        Text("\(Int(settings.lowConfidenceThreshold * 100))%")
                            .monospacedDigit()
                            .frame(width: 40, alignment: .trailing)
                    }
                }
            }

            Section("Speech Transcription") {
                Toggle("On-device recognition only", isOn: $settings.onDeviceSpeechOnly)
                Text("Keeps all audio transcription 100% local on your Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding(.vertical, 4)
    }
}

private struct PermissionsSettingsTab: View {
    @ObservedObject var permissions: PermissionsManager

    var body: some View {
        Form {
            Section("Required for Screen Capture") {
                PermissionRow(
                    title: "Screen Recording",
                    detail: "Needed to capture text from any window or region.",
                    granted: permissions.screenRecordingGranted,
                    actionTitle: "Allow",
                    onAction: {
                        permissions.requestScreenRecording()
                        permissions.openSystemSettings(pane: .screenRecording)
                    }
                )
            }

            Section("Optional Features") {
                PermissionRow(
                    title: "Accessibility",
                    detail: "Only needed if you enable Auto-paste (⌘V).",
                    granted: permissions.accessibilityGranted,
                    actionTitle: "Allow",
                    onAction: {
                        permissions.requestAccessibility()
                    }
                )

                PermissionRow(
                    title: "Microphone & Speech",
                    detail: "Needed for local speech-to-text transcription.",
                    granted: permissions.microphoneStatus == .authorized && permissions.speechStatus == .authorized,
                    actionTitle: "Allow",
                    onAction: {
                        permissions.requestMicrophoneAndSpeech { _ in }
                    }
                )
            }
        }
        .formStyle(.grouped)
        .padding(.vertical, 4)
    }
}

private struct PermissionRow: View {
    let title: String
    let detail: String
    let granted: Bool
    let actionTitle: String
    let onAction: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.circle")
                .foregroundStyle(granted ? .green : .orange)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if granted {
                Text("Granted")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Button(actionTitle, action: onAction)
                    .buttonStyle(.bordered)
            }
        }
        .padding(.vertical, 2)
    }
}
