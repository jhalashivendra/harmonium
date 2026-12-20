import Foundation

@main
enum InstrumentChecks {
    static func main() {
        precondition(Set(KeyMap.codes).count == 25)
        precondition(Set(KeyMap.whites + KeyMap.blacks) == Set(0...24))
        var keys = Keys()
        for (index, code) in KeyMap.codes.enumerated() {
            precondition(KeyMap.index(code) == index)
            keys.change(code, pressed: true)
        }
        precondition(keys.down == Set(0...24))
        keys.change(43, pressed: true)
        keys.pointer = 7
        for code in KeyMap.codes { keys.change(code, pressed: false) }
        precondition(keys.down == [7, 12])
        keys.pointer = 12
        keys.change(43, pressed: false)
        precondition(keys.down == [12])
        keys.pointer = nil
        precondition(keys.down.isEmpty)
        precondition(Tuning().midi(12) == 60)
        precondition(Tuning(tonic: 11, octave: 2).label(24, western: true) == "B7")
        precondition(Tuning(tonic: 0, octave: -2).midi(0) == 24)
        print("Key positions, chord ownership, octave and tuning passed.")

        var hinge = HingeState(now: 0)
        var bellows = Bellows()
        var time = 0.0
        func stroke(_ angles: [Int]) {
            for angle in angles {
                time += 1.0/30.0
                let movement = hinge.receive(Double(angle), now: time)
                bellows.pump(travel: movement)
                bellows.advance(seconds: 1.0/30.0, voices: 1, space: false, automatic: false)
            }
        }
        stroke([85, 96, 85])
        for _ in 0..<30 { stroke([85, 86, 86, 85]) }
        stroke([145, 85, 86, 85])
        precondition(bellows.pressure == 0)
        stroke([86, 87, 88, 89, 90, 90, 90])
        let out = bellows.pressure
        precondition(out > 0.35 && out < 0.8)
        stroke([89, 88, 87, 86, 85, 84, 84, 84])
        precondition(bellows.pressure > 0.9)
        var chord = bellows
        for _ in 0..<120 {
            bellows.advance(seconds: 1/60, voices: 1, space: false, automatic: false)
            chord.advance(seconds: 1/60, voices: 4, space: false, automatic: false)
        }
        precondition(chord.pressure + 0.25 < bellows.pressure)
        stroke(Array(repeating: 84, count: 120))
        precondition(bellows.pressure == 0)
        hinge.checkTimeout(now: time + 1)
        precondition(hinge.unavailable && hinge.degrees == nil)
        precondition(hinge.receive(98, now: time + 1.1) == 0 && !hinge.unavailable)
        precondition(hinge.receive(115, now: time + 1.6) == 0)
        print("Rest jitter, glitches, pumping in both directions, decay and reconnect passed.")

        for auto in [false, true] {
            var supply = Bellows()
            for _ in 0..<60 {
                supply.advance(seconds: 1/60, voices: 5, space: !auto, automatic: auto)
            }
            precondition(supply.pressure == 1)
        }
        print("Space and automatic air passed.")
    }
}
