import Foundation
import IOKit.hid

/// Poll on one serial queue. HID feature requests can block.
final class LidSensor {
    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
    private var device: IOHIDDevice?
    private var retryAfter: TimeInterval = 0
    private var readFailures = 0
    private(set) var diagnostic = "Checking hinge"

    deinit {
        if let device { IOHIDDeviceClose(device, 0) }
    }

    func readDegrees() -> Double? {
        if device == nil { connectIfDue() }
        guard let device else { return nil }

        // Undocumented Apple report 1 has a one-byte ID and a little-endian
        // angle in whole degrees. Reject unfamiliar layouts and invalid values.
        var report = [UInt8](repeating: 0, count: 8)
        var size = report.count
        let status = IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, 1, &report, &size)
        let degrees = Int(report[1]) | (Int(report[2]) << 8)
        guard status == kIOReturnSuccess, size == 3, report[0] == 1, degrees <= 180 else {
            diagnostic = "Hinge reading unavailable"
            readFailures += 1
            if readFailures >= 3 {
                IOHIDDeviceClose(device, 0)
                self.device = nil
                retryAfter = ProcessInfo.processInfo.systemUptime + 1
            }
            return nil
        }
        readFailures = 0
        diagnostic = "Hinge connected"
        return Double(degrees)
    }

    private func connectIfDue() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now >= retryAfter else { return }
        retryAfter = now + 3

        // Re-enumerate on each attempt in case sleep invalidated the handle.
        // Match only Apple's hinge sensor, never keyboards or pointing devices.
        let match = [
            kIOHIDVendorIDKey: 0x05ac,
            kIOHIDDeviceUsagePageKey: 0x20,
            kIOHIDDeviceUsageKey: 0x8a
        ]
        IOHIDManagerSetDeviceMatching(manager, match as CFDictionary)
        guard let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>,
              let candidate = devices.first else {
            diagnostic = "No hinge sensor found"
            return
        }
        let status = IOHIDDeviceOpen(candidate, 0)
        guard status == kIOReturnSuccess else {
            diagnostic = status == kIOReturnNotPermitted ? "Hinge access denied" : "Hinge unavailable"
            return
        }
        readFailures = 0
        device = candidate
    }
}
