//
//  EmergencySignals.swift
//  life-triangle
//
//  Ways to be found after an earthquake without shouting: a loud,
//  whistle-like tone and the flashlight — steady, or flashing SOS in Morse
//  code. Official guidance (AFAD, Ready.gov, ECA) says to signal by tapping
//  or with a whistle and to shout only as a last resort, because shouting
//  makes you breathe in dust.
//

import AVFoundation
import Observation
import OSLog

@MainActor
@Observable
final class EmergencySignals {
    enum Light: Equatable {
        case off, steady, sos
    }

    private(set) var light: Light = .off
    private(set) var isSoundOn = false

    private var sosTask: Task<Void, Never>?
    private var engine: AVAudioEngine?

    var isTorchAvailable: Bool { TorchService.isAvailable }

    // MARK: Light

    func setLight(_ mode: Light) {
        sosTask?.cancel()
        sosTask = nil
        light = mode
        switch mode {
        case .off:
            TorchService.setOn(false)
        case .steady:
            TorchService.setOn(true)
        case .sos:
            sosTask = Task { [weak self] in
                await self?.flashSOS()
            }
        }
    }

    func toggleLight(_ mode: Light) {
        setLight(light == mode ? .off : mode)
    }

    private func flashSOS() async {
        while !Task.isCancelled {
            for (isOn, units) in MorseSOS.pattern {
                guard !Task.isCancelled else { break }
                TorchService.setOn(isOn)
                try? await Task.sleep(for: MorseSOS.unit * units)
            }
        }
        TorchService.setOn(false)
    }

    // MARK: Sound

    func toggleSound() {
        isSoundOn ? stopSound() : startSound()
    }

    private func startSound() {
        do {
            // `.playback` sounds even with the Ring/Silent switch set to silent.
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            let buffer = SignalTone.makeBuffer()
            let engine = AVAudioEngine()
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
            engine.mainMixerNode.outputVolume = 1
            try engine.start()
            player.scheduleBuffer(buffer, at: nil, options: .loops)
            player.play()
            self.engine = engine
            isSoundOn = true
        } catch {
            AppLog.emergency.error("Could not start the signal sound: \(error.localizedDescription, privacy: .public)")
            stopSound()
        }
    }

    private func stopSound() {
        engine?.stop()
        engine = nil
        isSoundOn = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Everything off — when Earthquake Mode closes.
    func stopAll() {
        setLight(.off)
        if isSoundOn { stopSound() }
    }
}

// MARK: - Morse SOS

/// SOS (· · · — — — · · ·) with standard Morse timing: a dot is one unit, a dash three, one unit
/// between the parts of a letter, three between letters, and seven before it repeats.
nonisolated enum MorseSOS {
    static let unit = Duration.milliseconds(250)

    /// (light on, length in units), in order.
    static let pattern: [(Bool, Int)] = {
        let dot = 1, dash = 3
        func letter(_ marks: [Int], gapAfter: Int) -> [(Bool, Int)] {
            marks.enumerated().flatMap { index, mark in
                [(true, mark), (false, index == marks.count - 1 ? gapAfter : 1)]
            }
        }
        return letter([dot, dot, dot], gapAfter: 3)
            + letter([dash, dash, dash], gapAfter: 3)
            + letter([dot, dot, dot], gapAfter: 7)
    }()
}

// MARK: - Tone

/// Three short, piercing blasts and a pause, looped. The pitch warbles around 3 kHz — where phone
/// speakers are loud and hearing is most sensitive — like a pea whistle.
nonisolated enum SignalTone {
    static let sampleRate = 44_100.0

    /// Seconds of sound and silence in one loop.
    static let blast = 0.5, gap = 0.25, pause = 1.5

    static func makeBuffer() -> AVAudioPCMBuffer {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let loopLength = 3 * blast + 2 * gap + pause
        let frameCount = AVAudioFrameCount(loopLength * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let samples = buffer.floatChannelData![0]

        let fade = 0.01
        var phase = 0.0
        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            let blastIndex = Int(t / (blast + gap))
            let timeInBlast = t - Double(blastIndex) * (blast + gap)
            guard blastIndex < 3, timeInBlast < blast else {
                samples[frame] = 0
                continue
            }
            let frequency = 3_000 + 250 * sin(2 * .pi * 9 * t)
            phase += 2 * .pi * frequency / sampleRate
            // Short ramps at each edge, so blasts start and stop without clicks.
            let envelope = min(1, timeInBlast / fade, (blast - timeInBlast) / fade)
            samples[frame] = Float(0.95 * envelope * sin(phase))
        }
        return buffer
    }
}
