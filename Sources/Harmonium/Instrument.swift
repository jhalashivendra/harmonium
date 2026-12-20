import Foundation

/// Physical ANSI key positions. The bottom and top letter rows play adjacent octaves.
enum KeyMap {
    static let names = [
        "Z", "S", "X", "D", "C", "V", "G", "B", "H", "N", "J", "M",
        "Q", "2", "W", "3", "E", "R", "5", "T", "6", "Y", "7", "U", "I"
    ]
    static let codes: [UInt16] = [
        6, 1, 7, 2, 8, 9, 5, 11, 4, 45, 38, 46,
        12, 19, 13, 20, 14, 15, 23, 17, 22, 16, 26, 32, 34
    ]
    static let whites = [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24]
    static let blacks = [1, 3, 6, 8, 10, 13, 15, 18, 20, 22]
    static let tones = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
    static let sargam = ["Sa", "re", "Re", "ga", "Ga", "Ma", "Ma♯", "Pa", "dha", "Dha", "ni", "Ni"]

    static func index(_ code: UInt16) -> Int? {
        // The comma after M is a second way to play the middle Sa.
        code == 43 ? 12 : codes.firstIndex(of: code)
    }
}

struct Tuning: Equatable {
    var tonic = 0
    var octave = 0

    func midi(_ key: Int) -> Int { 48 + tonic + 12 * octave + key }

    func label(_ key: Int, western: Bool) -> String {
        if western {
            let note = midi(key)
            return KeyMap.tones[note % 12] + String(note / 12 - 1)
        }
        return KeyMap.sargam[key % 12]
    }
}

struct Keys {
    private var held = Set<UInt16>()
    var pointer: Int?
    var down: Set<Int> {
        var indices = Set(held.compactMap(KeyMap.index))
        if let pointer { indices.insert(pointer) }
        return indices
    }
    var space: Bool { held.contains(49) }

    mutating func change(_ code: UInt16, pressed: Bool) {
        if pressed { held.insert(code) }
        else { held.remove(code) }
    }
}

/// Median filtering rejects single-frame glitches. A one-degree play in either
/// direction absorbs the sensor's alternating integer values at a fixed angle.
struct HingeMotion {
    private var last: Double?
    private var previous: Double?
    private var anchor: Double?
    private(set) var angle: Double?

    mutating func sample(_ value: Double) -> Double {
        guard value.isFinite, (0...180).contains(value) else { return 0 }
        let a = last ?? value, b = previous ?? a
        let median = max(min(a, b), min(max(a, b), value))
        previous = last
        last = value
        let delta = median - (anchor ?? median)
        if anchor == nil || abs(delta) > 24 {
            angle = median
            anchor = median
            return 0
        }
        if abs(median - (angle ?? median)) >= 2 { angle = median }
        guard abs(delta) > 1 else { return 0 }
        anchor = median - (delta > 0 ? 1 : -1)
        return abs(delta) - 1
    }
}

struct Bellows {
    private(set) var pressure = 0.0
    private var air = 0.0

    mutating func pump(travel: Double) {
        // A small stroke in either direction charges the reservoir.
        air = min(1, air + travel * 0.17)
    }

    mutating func advance(seconds: Double, voices: Int, space: Bool, automatic: Bool) {
        let dt = min(0.1, max(0, seconds))
        if automatic || space {
            air = min(1, air + 5.4 * dt)
        } else {
            let drain = voices == 0 ? 0.12 : 0.29 + 0.052 * Double(voices - 1)
            air = max(0, air - drain * dt)
        }
        pressure += (air - pressure) * (1 - exp(-dt / 0.045))
        if pressure < 0.0005 { pressure = 0 }
        if pressure > 0.9995 { pressure = 1 }
    }
}

/// The first sensor sample must never create air. A delayed read or wake
/// should not turn the whole change since the last session into one stroke.
struct HingeState {
    private var motion = HingeMotion()
    private var lastReading: TimeInterval?
    private var start: TimeInterval
    private(set) var unavailable = false
    var degrees: Int? { motion.angle.map { Int($0.rounded()) } }

    init(now: TimeInterval) { start = now }

    mutating func receive(_ value: Double, now: TimeInterval) -> Double {
        if let lastReading, now - lastReading > 0.35 { motion = HingeMotion() }
        lastReading = now
        unavailable = false
        return motion.sample(value)
    }

    mutating func checkTimeout(now: TimeInterval) {
        if now - (lastReading ?? start) > 0.6 {
            motion = HingeMotion()
            unavailable = true
        }
    }
}
