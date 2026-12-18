// hyperxd — background agent for the HyperX Alloy FPS Pro on macOS.
//
// Every time the keyboard connects (and after the Mac wakes from sleep):
//   1. Switches its keyboard interfaces from boot to report protocol.
//      macOS leaves them in boot protocol, and in that mode the firmware disables
//      the FN layer (media keys, volume, LED brightness/modes, game mode).
//   2. Applies Alt ⇄ Win only on the HyperX (Alt = ⌘ Command, Win = ⌥ Option).
//
// Needs no special permission.

import AppKit
import Foundation
import HyperXUSB
import IOKit

let vendorID = 0x0951
let productID = 0x16D2

func log(_ s: String) {
    let ts = ISO8601DateFormatter().string(from: Date())
    FileHandle.standardError.write("[\(ts)] \(s)\n".data(using: .utf8)!)
}

// MARK: - Report protocol (enables FN)

func enableReportProtocol(attempt: Int = 1) {
    let r = hx_enable_report_protocol()
    if r == kIOReturnSuccess {
        log("Report protocol enabled: FN layer active")
    } else if attempt < 5 {
        // Right after plug-in macOS may still be configuring the device; retry.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { enableReportProtocol(attempt: attempt + 1) }
    } else {
        log("Could not enable report protocol: \(String(cString: hx_err(r)))")
    }
}

// MARK: - Alt ⇄ Win (hidutil)

let keyMapping = """
{"UserKeyMapping":[
  {"HIDKeyboardModifierMappingSrc":0x7000000E2,"HIDKeyboardModifierMappingDst":0x7000000E3},
  {"HIDKeyboardModifierMappingSrc":0x7000000E3,"HIDKeyboardModifierMappingDst":0x7000000E2},
  {"HIDKeyboardModifierMappingSrc":0x7000000E6,"HIDKeyboardModifierMappingDst":0x7000000E7},
  {"HIDKeyboardModifierMappingSrc":0x7000000E7,"HIDKeyboardModifierMappingDst":0x7000000E6}
]}
"""

func applyKeyMapping() {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
    p.arguments = ["property", "--matching", "{\"VendorID\":\(vendorID),\"ProductID\":\(productID)}",
                   "--set", keyMapping]
    p.standardOutput = FileHandle.nullDevice
    do {
        try p.run()
        p.waitUntilExit()
        log(p.terminationStatus == 0 ? "Alt⇄Win mapping applied" : "hidutil failed: \(p.terminationStatus)")
    } catch {
        log("Could not run hidutil: \(error)")
    }
}

func setUpKeyboard() {
    enableReportProtocol()
    applyKeyMapping()
}

// MARK: - Triggers

// The three HID interfaces show up together on connect: debounce into one setup.
var pending: DispatchWorkItem?
func scheduleSetUp(after delay: Double = 0.8) {
    pending?.cancel()
    let work = DispatchWorkItem { setUpKeyboard() }
    pending = work
    DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
}

let notifyPort = IONotificationPortCreate(kIOMainPortDefault)!
CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(notifyPort).takeUnretainedValue(), .defaultMode)
var addedIterator: io_iterator_t = 0

let matching = IOServiceMatching("IOHIDDevice") as NSMutableDictionary
matching["VendorID"] = vendorID
matching["ProductID"] = productID

let onAdded: IOServiceMatchingCallback = { _, iterator in
    var found = false
    while case let s = IOIteratorNext(iterator), s != 0 { IOObjectRelease(s); found = true }
    if found { scheduleSetUp() }
}
IOServiceAddMatchingNotification(notifyPort, kIOFirstMatchNotification, matching, onAdded, nil, &addedIterator)
// Drain once: arms the notification and handles an already-connected keyboard.
onAdded(nil, addedIterator)

// USB may be reset on wake without the device re-appearing.
NSWorkspace.shared.notificationCenter.addObserver(
    forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
) { _ in
    log("Woke from sleep")
    scheduleSetUp(after: 2)
}

log("hyperxd running")
CFRunLoopRun()
