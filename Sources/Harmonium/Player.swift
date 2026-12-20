import AppKit
import Combine

/// All state changes except HID reads and audio rendering run on the main thread.
final class Player: ObservableObject {
    @Published private(set) var pressed = Set<Int>()
    @Published private(set) var space = false
    @Published private(set) var air = 0
    @Published private(set) var degrees: Int?
    @Published private(set) var fallback = false
    @Published private(set) var sensorStatus = "Checking hinge"
    @Published private(set) var audioError: String?
    @Published var showGuide = false
    @Published var western = false
    @Published var tuning = Tuning() { didSet { publishSound() } }
    @Published var doubleReed = true { didSet { publishSound() } }
    @Published var volume = 0.72 { didSet { publishSound() } }
    @Published var automatic = false { didSet { updateSensor() } }
    var autoAir: Bool { automatic || fallback }
    private var unmuted = 0.72
    private let sound = ReedEngine()
    private var keys = Keys()
    private var dragging = false
    private var bellows = Bellows()
    private var hinge = HingeState(now: 0)
    private var timer: Timer?
    private var lastTick: TimeInterval = 0
    private var polling: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "Harmonium.hinge", qos: .userInteractive)
    private var generation = 0
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    func activate() {
        guard timer == nil else { return }
        startAudio()
        lastTick = now
        let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        updateSensor()
    }

    func startAudio() {
        sound.onRestart = { [weak self] error in self?.audioError = error?.localizedDescription }
        do {
            try sound.start()
            audioError = nil
        } catch { audioError = error.localizedDescription }
    }

    func deactivate() {
        silence()
        timer?.invalidate()
        timer = nil
        updateSensor()
        sound.stop()
    }

    func silence() {
        bellows = Bellows()
        air = 0
        releaseKeys()
    }

    func releaseKeys() {
        keys = Keys()
        dragging = false
        keysChanged()
    }

    func toggleMute() {
        if volume > 0 {
            unmuted = volume
            volume = 0
        } else { volume = unmuted }
    }

    func shift(_ amount: Int) {
        tuning.octave = max(-2, min(2, tuning.octave + amount))
    }

    func pointer(_ index: Int?, continuing: Bool) {
        if continuing && !dragging { return }
        if !continuing { dragging = index != nil }
        guard keys.pointer != index else { return }
        keys.pointer = index
        keysChanged()
    }

    @discardableResult
    func key(_ code: UInt16, down: Bool, repeating: Bool = false) -> Bool {
        if code == 53 {
            if down {
                showGuide = false
                silence()
            }
            return true
        }
        if code == 123 || code == 124 {
            if down && !repeating { shift(code == 123 ? -1 : 1) }
            return true
        }
        guard code == 49 || KeyMap.index(code) != nil else { return false }
        if !repeating {
            keys.change(code, pressed: down)
            keysChanged()
        }
        return true
    }

    private func keysChanged() {
        pressed = keys.down
        space = keys.space
        publishSound()
    }

    private func publishSound() {
        sound.update(notes: Set(pressed.map(tuning.midi)), pressure: bellows.pressure,
                     volume: volume, doubleReed: doubleReed)
    }

    private func updateSensor() {
        generation += 1
        polling?.cancel()
        polling = nil
        hinge = HingeState(now: now)
        fallback = false
        degrees = nil
        sensorStatus = "Checking hinge"
        guard timer != nil, !automatic else { return }
        let token = generation
        let source = DispatchSource.makeTimerSource(queue: queue)
        let sensor = LidSensor()
        source.schedule(deadline: .now(), repeating: .milliseconds(33), leeway: .milliseconds(2))
        source.setEventHandler { [weak self] in
            let value = sensor.readDegrees()
            let status = sensor.diagnostic
            let stamp = ProcessInfo.processInfo.systemUptime
            DispatchQueue.main.async {
                guard let self, self.generation == token, self.now - stamp < 0.2 else { return }
                if status != self.sensorStatus { self.sensorStatus = status }
                if let value {
                    let travel = self.hinge.receive(value, now: stamp)
                    if travel > 0 { self.bellows.pump(travel: travel) }
                    if self.degrees != self.hinge.degrees { self.degrees = self.hinge.degrees }
                }
            }
        }
        polling = source
        source.resume()
    }

    private func tick() {
        let time = now
        if !automatic {
            hinge.checkTimeout(now: time)
            if hinge.unavailable != fallback {
                fallback = hinge.unavailable
                degrees = hinge.degrees
            }
        }
        let before = bellows.pressure
        bellows.advance(seconds: time - lastTick, voices: pressed.count, space: space, automatic: autoAir)
        lastTick = time
        if before != bellows.pressure {
            publishSound()
            let display = Int((100 * bellows.pressure).rounded())
            if air != display { air = display }
        }
    }
}
