import Cocoa

func visual(_ window: AXUIElement, _ app: NSRunningApplication) {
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
  guard args.count == 5, args[2] == rect,
    let x = Int(args[3]), let y = Int(args[4]), x >= 0, y >= 0,
    CGFloat(x) < frame.width, CGFloat(y) < frame.height
  else {
    fail("click BUNDLE frame X Y requires current frame and local point coordinates")
  }
  let point = CGPoint(x: frame.minX + CGFloat(x), y: frame.minY + CGFloat(y))
  var hit: AXUIElement?
  var pid: pid_t = 0
  guard
    AXUIElementCopyElementAtPosition(
      AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &hit) == .success,
    let element = hit, AXUIElementGetPid(element, &pid) == .success, pid == app.processIdentifier,
    belongs(element, window), app.isActive,
    let down = CGEvent(
      mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point,
      mouseButton: .left),
    let up = CGEvent(
      mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left
    )
  else { fail("Cannot verify target window") }
  down.post(tap: .cghidEventTap)
  up.post(tap: .cghidEventTap)
  print("Click posted. Verify the result.")
}

func belongs(_ element: AXUIElement, _ window: AXUIElement) -> Bool {
  var current = element
  for _ in 0..<32 {
    if CFEqual(current, window) { return true }
    guard let parent = get(current, "AXParent"), CFGetTypeID(parent) == AXUIElementGetTypeID() else { break }
    current = parent as! AXUIElement
  }
  return false
}
