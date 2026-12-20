import AVFoundation
import Synchronization

/// Graph setup and teardown run on the main thread. Only the source node's
/// render callback touches the state of a running ReedSynth.
final class ReedEngine {
    private let engine = AVAudioEngine()
    private let controls = ReedControls()
    private var source: AVAudioSourceNode?
    private var observer: NSObjectProtocol?
    var onRestart: ((Error?) -> Void)?

    func start() throws {
        guard !engine.isRunning else { return }
        // If Audio Units are inaccessible, even accessing outputNode can
        // raise an Objective-C exception before engine.start() can throw.
        var outputUnit = AudioComponentDescription(
            componentType: kAudioUnitType_Output, componentSubType: kAudioUnitSubType_HALOutput,
            componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0
        )
        guard AudioComponentFindNext(nil, &outputUnit) != nil else {
            throw NSError(domain: "Harmonium.Audio", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Harmonium can’t access the macOS audio output."
            ])
        }
        let output = engine.outputNode.outputFormat(forBus: 0)
        guard output.channelCount > 0, output.sampleRate > 0 else {
            throw NSError(domain: "Harmonium.Audio", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Choose an audio output in System Settings, then try again."
            ])
        }
        if source == nil {
            // Supply non-interleaved stereo even on a mono output. The main
            // mixer converts to the device format and tracks output changes.
            let rate = min(output.sampleRate, 96_000)
            let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
            let synth = ReedSynth(sampleRate: rate, controls: controls)
            let node = AVAudioSourceNode(format: format) { silent, _, count, list in
                let buffers = UnsafeMutableAudioBufferListPointer(list)
                guard buffers.count == 2, let left = buffers[0].mData, let right = buffers[1].mData else {
                    return kAudio_ParamError
                }
                let sounding = synth.render(
                    left: left.assumingMemoryBound(to: Float.self),
                    right: right.assumingMemoryBound(to: Float.self),
                    frames: Int(count)
                )
                silent.pointee = ObjCBool(!sounding)
                return noErr
            }
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            source = node
            observer = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
            ) { [weak self] _ in
                // Restart off the audio system's notification queue.
                DispatchQueue.main.async {
                    guard let self, self.source != nil else { return }
                    do {
                        try self.start()
                        self.onRestart?(nil)
                    } catch {
                        self.onRestart?(error)
                    }
                }
            }
        }
        try engine.start()
    }

    func update(notes: Set<Int>, pressure: Double, volume: Double, doubleReed: Bool) {
        controls.update(notes: notes, pressure: pressure, volume: volume, doubleReed: doubleReed)
    }

    func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        engine.stop()
        if let source { engine.detach(source) }
        source = nil
        controls.update(notes: [], pressure: 0, volume: 0, doubleReed: false)
    }

    deinit { stop() }
}

/// Pass an entire chord in one atomic store. The audio thread never touches
/// the UI's Set or waits for a main-thread lock.
final class ReedControls {
    let notes = Atomic<UInt128>(0)
    let pressure = Atomic<Float>(0)
    let volume = Atomic<Float>(0)
    let doubleReed = Atomic<Bool>(false)

    func update(notes: Set<Int>, pressure: Double, volume: Double, doubleReed: Bool) {
        var mask: UInt128 = 0
        for note in notes where (0...127).contains(note) {
            mask |= 1 << note
        }
        self.pressure.store(Float(max(0, min(pressure, 1))), ordering: .relaxed)
        self.volume.store(Float(max(0, min(volume, 1))), ordering: .relaxed)
        self.doubleReed.store(doubleReed, ordering: .relaxed)
        self.notes.store(mask, ordering: .releasing)
    }
}

private struct Reed {
    private static let period = 1024
    private static let partials: [Double] = [
        1, 0.55, 0.38, 0.21, 0.24, 0.16, 0.12, 0.08, 0.105, 0.075,
        0.055, 0.035, 0.045, 0.032, 0.025, 0.019, 0.015, 0.013, 0.01
    ]
    private let wave: [SIMD2<Float>]
    private let step, detune, attack, release, pan: Float
    private var phase: Float = 0
    private var secondPhase: Float = 0
    private var level: Float = 0
    private var bank: Float = 0

    init(note: Int, sampleRate: Double) {
        let frequency = 440 * exp2(Double(note - 69) / 12)
        step = frequency < sampleRate * 0.48 ? Float(frequency * Double(Self.period) / sampleRate) : 0
        // The two ranks of reeds beat slightly differently on each key.
        detune = Float(exp2((5.4 + 1.1 * sin(Double(note))) / 1200))
        pan = Float(max(-0.12, min(0.12, Double(note - 65) * 0.005)))
        let response = 0.006 + min(0.014, 1.5 / frequency)
        attack = Float(1 - exp(-1 / (response * sampleRate)))
        release = Float(1 - exp(-1 / (0.016 * sampleRate)))

        // Precompute quiet and full-pressure spectra, excluding harmonics
        // above Nyquist. Each entry stores (quiet, bright - quiet).
        var table = [SIMD2<Float>](repeating: .zero, count: Self.period + 1)
        for (index, strength) in Self.partials.enumerated() {
            let harmonic = Double(index + 1)
            let hz = harmonic * frequency
            guard hz < sampleRate * 0.48 else { break }
            let rolloff = 1 / (1 + pow(hz / 4_200, 4))
            let body = 1 + 0.27 * exp(-pow((hz - 1_150) / 480, 2))
            let bright = Float(strength * rolloff * body)
            let quiet = bright / sqrt(Float(harmonic))
            let weights = SIMD2(quiet, bright - quiet)
            for i in 0..<Self.period {
                let angle = 2 * Double.pi * harmonic * Double(i) / Double(Self.period)
                table[i] += weights * Float(sin(angle + 0.23 * sin(1.7 * harmonic)))
            }
        }
        table[Self.period] = table[0]
        wave = table
    }

    @inline(__always)
    private func sample(at phase: Float, brightness: Float) -> Float {
        let i = Int(phase)
        let value = wave[i] + (wave[i + 1] - wave[i]) * (phase - Float(i))
        return value.x + value.y * brightness
    }

    /// Mix one valve into the output. Keep its phase through releases so a
    /// quick re-strike can reuse vibration left over from the last note.
    mutating func mix(
        target: Float, second: Float, left: UnsafeMutablePointer<Float>,
        right: UnsafeMutablePointer<Float>, frames: Int
    ) -> Bool {
        if step == 0 || (target == 0 && level < 0.00001) {
            level = 0
            bank = second
            return false
        }
        let rate = target > level ? attack : release
        for i in 0..<frames {
            level += rate * (target - level)
            bank += release * (second - bank)
            let main = sample(at: phase, brightness: level) * (1 - 0.20 * bank)
            let companion = sample(at: secondPhase, brightness: level * 0.86) * (0.55 * bank)
            let center = (main + companion) * level
            let side = (main - companion) * level * pan
            left[i] += center - side
            right[i] += center + side

            // A small pitch rise as the reed comes up to pressure.
            let delta = step * (1 + 0.002 * (level - 0.75))
            phase += delta
            secondPhase += delta * detune
            if phase >= Float(Self.period) { phase -= Float(Self.period) }
            if secondPhase >= Float(Self.period) { secondPhase -= Float(Self.period) }
        }
        return true
    }
}

/// Standalone DSP so the same path can be exercised without audio hardware.
final class ReedSynth {
    private let controls: ReedControls
    private var reeds: [Reed]
    private let smoothing, highCut, lowCut: Float
    private var volume: Float = 0
    private var air: Float = 0
    private var high: Float = 0
    private var low: Float = 0
    private var random: UInt32 = 0x5eeda37

    init(sampleRate: Double, controls: ReedControls) {
        self.controls = controls
        reeds = (0...127).map { Reed(note: $0, sampleRate: sampleRate) }
        smoothing = Float(1 - exp(-1 / (0.012 * sampleRate)))
        highCut = Float(1 - exp(-2 * .pi * 4_600 / sampleRate))
        lowCut = Float(1 - exp(-2 * .pi * 850 / sampleRate))
    }

    @discardableResult
    func render(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) -> Bool {
        let keys = controls.notes.load(ordering: .acquiring)
        let pressure = controls.pressure.load(ordering: .relaxed)
        let loudness = controls.volume.load(ordering: .relaxed)
        let second: Float = controls.doubleReed.load(ordering: .relaxed) ? 1 : 0
        left.update(repeating: 0, count: frames)
        right.update(repeating: 0, count: frames)
        var sounding = false
        for note in reeds.indices {
            let target: Float = keys & (1 << note) == 0 ? 0 : pressure
            if reeds[note].mix(target: target, second: second, left: left, right: right, frames: frames) {
                sounding = true
            }
        }
        guard sounding else {
            air = 0
            volume = loudness
            return false
        }

        let airTarget: Float = keys == 0 ? 0 : pressure
        for i in 0..<frames {
            volume += smoothing * (loudness - volume)
            air += smoothing * (airTarget - air)
            // Band-limited wind is shared by all valves in the chest.
            random = random &* 1_664_525 &+ 1_013_904_223
            let noise = Float(Int32(bitPattern: random)) / 2_147_483_648
            high += highCut * (noise - high)
            low += lowCut * (noise - low)
            let wind = (high - low) * air * 0.018
            let signal = (SIMD2(left[i], right[i]) + wind) * (volume * 0.22)
            // Soft saturation leaves headroom when playing large chords.
            let output = signal / (1 + signal * signal).squareRoot()
            left[i] = output.x
            right[i] = output.y
        }
        return true
    }
}
