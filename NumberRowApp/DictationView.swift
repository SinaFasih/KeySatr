import AVFoundation
import SwiftUI
import UIKit
import WebKit

struct DictationView: View {
    let request: UUID
    @StateObject private var session = DictationSession()
    @State private var language = "fa"

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("KeySatr Dictation").font(.title.bold())
            Picker("Language", selection: $language) {
                Text("فارسی").tag("fa")
                Text("English").tag("en")
            }
            .pickerStyle(.segmented)
            .disabled(session.busy || session.recording)
            if session.recording {
                Button("Stop and transcribe", systemImage: "stop.circle") {
                    Task { await session.finish(language: language, request: request) }
                }
            } else if session.busy {
                ProgressView("Transcribing on this iPhone…")
            } else {
                Button("Start recording", systemImage: "mic") {
                    Task { await session.start() }
                }
            }
            if !session.status.isEmpty { Text(session.status) }
            if !session.transcript.isEmpty {
                ScrollView { Text(session.transcript).textSelection(.enabled) }
            }
            Spacer()
            Link("TinyASR source and license", destination: URL(string: "https://github.com/dkaraush/tinyasr/tree/8bdecc4d2bdd3eb53f3c7961372f8b102ea86dd0")!)
                .font(.footnote)
        }
        .padding(24)
        .interactiveDismissDisabled(session.busy || session.recording)
        .onDisappear { session.cancelRecording() }
    }
}

@MainActor
private final class DictationSession: ObservableObject {
    @Published private(set) var recording = false
    @Published private(set) var busy = false
    @Published private(set) var status = ""
    @Published private(set) var transcript = ""
    private var recorder: AVAudioRecorder?
    private let engine = TinyASREngine()

    func start() async {
        guard !busy, !recording else { return }
        busy = true
        defer { busy = false }
        status = ""
        transcript = ""
        let allowed = await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission {
                continuation.resume(returning: $0)
            }
        }
        guard allowed else {
            status = "Allow microphone access for KeySatr in Settings."
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record, mode: .measurement)
            try audio.setActive(true)
            let recorder = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 16_000,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16
            ])
            guard recorder.record() else { throw DictationError("Recording could not start.") }
            self.recorder = recorder
            recording = true
            status = "Recording…"
        } catch {
            try? FileManager.default.removeItem(at: url)
            try? AVAudioSession.sharedInstance().setActive(false)
            status = error.localizedDescription
        }
    }

    func finish(language: String, request: UUID) async {
        guard let recorder else { return }
        let url = recorder.url
        recorder.stop()
        self.recorder = nil
        recording = false
        busy = true
        status = ""
        try? AVAudioSession.sharedInstance().setActive(false)
        defer {
            busy = false
            try? FileManager.default.removeItem(at: url)
        }
        do {
            transcript = try await engine.transcribe(url, language: language)
            guard !transcript.isEmpty else { throw DictationError("No speech detected. Try again.") }
            try DictationHandoff.write(transcript, request: request)
            status = "Text ready. Return to the app where you were typing."
        } catch {
            status = error.localizedDescription
        }
    }

    func cancelRecording() {
        guard let recorder else { return }
        recorder.stop()
        try? FileManager.default.removeItem(at: recorder.url)
        self.recorder = nil
        recording = false
        try? AVAudioSession.sharedInstance().setActive(false)
    }
}

private struct DictationError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

@MainActor
private final class TinyASREngine: NSObject, WKNavigationDelegate {
    private let webView = WKWebView()
    private var pendingLoad: CheckedContinuation<Void, Error>?
    private var ready = false

    func transcribe(_ url: URL, language: String) async throws -> String {
        let file = try AVAudioFile(forReading: url)
        guard file.length > 0, file.processingFormat.sampleRate == 16_000,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 80_000),
              let channel = buffer.floatChannelData?.pointee else {
            throw DictationError("No usable audio was recorded.")
        }
        if !ready { try await prepare() }
        _ = try await run("return beginTranscription(language)", ["language": language])
        var text = ""
        func append(_ result: Any?) throws {
            guard let words = result as? [[String: Any]] else {
                throw DictationError("TinyASR returned invalid text.")
            }
            for word in words {
                guard let fragment = word["text"] as? String else { continue }
                if !text.isEmpty, word["join"] as? Bool != true { text.append(" ") }
                text.append(fragment)
            }
        }
        do {
            while file.framePosition < file.length {
                try file.read(into: buffer)
                guard buffer.frameLength > 0 else { break }
                let pcm = Data(bytes: channel, count: Int(buffer.frameLength) * MemoryLayout<Float>.size)
                try append(try await run("return pushAudio(audio)", ["audio": pcm.base64EncodedString()]))
            }
            try append(try await run("return finishTranscription()", [:]))
        } catch {
            _ = try? await run("endTranscription()", [:])
            throw error
        }
        _ = try await run("endTranscription()", [:])
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func prepare() async throws {
        guard let directory = Bundle.main.resourceURL?.appendingPathComponent("TinyASR") else {
            throw DictationError("TinyASR resources are missing.")
        }
        webView.navigationDelegate = self
        try await withCheckedThrowingContinuation { continuation in
            pendingLoad = continuation
            webView.loadFileURL(directory.appendingPathComponent("engine.html"), allowingReadAccessTo: directory)
        }
        let wasm = try Data(contentsOf: directory.appendingPathComponent("tinyasr.wasm"))
        _ = try await run("return await initialize(wasm)", ["wasm": wasm.base64EncodedString()])
        let (model, modelSize) = try await transfer(directory.appendingPathComponent("en-fa.tzf"))
        let (vad, vadSize) = try await transfer(directory.appendingPathComponent("silero_vad.onnx"))
        _ = try await run("return loadModel(model, modelSize, vad, vadSize)", [
            "model": model, "modelSize": modelSize, "vad": vad, "vadSize": vadSize
        ])
        ready = true
    }

    private func transfer(_ url: URL) async throws -> (Int, Int) {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard let pointer = try await run("return allocate(size)", ["size": data.count]) as? Int else {
            throw DictationError("TinyASR memory could not be allocated.")
        }
        for start in stride(from: 0, to: data.count, by: 512 * 1024) {
            let end = min(start + 512 * 1024, data.count)
            _ = try await run("return write(pointer, chunk)", [
                "pointer": pointer + start, "chunk": data[start..<end].base64EncodedString()
            ])
        }
        return (pointer, data.count)
    }

    private func run(_ script: String, _ arguments: [String: Any]) async throws -> Any? {
        try await webView.callAsyncJavaScript(script, arguments: arguments, in: nil, contentWorld: .page)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        pendingLoad?.resume()
        pendingLoad = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        pendingLoad?.resume(throwing: error)
        pendingLoad = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        pendingLoad?.resume(throwing: error)
        pendingLoad = nil
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        ready = false
        pendingLoad?.resume(throwing: DictationError("The TinyASR process stopped. Try again."))
        pendingLoad = nil
    }
}
