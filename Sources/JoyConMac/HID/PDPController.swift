import Foundation
import IOKit
import IOKit.hid

// PDP "Lic Pro Controller" (VID 0x0E6F, PID 0x0186) handler.
// Speaks the standard Nintendo Switch "simple HID" report 0x3F (12 bytes,
// no init handshake required). Same format any Switch console expects.
//
// Report 0x3F layout:
//   [0]    = 0x3F (report ID)
//   [1]    = buttons low : Y B A X L R ZL ZR  (bit 0..7)
//   [2]    = buttons high: - + LStk RStk Home Capture _ _
//   [3]    = dpad HAT (0=N, 1=NE, 2=E, 3=SE, 4=S, 5=SW, 6=W, 7=NW, 8=neutral)
//   [4..5] = LX (u16 LE, ~32768 = center)
//   [6..7] = LY
//   [8..9] = RX
//   [10..11]= RY
final class PDPController {
    private let manager: IOHIDManager
    private var inputBuf: UnsafeMutablePointer<UInt8>
    private let bufSize = 64
    private let injector = InputInjector()
    private let bindings = Bindings.default
    private var lastButtons: [String: Bool] = [:]
    private var rx: Double = 0   // -1..1, right stick (cursor)
    private var ry: Double = 0
    private var lx: Double = 0   // -1..1, left stick (scroll)
    private var ly: Double = 0
    private var cursorTimer: Timer?

    init() {
        manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        inputBuf = UnsafeMutablePointer<UInt8>.allocate(capacity: bufSize)
        let matches: [CFDictionary] = [
            [kIOHIDVendorIDKey: 0x0E6F, kIOHIDProductIDKey: 0x0186] as CFDictionary,
        ]
        IOHIDManagerSetDeviceMatchingMultiple(manager, matches as CFArray)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { ctx, _, _, device in
            guard let ctx else { return }
            Unmanaged<PDPController>.fromOpaque(ctx).takeUnretainedValue().matched(device)
        }, ctx)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    }

    func start() {
        let r = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        print("[pdp] manager open: \(r == kIOReturnSuccess ? "OK" : String(format: "0x%x", r))")
        cursorTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 90.0, repeats: true) { [weak self] _ in
            self?.tickCursor()
        }
    }

    private func matched(_ device: IOHIDDevice) {
        let r = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        if r != kIOReturnSuccess {
            print("[pdp] device open failed: \(String(format: "0x%x", r))")
            return
        }
        print("[pdp] Lic Pro Controller opened — ready")
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(device, inputBuf, bufSize, { ctx, _, _, _, reportID, data, len in
            guard let ctx else { return }
            Unmanaged<PDPController>.fromOpaque(ctx).takeUnretainedValue().report(id: reportID, data: data, len: len)
        }, ctx)
        IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    }

    private func report(id: UInt32, data: UnsafePointer<UInt8>, len: CFIndex) {
        // guard id == 0x3F, len >= 12 else { return }
        let b = UnsafeBufferPointer(start: data, count: len)

        let lo = b[1]
        let hi = b[2]
        let hat = b[3]
        
        let curr: [String: Bool] = [
            // PDP Lic Pro swaps A/B and X/Y vs. the Nintendo Switch spec.
            "A":  (lo & 0x02) != 0,
            "B":  (lo & 0x01) != 0,
            "X":  (lo & 0x08) != 0,
            "Y":  (lo & 0x04) != 0,

            "L":  (lo & 0x10) != 0,
            "R":  (lo & 0x20) != 0,
            "ZL": (lo & 0x40) != 0,
            "ZR": (lo & 0x80) != 0,

            "-":  (hi & 0x01) != 0,
            "+":  (hi & 0x02) != 0,

            "LS": (hi & 0x04) != 0,
            "RS": (hi & 0x08) != 0,

            "Home":    (hi & 0x10) != 0,
            "Capture": (hi & 0x20) != 0,  
            
            "Up":    hat == 7 || hat == 0 || hat == 1,
            "Right": hat == 1 || hat == 2 || hat == 3,
            "Down":  hat == 3 || hat == 4 || hat == 5,
            "Left":  hat == 5 || hat == 6 || hat == 7,
        ]
        dispatchEdges(curr, lo, hi, hat)
        // print("[pdp] \(lo) \(hi) \(hat)")

        // Sticks (u16 LE, normalize around 32768).
        // Right stick → cursor, left stick → scroll wheel.
        let lxRaw = Int(b[4]) | (Int(b[5]) << 8)
        let lyRaw = Int(b[6]) | (Int(b[7]) << 8)
        let rxRaw = Int(b[8]) | (Int(b[9]) << 8)
        let ryRaw = Int(b[10]) | (Int(b[11]) << 8)
        lx = (Double(lxRaw) - 32768.0) / 32768.0
        ly = (Double(lyRaw) - 32768.0) / 32768.0
        rx = (Double(rxRaw) - 32768.0) / 32768.0
        ry = (Double(ryRaw) - 32768.0) / 32768.0
    }

    private func dispatchEdges(_ curr: [String: Bool], _ lo: UInt8, _ hi: UInt8, _ hat: UInt8) {
        for (name, c) in curr {
            let p = lastButtons[name] ?? false
            if p == c { continue }
            lastButtons[name] = c
            if c { print("[pdp] \(name) -- \(lo) \(hi) \(hat)") }
            apply(name: name, pressed: c)
        }
    }

    private func apply(name: String, pressed: Bool) {
        switch name {
        case "A":  bindings.onA(pressed, injector)
        case "B":  bindings.onB(pressed, injector)
        case "X":  bindings.onX(pressed, injector)
        case "Y":  bindings.onY(pressed, injector)
        case "R":  bindings.onR(pressed, injector)
        case "ZR": bindings.onZR(pressed, injector)
        case "L":  bindings.onL(pressed, injector)
        case "ZL": bindings.onZL(pressed, injector)
        case "+":  bindings.onPlus(pressed, injector)
        case "-":  bindings.onMinus(pressed, injector)
        case "Home": bindings.onHome(pressed, injector)
        case "Up":    bindings.onUp(pressed, injector)
        case "Down":  bindings.onDown(pressed, injector)
        case "Left":  bindings.onLeft(pressed, injector)
        case "Right": bindings.onRight(pressed, injector)
        default: break
        }
    }

    private func tickCursor() {
        let dz = 0.15

        // Right stick → cursor. PDP reports stick-up as a high Y value,
        // which already matches macOS screen-down (top-left origin), so use
        // ry directly (no negation).
        let dxR = abs(rx) < dz ? 0 : rx
        let dyR = abs(ry) < dz ? 0 : ry
        if dxR != 0 || dyR != 0 {
            injector.moveMouse(dx: dxR * bindings.cursorSpeed, dy: dyR * bindings.cursorSpeed)
        }

        // Left stick → scroll. dy > 0 in CGEvent scrolls up (content down),
        // so push-up (ly < center → ly negative) should scroll up → flip ly.
        let dxL = abs(lx) < dz ? 0 : lx
        let dyL = abs(ly) < dz ? 0 : -ly
        if dxL != 0 || dyL != 0 {
            injector.scroll(dx: dxL * bindings.scrollSpeed, dy: dyL * bindings.scrollSpeed)
        }
    }
}
