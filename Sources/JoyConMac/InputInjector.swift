import Foundation
import CoreGraphics
import AppKit

// CGEvent-based input injector. Needs Accessibility permission.
final class InputInjector {
    private let source = CGEventSource(stateID: .hidSystemState)
    private var leftDown = false
    private var rightDown = false

    // MARK: Keyboard

    func tap(_ key: KeyCode, flags: CGEventFlags = []) {
        guard let d = CGEvent(keyboardEventSource: source, virtualKey: key.rawValue, keyDown: true),
              let u = CGEvent(keyboardEventSource: source, virtualKey: key.rawValue, keyDown: false) else { return }
        d.flags = flags; u.flags = flags
        d.post(tap: .cghidEventTap)
        u.post(tap: .cghidEventTap)
    }

    // MARK: Mouse

    func moveMouse(dx: Double, dy: Double) {
        let loc = NSEvent.mouseLocation
        // NSEvent uses bottom-left origin; CGEvent uses top-left. Flip Y.
        guard let screen = NSScreen.screens.first else { return }
        let flippedY = screen.frame.height - loc.y
        let newPoint = CGPoint(x: loc.x + dx, y: flippedY + dy)
        let type: CGEventType = leftDown ? .leftMouseDragged : (rightDown ? .rightMouseDragged : .mouseMoved)
        let button: CGMouseButton = leftDown ? .left : .right
        guard let e = CGEvent(mouseEventSource: source, mouseType: type,
                              mouseCursorPosition: newPoint, mouseButton: button) else { return }
        e.post(tap: .cghidEventTap)
    }

    func mouseLeft(down: Bool) {
        leftDown = down
        post(mouseType: down ? .leftMouseDown : .leftMouseUp, button: .left)
    }

    func mouseRight(down: Bool) {
        rightDown = down
        post(mouseType: down ? .rightMouseDown : .rightMouseUp, button: .right)
    }

    // dy > 0 scrolls up (content moves down); dx > 0 scrolls right.
    func scroll(dx: Double, dy: Double) {
        guard let e = CGEvent(scrollWheelEvent2Source: source,
                              units: .pixel, wheelCount: 2,
                              wheel1: Int32(dy), wheel2: Int32(dx), wheel3: 0) else { return }
        e.post(tap: .cghidEventTap)
    }

    private func post(mouseType: CGEventType, button: CGMouseButton) {
        let loc = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first else { return }
        let pt = CGPoint(x: loc.x, y: screen.frame.height - loc.y)
        guard let e = CGEvent(mouseEventSource: source, mouseType: mouseType,
                              mouseCursorPosition: pt, mouseButton: button) else { return }
        e.post(tap: .cghidEventTap)
    }
}

enum KeyCode: CGKeyCode {
    case leftArrow  = 0x7B
    case rightArrow = 0x7C
    case downArrow  = 0x7D
    case upArrow    = 0x7E
    case space      = 0x31
    case tab        = 0x30
    case `return_`  = 0x24
    case escape     = 0x35
    case f3         = 0x63
    case f8         = 0x64
}
