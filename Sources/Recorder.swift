import Foundation
import AVFoundation

// Запись с микрофона. Работает в фоне и при заблокированном экране
// (UIBackgroundModes=audio + активная AVAudioSession категории playAndRecord).
final class Recorder: ObservableObject {
    static let shared = Recorder()

    @Published var recording = false
    @Published var elapsed = 0        // секунд с начала записи
    @Published var queued = 0         // сколько записей ждёт отправки
    @Published var lastMsg = ""

    private var rec: AVAudioRecorder?
    private var timer: Timer?
    private var startedAt: Date?

    private func randomHex(_ n: Int) -> String {
        let chars = Array("0123456789abcdef")
        return String((0..<n).map { _ in chars.randomElement()! })
    }

    func start() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default,
                                    options: [.mixWithOthers, .allowBluetooth, .defaultToSpeaker])
            try session.setActive(true)
        } catch {
            lastMsg = "Нет доступа к аудио"
            return
        }

        let name = "\(Store.uid)_\(randomHex(32)).m4a"
        let url = Store.audioDir.appendingPathComponent(name)
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            AVEncoderBitRateKey: 64000
        ]
        do {
            let r = try AVAudioRecorder(url: url, settings: settings)
            guard r.record() else { lastMsg = "Не удалось начать запись"; return }
            rec = r
            startedAt = Date()
            recording = true
            elapsed = 0
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                guard let self = self, let s = self.startedAt else { return }
                self.elapsed = Int(Date().timeIntervalSince(s))
            }
        } catch {
            lastMsg = "Не удалось начать запись"
        }
    }

    func stop() {
        rec?.stop()
        rec = nil
        timer?.invalidate(); timer = nil
        startedAt = nil
        recording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        flush()
    }

    // Отправить все записи из очереди по одной. Что не ушло — останется до следующего раза.
    func flush() {
        let pin = Store.pin
        guard !pin.isEmpty else { return }
        let files = (try? FileManager.default.contentsOfDirectory(at: Store.audioDir, includingPropertiesForKeys: nil))?
            .filter { $0.pathExtension == "m4a" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent } ?? []
        DispatchQueue.main.async { self.queued = files.count }
        func next(_ i: Int) {
            if i >= files.count { DispatchQueue.main.async { self.queued = 0 }; return }
            Api.uploadAudio(pin: pin, file: files[i]) { ok in
                if ok {
                    try? FileManager.default.removeItem(at: files[i])
                    next(i + 1)
                } else {
                    DispatchQueue.main.async { self.queued = files.count - i }
                }
            }
        }
        next(0)
    }

    func refreshQueue() {
        let n = (try? FileManager.default.contentsOfDirectory(at: Store.audioDir, includingPropertiesForKeys: nil))?
            .filter { $0.pathExtension == "m4a" }.count ?? 0
        DispatchQueue.main.async { self.queued = n }
    }
}
