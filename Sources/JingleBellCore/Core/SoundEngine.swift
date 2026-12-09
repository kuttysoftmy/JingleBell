import AVFoundation
import Foundation

@MainActor
public protocol ChristmasSoundPlaying: AnyObject {
    var isAmbientWindPlaying: Bool { get }
    var isPreviewPlaying: Bool { get }
    func soundURL(for kind: ChristmasSoundKind) -> URL?
    func sync(with settings: SoundSettings)
    func playEffect(_ kind: ChristmasSoundKind, settings: SoundSettings)
    func preview(_ kind: ChristmasSoundKind, volume: Double)
    func stopAll()
}

@MainActor
public final class SoundEngine: NSObject, ChristmasSoundPlaying, AVAudioPlayerDelegate {
    public private(set) var isAmbientWindPlaying: Bool = false
    public private(set) var isPreviewPlaying: Bool = false

    private var windPlayer: AVAudioPlayer?
    private var effectPlayer: AVAudioPlayer?
    private var lastPlayTimestamps: [ChristmasSoundKind: Date] = [:]

    public override init() {
        super.init()
    }

    public func soundURL(for kind: ChristmasSoundKind) -> URL? {
        if let url = Bundle.module.url(forResource: kind.rawValue, withExtension: "wav", subdirectory: "Sounds") {
            return url
        }
        if let flat = Bundle.module.url(forResource: kind.rawValue, withExtension: "wav") {
            return flat
        }
        if let mainSub = Bundle.main.url(forResource: kind.rawValue, withExtension: "wav", subdirectory: "Sounds") {
            return mainSub
        }
        return Bundle.main.url(forResource: kind.rawValue, withExtension: "wav")
    }

    public func sync(with settings: SoundSettings) {
        if settings.mutedAll || !settings.windEnabled || settings.masterVolume <= 0.001 {
            stopWind()
        } else {
            startOrUpdateWind(volume: settings.masterVolume * 0.65)
        }

        if settings.mutedAll {
            effectPlayer?.stop()
            effectPlayer = nil
            isPreviewPlaying = false
        } else {
            effectPlayer?.volume = Float(settings.masterVolume)
        }
    }

    public func playEffect(_ kind: ChristmasSoundKind, settings: SoundSettings) {
        guard !settings.mutedAll, settings.masterVolume > 0.001 else { return }
        switch kind {
        case .christmasBells:
            guard settings.bellsEnabled else { return }
        case .winterWind:
            guard settings.windEnabled else { return }
            startOrUpdateWind(volume: settings.masterVolume * 0.65)
            return
        case .snowFootsteps:
            guard settings.footstepsEnabled else { return }
        case .festiveChime:
            guard settings.notificationChimeEnabled else { return }
        }

        // Throttle footsteps / repeated effects so audio never spams
        let now = Date()
        if let last = lastPlayTimestamps[kind], now.timeIntervalSince(last) < 3.5 {
            return
        }
        lastPlayTimestamps[kind] = now
        playOneShot(kind, volume: settings.masterVolume)
    }

    public func preview(_ kind: ChristmasSoundKind, volume: Double) {
        playOneShot(kind, volume: max(0.05, min(1.0, volume)))
    }

    public func stopAll() {
        stopWind()
        effectPlayer?.stop()
        effectPlayer = nil
        isPreviewPlaying = false
    }

    private func startOrUpdateWind(volume: Double) {
        if let windPlayer {
            windPlayer.volume = Float(max(0.0, min(1.0, volume)))
            if !windPlayer.isPlaying {
                windPlayer.play()
            }
            isAmbientWindPlaying = windPlayer.isPlaying
            return
        }
        guard let url = soundURL(for: .winterWind) else { return }
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.numberOfLoops = -1
            p.volume = Float(max(0.0, min(1.0, volume)))
            if p.prepareToPlay() && p.play() {
                windPlayer = p
                isAmbientWindPlaying = true
            }
        } catch {
            isAmbientWindPlaying = false
        }
    }

    private func stopWind() {
        windPlayer?.stop()
        windPlayer = nil
        isAmbientWindPlaying = false
    }

    private func playOneShot(_ kind: ChristmasSoundKind, volume: Double) {
        effectPlayer?.stop()
        effectPlayer = nil
        isPreviewPlaying = false
        guard let url = soundURL(for: kind) else { return }
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.volume = Float(max(0.0, min(1.0, volume)))
            p.numberOfLoops = 0
            p.delegate = self
            if p.prepareToPlay() && p.play() {
                effectPlayer = p
                isPreviewPlaying = true
            }
        } catch {
            isPreviewPlaying = false
        }
    }

    public nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedID = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let cur = self.effectPlayer, ObjectIdentifier(cur) == finishedID {
                self.effectPlayer = nil
                self.isPreviewPlaying = false
            }
        }
    }
}
