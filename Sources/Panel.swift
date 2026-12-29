import SwiftUI
import ServiceManagement

private let lime = Color(red: 0.78, green: 0.97, blue: 0.33)
private let ink = Color(red: 0.095, green: 0.10, blue: 0.11)

struct Panel: View {
    @ObservedObject var recorder: Recorder
    let keys: [String]
    let hide: () -> Void
    @State private var login = SMAppService.mainApp.status == .enabled

    private var idle: Bool { recorder.phase == .idle }
    private var running: Bool {
        if case .recording = recorder.phase { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 36, height: 36)
                Text("Pang").font(.system(size: 23, weight: .bold, design: .rounded))
                Spacer()
                icon("folder", "Åpne opptak") {
                    do {
                        try Clips.ensureDirectory()
                        NSWorkspace.shared.open(Clips.directory)
                    } catch { recorder.problem(error.localizedDescription, nil) }
                }
                Menu {
                    Toggle("Start ved innlogging", isOn: Binding(get: { login }, set: changeLogin))
                    Divider()
                    Button("Avslutt Pang") { NSApp.terminate(nil) }.disabled(!idle)
                } label: {
                    Image(systemName: "ellipsis").frame(width: 24, height: 24)
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .help("Innstillinger")
                icon("xmark", "Skjul Pang", hide)
            }
            HStack(spacing: 5) {
                source("display", "Hele skjermen", window: false)
                source("macwindow", "Velg vindu", window: true)
            }
            .padding(4).background(.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 13))
            .disabled(!idle)

            HStack(spacing: 11) {
                Image(systemName: recorder.mic ? "mic.fill" : "mic.slash.fill")
                    .font(.system(size: 15)).frame(width: 19)
                Text("Mikrofon").font(.system(size: 14, weight: .medium))
                Spacer()
                Toggle("Mikrofon", isOn: $recorder.mic).labelsHidden()
                    .toggleStyle(.switch).tint(lime).disabled(!idle)
            }
            .padding(.horizontal, 5)
            Button { recorder.toggle() } label: {
                HStack(spacing: 8) {
                    Image(systemName: running ? "stop.fill" : "record.circle.fill")
                        .font(.system(size: 18))
                    switch recorder.phase {
                    case .idle: Text(recorder.windowOnly ? "Velg vindu og start" : "Start opptak")
                    case .preparing: Text("Gjør klar …")
                    case .choosing: Text("Avbryt vindusvalg")
                    case .recording(let start):
                        Text("Stopp opptak")
                        Text(start, style: .timer).monospacedDigit().fixedSize()
                    case .finishing: Text("Lagrer video …")
                    }
                    Spacer()
                    ForEach(keys, id: \.self) { key in
                        Text(key).font(.system(size: 13, weight: .semibold))
                            .frame(width: 23, height: 24)
                            .background(ink.opacity(0.10), in: RoundedRectangle(cornerRadius: 5))
                    }
                }
                .padding(.horizontal, 16).frame(height: 50)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(ink)
                .background(running ? Color(red: 1, green: 0.44, blue: 0.38) : lime,
                            in: RoundedRectangle(cornerRadius: 13))
                .contentShape(Rectangle())
            }
            .disabled(!idle && !running && recorder.phase != .choosing)
            if let url = recorder.last, idle {
                HStack(spacing: 12) {
                    Button { NSWorkspace.shared.open(url) } label: {
                        Label("Siste opptak", systemImage: "play.circle")
                    }.help("Spill av \(url.lastPathComponent)")
                    Spacer()
                    Button("Kopier video") { recorder.copyLast() }.foregroundStyle(lime)
                    Button("Kopier filsti") { recorder.copyLast(pathOnly: true) }
                }
                .font(.system(size: 13, weight: .medium)).padding(.horizontal, 3)
            } else {
                Text(keys.isEmpty ? "Snarveien er opptatt. Bruk knappen over." :
                        "Stopp med samme snarvei. Lim inn med ⌘V.")
                    .font(.system(size: 13)).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .padding(20).frame(width: 360)
        .background(ink, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.15)))
        .environment(\.colorScheme, .dark)
        .environment(\.locale, Locale(identifier: "nb_NO"))
        .onExitCommand(perform: hide)
    }

    private func source(_ symbol: String, _ title: String, window: Bool) -> some View {
        let selected = recorder.windowOnly == window
        return Button { recorder.windowOnly = window } label: {
            Label(title, systemImage: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(selected ? Color.white : .white.opacity(0.65))
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(.white.opacity(selected ? 0.13 : 0), in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func icon(_ symbol: String, _ help: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 24, height: 24).contentShape(Rectangle())
        }.foregroundStyle(.white.opacity(0.77)).accessibilityLabel(help).help(help)
    }

    private func changeLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        do {
            if enabled { try service.register() } else { try service.unregister() }
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch { recorder.problem(error.localizedDescription, nil) }
        login = service.status == .enabled
    }
}

struct Toast: View {
    let message: String
    let recording: Bool
    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: recording ? "record.circle" : "checkmark.circle.fill").foregroundStyle(recording ? .red : lime)
            Text(message).fontWeight(.semibold)
            if !recording { Text("⌘V").foregroundStyle(.white.opacity(0.7)) }
        }
        .font(.system(size: 15)).foregroundStyle(.white)
        .padding(.horizontal, 18).frame(height: 44)
        .background(ink, in: Capsule()).overlay(Capsule().strokeBorder(.white.opacity(0.16)))
    }
}
