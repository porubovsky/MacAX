import Cocoa

func visual(_ window: AXUIElement, _ app: NSRunningApplication) {
  if args[0] == "key" {
    shortcut(window, app)
    return
  }
  guard app.isActive, let p = get(window, "AXPosition"), let s = get(window, "AXSize"),
    CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID()
  else { fail("Need a foreground window with bounds") }
  var origin = CGPoint.zero
  var size = CGSize.zero
  guard AXValueGetValue(p as! AXValue, .cgPoint, &origin),
    AXValueGetValue(s as! AXValue, .cgSize, &size)
  else { fail("Missing frame") }
  let frame = CGRect(origin: origin, size: size).integral
  guard !frame.isEmpty, CGDisplayBounds(CGMainDisplayID()).contains(frame)
  else { fail("Move the whole window onto the main display") }
  let rect = [frame.minX, frame.minY, frame.width, frame.height].map { String(Int($0)) }.joined(
    separator: ",")
  if args[0] == "frame" {
    print(rect)
    return
  }
  if args[0] == "shot" {
    guard args.count == 2 else { fail("shot BUNDLE") }
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let file = dir.appendingPathComponent("window.png")
    do {
      try FileManager.default.createDirectory(
        at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
      let task = Process()
      task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
      task.arguments = ["-x", "-t", "png", "-R" + rect, file.path]
      try task.run()
      task.waitUntilExit()
      guard task.terminationStatus == 0, app.isActive,
        let bitmap = NSBitmapImageRep(data: try Data(contentsOf: file))
      else {
        try? FileManager.default.removeItem(at: dir)
        fail("Capture failed or focus changed")
      }
      print(file.path)
      print("frame=\(rect) pixels=\(bitmap.pixelsWide)x\(bitmap.pixelsHigh)")
    } catch { fail(error.localizedDescription) }
    return
  }
  let action = args[0]
  guard args.count == (action == "click" ? 5 : 7), args[2] == rect else {
    fail("Expected current frame and local coordinates. Run frame BUNDLE first.")
  }
  func point(_ i: Int) -> CGPoint {
    guard let x = Int(args[i]), let y = Int(args[i + 1]), x >= 0, y >= 0,
      CGFloat(x) < frame.width, CGFloat(y) < frame.height
    else { fail("Point outside window") }
    return CGPoint(x: frame.minX + CGFloat(x), y: frame.minY + CGFloat(y))
  }
  func valid(_ pt: CGPoint) -> Bool {
    var hit: AXUIElement?
    var pid: pid_t = 0
    guard app.isActive,
      AXUIElementCopyElementAtPosition(
        AXUIElementCreateSystemWide(), Float(pt.x), Float(pt.y), &hit) == .success,
      let element = hit, AXUIElementGetPid(element, &pid) == .success, pid == app.processIdentifier,
      belongs(element, window)
    else { return false }
    return true
  }
  let start = point(3)
  guard valid(start) else { fail("Cannot verify target window") }
  if action == "scroll" {
    guard let dx = Int32(args[5]), let dy = Int32(args[6]),
      (-2000...2000).contains(dx), (-2000...2000).contains(dy), dx != 0 || dy != 0,
      let wheel = CGEvent(
        scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
        wheel1: dy, wheel2: dx, wheel3: 0)
    else { fail("Expected nonzero scroll vector DX DY within ±2000") }
    wheel.location = start
    wheel.post(tap: .cghidEventTap)
  } else {
    let end = action == "drag" ? point(5) : start
    guard valid(end), action != "drag" || start != end,
      let down = CGEvent(
        mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: start,
        mouseButton: .left),
      let up = CGEvent(
        mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: start,
        mouseButton: .left)
    else { fail("Invalid mouse target") }
    func perform() -> Bool {
      down.post(tap: .cghidEventTap)
      defer { up.post(tap: .cghidEventTap) }
      if action == "drag" {
        for step in 1...24 {
          usleep(16000)
          let t = CGFloat(step) / 24
          let pt = CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
          guard valid(pt),
            let move = CGEvent(
              mouseEventSource: nil, mouseType: .leftMouseDragged,
              mouseCursorPosition: pt, mouseButton: .left)
          else { return false }
          up.location = pt
          move.post(tap: .cghidEventTap)
        }
      }
      return true
    }
    guard perform() else { fail("Drag interrupted. Released at last checked point.") }
  }
  print("Event posted. Verify the result.")
}

func belongs(_ element: AXUIElement, _ window: AXUIElement) -> Bool {
  var current = element
  for _ in 0..<32 {
    if CFEqual(current, window) { return true }
    guard let parent = get(current, "AXParent"), CFGetTypeID(parent) == AXUIElementGetTypeID()
    else { break }
    current = parent as! AXUIElement
  }
  return false
}

func shortcut(_ window: AXUIElement, _ app: NSRunningApplication) {
  guard args.count == 3 else { fail("key BUNDLE cmd+shift+z") }
  let parts = args[2].lowercased().components(separatedBy: "+")
  let codes: [String: CGKeyCode] = [
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11,
    "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21,
    "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35,
    "enter": 36, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46, "tab": 48, "space": 49,
    "backspace": 51, "esc": 53, "home": 115, "pageup": 116, "delete": 117, "end": 119,
    "pagedown": 121, "left": 123, "right": 124, "down": 125, "up": 126,
  ]
  let mods: [String: CGEventFlags] = [
    "cmd": .maskCommand, "shift": .maskShift, "ctrl": .maskControl, "option": .maskAlternate,
  ]
  var flags: CGEventFlags = []
  for part in parts.dropLast() {
    guard let flag = mods[part], !flags.contains(flag) else { fail("Invalid modifier") }
    flags.insert(flag)
  }
  guard let code = codes[parts.last ?? ""], app.isActive,
    let focused = get(AXUIElementCreateApplication(app.processIdentifier), "AXFocusedWindow"),
    CFEqual(focused, window),
    let down = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true),
    let up = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false)
  else { fail("Unknown key or inactive target") }
  for event in [down, up] {
    event.flags = flags
    event.post(tap: .cghidEventTap)
  }
  print("Key posted. Verify the result.")
}
