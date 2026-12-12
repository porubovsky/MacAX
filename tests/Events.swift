import Cocoa

let app = NSApplication.shared
let win = NSWindow(
  contentRect: NSMakeRect(0, 0, 400, 260), styleMask: [.titled, .closable], backing: .buffered,
  defer: false)
win.title = "MacAX event test"
app.setActivationPolicy(.regular)
let monitor = NSEvent.addLocalMonitorForEvents(matching: [
  .keyDown, .scrollWheel, .leftMouseDown, .leftMouseDragged, .leftMouseUp,
]) { e in
  if e.type == .keyDown {
    print("key", e.keyCode, e.modifierFlags.rawValue)
    if e.keyCode == 6 && e.modifierFlags.contains([.command, .shift]) { print("shortcut") }
  } else {
    print(
      e.type == .leftMouseDragged
        ? "leftMouseDragged" : e.type == .leftMouseUp ? "leftMouseUp" : "other",
      Int(e.locationInWindow.x), Int(e.locationInWindow.y))
    if e.type == .scrollWheel { print("scroll", Int(e.scrollingDeltaX), Int(e.scrollingDeltaY)) }
  }
  fflush(stdout)
  return nil
}
win.center()
win.makeKeyAndOrderFront(nil)
app.activate(ignoringOtherApps: true)
Timer.scheduledTimer(withTimeInterval: 45, repeats: false) { _ in app.terminate(nil) }
app.run()
