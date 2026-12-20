// From the project root, run on the target Mac with the app closed.
// swiftc Sources/Harmonium/LidSensor.swift Tools/CheckHinge.swift -o .build/check-hinge
// .build/check-hinge
import Foundation

@main
struct CheckHinge {
    static func main() {
        let sensor = LidSensor()
        var readings = [Int]()
        for _ in 0..<120 {
            let start = ProcessInfo.processInfo.systemUptime
            if let value = sensor.readDegrees() {
                if readings.last != Int(value) { print("Hinge \(Int(value))°") }
                readings.append(Int(value))
            }
            let elapsed = ProcessInfo.processInfo.systemUptime - start
            Thread.sleep(forTimeInterval: max(0, 1.0 / 30 - elapsed))
        }
        guard let low = readings.min(), let high = readings.max() else {
            print(sensor.diagnostic)
            exit(1)
        }
        print("\(readings.count)/120 readings, range \(low)° to \(high)°")
        if readings.count < 120 { exit(1) }
    }
}
