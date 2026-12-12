import ApplicationServices
import Cocoa

let args = Array(CommandLine.arguments.dropFirst())
func fail(_ s: String) -> Never {
  fputs(s + "\n", stderr)
  exit(1)
}
if args.first == "apps" {
  for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
    print(app.bundleIdentifier ?? "-", app.localizedName ?? "-")
  }
  exit(0)
}
let trusted = AXIsProcessTrustedWithOptions(
  ["AXTrustedCheckOptionPrompt": args.first == "authorize"] as CFDictionary)
guard trusted else { fail("Accessibility access required") }
if args.isEmpty || ["status", "authorize"].contains(args[0]) {
  print("Accessibility OK")
  exit(0)
}
guard args.count >= 2,
  let app = NSRunningApplication.runningApplications(withBundleIdentifier: args[1]).first
else { fail("Specify a running app bundle ID") }
let root = AXUIElementCreateApplication(app.processIdentifier)
AXUIElementSetMessagingTimeout(root, 2)
func get(_ e: AXUIElement, _ key: String) -> CFTypeRef? {
  var value: CFTypeRef?
  guard AXUIElementCopyAttributeValue(e, key as CFString, &value) == .success else { return nil }
  return value
}
guard let w = get(root, "AXFocusedWindow") ?? (get(root, "AXWindows") as? [AXUIElement])?.first
else { fail("No accessible window") }
if ["shot", "click", "scroll", "drag", "key", "frame"].contains(args[0]) {
  visual(w as! AXUIElement, app)
  exit(0)
}
var count = 0
var matches = [AXUIElement]()
func walk(_ e: AXUIElement, _ depth: Int) {
  guard depth < 24 && count < 800 else { return }
  count += 1
  let role = get(e, "AXRole") as? String ?? "?"
  if get(e, "AXSubrole") as? String == "AXSecureTextField" { return }
  let names = ["AXTitle", "AXDescription", "AXIdentifier"].compactMap { get(e, $0) as? String }
    .filter { !$0.isEmpty }
  if args[0] == "tree" {
    var labels = names
    if role == "AXStaticText", let s = get(e, "AXValue") as? String { labels.append(s) }
    print(
      String(repeating: " ", count: depth) + role,
      String(labels.joined(separator: " | ").prefix(180)).debugDescription)
  } else if args.count >= 4 && role == args[2] && names.contains(args[3]) {
    matches.append(e)
  }
  for child in get(e, "AXChildren") as? [AXUIElement] ?? [] { walk(child, depth + 1) }
}
walk(w as! AXUIElement, 0)
if count >= 800 { fail("Tree truncated") }
if args[0] == "tree" { exit(0) }
guard matches.count == 1, app.isActive else {
  fail("Need one exact match and foreground app. Matches: \(matches.count)")
}
let result: AXError
if args[0] == "press" {
  result = AXUIElementPerformAction(matches[0], "AXPress" as CFString)
} else if args[0] == "set", args.count == 5, ["AXTextField", "AXTextArea"].contains(args[2]) {
  result = AXUIElementSetAttributeValue(matches[0], "AXValue" as CFString, args[4] as CFString)
} else {
  fail("Unknown action")
}
guard result == .success else { fail("AX error \(result.rawValue)") }
print("OK")
