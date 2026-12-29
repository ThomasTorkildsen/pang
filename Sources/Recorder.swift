import AppKit
import AVFoundation
import ScreenCaptureKit
import Combine

@MainActor
final class Recorder: NSObject, ObservableObject {
    enum Phase: Equatable { case idle, preparing, choosing, recording(Date), finishing }
    @Published private(set) var phase: Phase = .idle {
        didSet { phaseChanged() }
    }
    @Published var windowOnly = UserDefaults.standard.bool(forKey: "windowOnly") {
        didSet { UserDefaults.standard.set(windowOnly, forKey: "windowOnly") }
    }
    @Published var mic = !UserDefaults.standard.bool(forKey: "mute") {
        didSet { UserDefaults.standard.set(!mic, forKey: "mute") }
    }
    @Published var last = Clips.latest()
    var phaseChanged: () -> Void = {}
    var notify: (String) -> Void = { _ in }
    var problem: (String, String?) -> Void = { _, _ in }
    private var stream: SCStream?
    private var output: SCRecordingOutput?
    private var destination: URL?
    private let picker = SCContentSharingPicker.shared
    private var timeout: Task<Void, Never>?

    override init() {
        super.init()
        var options = SCContentSharingPickerConfiguration()
        options.allowedPickerModes = [.singleWindow]
        options.excludedBundleIDs = [Bundle.main.bundleIdentifier!]
        options.allowsChangingSelectedContent = false
        picker.defaultConfiguration = options
        picker.add(self)
    }

    func toggle() {
        switch phase {
        case .idle:
            let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
            let id = screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            phase = .preparing
            Task { await prepare(id) }
        case .choosing:
            reset()
        case .recording:
            guard let stream else { return }
            finishing()
            Task {
                do { try await stream.stopCapture() }
                catch {
                    if self.stream === stream && (error as NSError).code != -3817 { fail(error.localizedDescription) }
                }
            }
        default: break
        }
    }

    private func prepare(_ displayID: CGDirectDisplayID?) async {
        if mic {
            guard await AVCaptureDevice.requestAccess(for: .audio) else {
                fail("Gi Pang tilgang til mikrofonen, eller slå av mikrofonen i Pang.", privacy: "Microphone")
                return
            }
            guard AVCaptureDevice.default(for: .audio) != nil else {
                fail("Fant ingen mikrofon. Koble til en mikrofon eller slå den av i Pang.")
                return
            }
        }
        if windowOnly {
            phase = .choosing
            picker.isActive = true
            picker.present(using: .window)
            return
        }
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
                fail("Fant ikke skjermen med pekeren. Prøv igjen.")
                return
            }
            let ownApps = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
            await start(SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: []))
        } catch {
            if (error as NSError).code == -3801 || !CGPreflightScreenCaptureAccess() {
                fail("Gi Pang tilgang til skjermopptak i Systeminnstillinger. Start Pang på nytt hvis Macen ber om det.",
                     privacy: "ScreenCapture")
            } else { fail(error.localizedDescription) }
        }
    }

    private func start(_ filter: SCContentFilter) async {
        phase = .preparing
        let config = SCStreamConfiguration()
        let size = filter.contentRect.size
        guard size.width > 0, size.height > 0 else {
            fail("Fant ikke området som skal tas opp.")
            return
        }
        let scale = min(CGFloat(filter.pointPixelScale), 1920 / max(size.width, size.height))
        config.width = max(2, Int(size.width * scale) / 2 * 2)
        config.height = max(2, Int(size.height * scale) / 2 * 2)
        config.minimumFrameInterval = CMTime(value: 1, timescale: 24)
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.showsCursor = true
        config.showMouseClicks = true
        config.captureMicrophone = mic
        config.capturesAudio = false
        config.ignoreShadowsSingleWindow = true
        do {
            let url = try Clips.newURL()
            destination = url
            let file = SCRecordingOutputConfiguration()
            file.outputURL = Clips.pending(url)
            file.videoCodecType = .h264
            file.outputFileType = .mp4
            let writer = SCRecordingOutput(configuration: file, delegate: self)
            let capture = SCStream(filter: filter, configuration: config, delegate: self)
            try capture.addRecordingOutput(writer)
            output = writer
            stream = capture
            setTimeout("Opptaket kom ikke i gang. Prøv igjen.")
            try await capture.startCapture()
        } catch {
            if phase == .preparing { fail(error.localizedDescription) }
        }
    }

    private func finishing() {
        phase = .finishing
        setTimeout("Pang fikk ikke bekreftet at videoen ble lagret. Sjekk mappen Filmer/Pang.")
    }

    private func setTimeout(_ message: String) {
        timeout?.cancel()
        timeout = Task {
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            fail(message)
        }
    }

    private func reset() {
        timeout?.cancel()
        timeout = nil
        stream = nil
        output = nil
        destination = nil
        picker.isActive = false
        phase = .idle
    }

    private func fail(_ text: String, privacy: String? = nil) {
        let active = stream
        reset()
        if let active { Task { try? await active.stopCapture() } }
        problem(text, privacy)
    }

    private func complete() async {
        guard let destination else { return }
        let temp = Clips.pending(destination)
        finishing()
        do {
            let asset = AVURLAsset(url: temp)
            let video = try await asset.loadTracks(withMediaType: .video)
            let hasAudio = try await !asset.loadTracks(withMediaType: .audio).isEmpty
            guard destination == self.destination else { return }
            guard !video.isEmpty else {
                fail("Fikk ingen bilder. Prøv et litt lengre opptak.")
                return
            }
            try FileManager.default.moveItem(at: temp, to: destination)
            last = destination
            reset()
            copyLast()
            if mic && !hasAudio {
                problem("Videoen ble lagret uten lyd. Sjekk mikrofonen før neste opptak.", "Microphone")
            }
        } catch {
            if destination == self.destination { fail(error.localizedDescription) }
        }
    }

    func copyLast(pathOnly: Bool = false) {
        guard let last, Clips.copy(last, pathOnly: pathOnly) else {
            self.last = Clips.latest()
            problem("Kunne ikke kopiere videoen. Sjekk mappen Filmer/Pang.", nil)
            return
        }
        notify(pathOnly ? "Filsti kopiert" : "Video kopiert")
    }
}

extension Recorder: SCContentSharingPickerObserver {
    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor in if phase == .choosing { reset() } }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter,
                                          for stream: SCStream?) {
        Task { @MainActor in if phase == .choosing { await start(filter) } }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: Error) {
        Task { @MainActor in if phase == .choosing { fail(error.localizedDescription) } }
    }
}

extension Recorder: SCRecordingOutputDelegate, SCStreamDelegate {
    nonisolated func recordingOutputDidStartRecording(_ recordingOutput: SCRecordingOutput) {
        Task { @MainActor in
            guard recordingOutput === output, phase == .preparing else { return }
            timeout?.cancel()
            phase = .recording(Date())
        }
    }

    nonisolated func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        Task { @MainActor in if recordingOutput === output { await complete() } }
    }

    nonisolated func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        Task { @MainActor in if recordingOutput === output { fail(error.localizedDescription) } }
    }

    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            guard stream === self.stream, phase != .finishing else { return }
            if [-3817, -3821].contains((error as NSError).code) { finishing() }
            else { fail(error.localizedDescription) }
        }
    }
}
