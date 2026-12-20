import Foundation

// Compile this file with Sources/Harmonium/ReedEngine.swift as an executable.
// No audio output device is needed and no sound is sent to the speakers.
@main
enum AudioChecks {
    static func main() {
        for sampleRate in [8_000.0, 44_100.0, 48_000.0, 96_000.0] {
            let controls = ReedControls()
            let synth = ReedSynth(sampleRate: sampleRate, controls: controls)
            func play(_ notes: Set<Int>, pressure: Double, volume: Double = 1,
                      double: Bool = false, seconds: Double = 0.4) -> [Float] {
                controls.update(notes: notes, pressure: pressure, volume: volume, doubleReed: double)
                let count = Int(seconds * sampleRate)
                var left = [Float](repeating: .nan, count: count)
                var right = left
                left.withUnsafeMutableBufferPointer { l in
                    right.withUnsafeMutableBufferPointer { r in
                        for i in stride(from: 0, to: count, by: 128) {
                            synth.render(left: l.baseAddress! + i, right: r.baseAddress! + i,
                                         frames: min(128, count - i))
                        }
                    }
                }
                precondition(left.allSatisfy { abs($0) <= 1 })
                precondition(right.allSatisfy { abs($0) <= 1 })
                return left
            }
            func rms(_ samples: [Float]) -> Float {
                let slice = samples.suffix(samples.count / 2)
                return sqrt(slice.reduce(0) { $0 + $1 * $1 } / Float(slice.count))
            }
            func magnitude(_ samples: [Float], hertz: Double) -> Double {
                let slice = samples.suffix(samples.count / 2)
                var real = 0.0, imaginary = 0.0
                for (i, sample) in slice.enumerated() {
                    let phase = 2 * .pi * Double(i) * hertz / sampleRate
                    real += Double(sample) * cos(phase)
                    imaginary += Double(sample) * sin(phase)
                }
                return 2 * hypot(real, imaginary) / Double(slice.count)
            }
            precondition(rms(play([69], pressure: 0)) == 0)
            precondition(rms(play([], pressure: 1)) == 0)
            let soft = play([69], pressure: 0.2)
            let a = play([69], pressure: 0.75)
            precondition(rms(a) > 3 * rms(soft))
            precondition(magnitude(a, hertz: 440) > 0.1)
            precondition(magnitude(a, hertz: 880) > 0.03)
            precondition(magnitude(a, hertz: 445) < 0.02)

            // One second of steady sound resolves the companion rank's
            // slightly sharper pitch separately from the main 440 Hz reed.
            let doubled = play([69], pressure: 0.75, double: true, seconds: 2)
            precondition(magnitude(doubled, hertz: 440) > 0.07)
            precondition(magnitude(doubled, hertz: 441) > 0.025)

            let chord = play([60, 64, 67], pressure: 1, double: true)
            for hz in [261.63, 329.63, 392.0] {
                precondition(magnitude(chord, hertz: hz) > 0.025)
            }
            let release = play([], pressure: 1)
            precondition(abs(release[0]) + abs(release[1]) > 0.0001)
            precondition(rms(release) == 0)

            _ = play(Set(-1...128), pressure: 1, double: true, seconds: 0.06)
            precondition(rms(play([60], pressure: 1, volume: 0)) < 0.00001)
            precondition(rms(play([60], pressure: 0)) == 0)
            print("Passed at \(Int(sampleRate)) Hz. A4 RMS \(rms(a)), chord RMS \(rms(chord)).")
        }
    }
}
