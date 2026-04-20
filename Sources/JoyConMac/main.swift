import Foundation
import AppKit

// GameController.framework path. Works for the Pro Controller (and bare
// minimum for paired Joy-Cons, though Joy-Con buttons rarely fire — see
// README "Why no Joy-Con support" for why).
setbuf(stdout, nil)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let controller = JoyConController()
controller.start()

let pdp = PDPController()
pdp.start()

print("joycon-mac running. PDP Lic Pro Controller + GameController both active.")
print("Press Ctrl-C to quit.\n")
app.run()
