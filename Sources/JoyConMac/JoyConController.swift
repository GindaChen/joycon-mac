import Foundation
import GameController

// GameController.framework path. Pro Controller works fully (face buttons,
// shoulders, sticks, dpad, +, -, Home). Single Joy-Cons enumerate but never
// emit input events because Apple's gamecontrollerd never runs the Nintendo
// init handshake — see README.
final class JoyConController {
    private let injector = InputInjector()
    private let bindings = Bindings.default

    private var controller: GCController?
    private var cursorTimer: Timer?

    // Edge tracking: GCControllerButtonInput → previous pressed state
    private struct ButtonState { var pressed = false }
    private var states: [String: Bool] = [:]

    func start() {
        NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect, object: nil, queue: .main
        ) { [weak self] note in
            if let c = note.object as? GCController { self?.attach(c) }
        }
        NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect, object: nil, queue: .main
        ) { [weak self] note in
            if let c = note.object as? GCController, c === self?.controller {
                print("[ctrl] disconnected")
                self?.controller = nil
            }
        }
        GCController.startWirelessControllerDiscovery {}
        for c in GCController.controllers() { attach(c) }

        cursorTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 90.0, repeats: true) { [weak self] _ in
            self?.tickCursor()
        }
    }

    private func attach(_ c: GCController) {
        guard controller == nil else { return }
        controller = c
        print("[ctrl] connected: \(c.vendorName ?? "unknown")  (\(c.productCategory))")
        print("[ctrl] extendedGamepad=\(c.extendedGamepad != nil)  microGamepad=\(c.microGamepad != nil)")

        guard let gp = c.extendedGamepad else {
            print("[ctrl] no extendedGamepad profile — input will not be received")
            return
        }
        gp.valueChangedHandler = { [weak self] gp, _ in
            self?.handleExtended(gp)
        }
    }

    private func handleExtended(_ gp: GCExtendedGamepad) {
        edge("A",     gp.buttonA,        bindings.onA)
        edge("B",     gp.buttonB,        bindings.onB)
        edge("X",     gp.buttonX,        bindings.onX)
        edge("Y",     gp.buttonY,        bindings.onY)
        edge("R",     gp.rightShoulder,  bindings.onR)
        edge("ZR",    gp.rightTrigger,   bindings.onZR)
        edge("L",     gp.leftShoulder,   bindings.onL)
        edge("ZL",    gp.leftTrigger,    bindings.onZL)
        edge("+",     gp.buttonMenu,     bindings.onPlus)
        if let opts = gp.buttonOptions { edge("-", opts, bindings.onMinus) }
        if let home = gp.buttonHome    { edge("Home", home, bindings.onHome) }
        edge("Up",    gp.dpad.up,        bindings.onUp)
        edge("Down",  gp.dpad.down,      bindings.onDown)
        edge("Left",  gp.dpad.left,      bindings.onLeft)
        edge("Right", gp.dpad.right,     bindings.onRight)
    }

    private func edge(_ name: String, _ btn: GCControllerButtonInput, _ action: (Bool, InputInjector) -> Void) {
        let now = btn.isPressed
        let was = states[name] ?? false
        guard now != was else { return }
        states[name] = now
        if now { print("[btn] \(name)") }
        action(now, injector)
    }

    private func tickCursor() {
        guard let gp = controller?.extendedGamepad else { return }
        let s = gp.rightThumbstick
        let dx = Double(s.xAxis.value)
        let dy = Double(-s.yAxis.value)
        if abs(dx) < 0.12 && abs(dy) < 0.12 { return }
        injector.moveMouse(dx: dx * bindings.cursorSpeed, dy: dy * bindings.cursorSpeed)
    }
}
