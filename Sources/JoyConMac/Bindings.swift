import Foundation

// Each closure runs on button edge — `pressed` is true on press, false on release.
// For buttons that only make sense as a tap (keys), wrap the body in `if pressed`.
// For mouse buttons, forward `pressed` so hold-to-drag works.
struct Bindings {
    var cursorSpeed: Double = 14.0   // px per tick at full stick deflection (~90 Hz)
    var scrollSpeed: Double = 25.0   // pixels per tick at full left-stick deflection

    var onA:     (Bool, InputInjector) -> Void
    var onB:     (Bool, InputInjector) -> Void
    var onX:     (Bool, InputInjector) -> Void
    var onY:     (Bool, InputInjector) -> Void
    var onR:     (Bool, InputInjector) -> Void
    var onZR:    (Bool, InputInjector) -> Void
    var onL:     (Bool, InputInjector) -> Void
    var onZL:    (Bool, InputInjector) -> Void
    var onPlus:  (Bool, InputInjector) -> Void
    var onMinus: (Bool, InputInjector) -> Void
    var onHome:  (Bool, InputInjector) -> Void
    var onUp:    (Bool, InputInjector) -> Void
    var onDown:  (Bool, InputInjector) -> Void
    var onLeft:  (Bool, InputInjector) -> Void
    var onRight: (Bool, InputInjector) -> Void

    static let `default` = Bindings(
        onA:     { pressed, inj in inj.mouseLeft(down: pressed) },
        onB:     { pressed, inj in inj.mouseRight(down: pressed) },
        onX:     { pressed, inj in if pressed { inj.tap(.space) } },
        onY:     { pressed, inj in if pressed { inj.tap(.return_) } },
        onR:     { pressed, inj in if pressed { inj.tap(.tab, flags: .maskCommand) } },
        onZR:    { pressed, inj in if pressed { inj.tap(.f3) } },
        onL:     { pressed, inj in if pressed { inj.tap(.tab, flags: [.maskCommand, .maskShift]) } },
        onZL:    { pressed, inj in if pressed { inj.tap(.f3) } },
        onPlus:  { pressed, inj in if pressed { inj.tap(.escape) } },
        onMinus: { pressed, inj in if pressed { inj.tap(.escape) } },
        onHome:  { pressed, inj in if pressed { inj.tap(.space, flags: .maskCommand) } },
        onUp:    { pressed, inj in if pressed { inj.tap(.upArrow) } },
        onDown:  { pressed, inj in if pressed { inj.tap(.downArrow) } },
        onLeft:  { pressed, inj in if pressed { inj.tap(.leftArrow) } },
        onRight: { pressed, inj in if pressed { inj.tap(.rightArrow) } }
    )
}
