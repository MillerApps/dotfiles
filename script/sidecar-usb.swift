import Foundation
import IOKit

guard CommandLine.arguments.count == 3 else {
    NSLog("usage: sidecar-usb <wakeup-hook> <sleep-hook>")
    exit(1)
}
let wakeHook = URL(fileURLWithPath: CommandLine.arguments[1])
let sleepHook = URL(fileURLWithPath: CommandLine.arguments[2])
var attachedIPads = Set<UInt64>()

// Use the same USB vendor and product checks as sidecarctl.
func isIPad(_ device: io_service_t) -> Bool {
    func property(_ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(device, key as CFString, nil, 0)?.takeRetainedValue()
    }

    guard property("idVendor") as? Int == 0x05ac else { return false }
    return (property("USB Product Name") as? String)?.contains("iPad") == true
}

func runHook(_ url: URL, arguments: [String] = []) {
    do {
        let process = try Process.run(url, arguments: arguments)
        // Finish the short disconnect hook before handling a quick replug.
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            NSLog("Sidecar USB: \(url.path) exited with status \(process.terminationStatus)")
        }
    } catch {
        NSLog("Sidecar USB: \(error)")
    }
}

@MainActor
func devicesChanged(_ devices: io_iterator_t, attaching: Bool) {
    let wasEmpty = attachedIPads.isEmpty
    // Drain the iterator to rearm notifications. On removal only the registry
    // ID is needed, since USB properties may already be unavailable.
    while true {
        let device = IOIteratorNext(devices)
        guard device != IO_OBJECT_NULL else { break }
        defer { IOObjectRelease(device) }

        var id: UInt64 = 0
        guard IORegistryEntryGetRegistryEntryID(device, &id) == KERN_SUCCESS else { continue }
        if attaching {
            if isIPad(device) { attachedIPads.insert(id) }
        } else {
            attachedIPads.remove(id)
        }
    }

    guard wasEmpty != attachedIPads.isEmpty else { return }
    if attachedIPads.isEmpty {
        runHook(sleepHook)
    } else {
        runHook(wakeHook, arguments: ["--usb"])
    }
}

guard let port = IONotificationPortCreate(kIOMainPortDefault) else {
    NSLog("Sidecar USB: could not create an IOKit notification port")
    exit(1)
}

@MainActor
func observe(_ notification: String, handler: @escaping IOServiceMatchingCallback) {
    var iterator: io_iterator_t = 0
    let result = IOServiceAddMatchingNotification(
        port, notification, IOServiceMatching("IOUSBHostDevice"), handler, nil, &iterator
    )
    guard result == KERN_SUCCESS else {
        NSLog("Sidecar USB: could not register \(notification): \(result)")
        exit(1)
    }
    handler(nil, iterator)
}

// Arm removals before enumerating iPads already attached at login.
observe(kIOTerminatedNotification) { _, devices in
    MainActor.assumeIsolated { devicesChanged(devices, attaching: false) }
}
observe(kIOFirstMatchNotification) { _, devices in
    MainActor.assumeIsolated { devicesChanged(devices, attaching: true) }
}
IONotificationPortSetDispatchQueue(port, .main)
dispatchMain()
