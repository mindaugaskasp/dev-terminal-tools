// rex-hotkey: a global hotkey that shows Rex from any app, or hides it when
// it's in front (and starts it when it isn't running).
//
//   rex-hotkey [KEYS...]  each KEYS like ctrl+grave (the default: ctrl and the ~ key)
//   rex-hotkey --toggle   show or hide Rex once, and exit
//
// REX_HOTKEY_DEBUG=1 logs each press to stderr.
//
// It registers the key with Carbon's RegisterEventHotKey, which needs no
// Accessibility permission. Installed by dev-terminal-tools (rex-hotkey),
// which builds it with swiftc and runs it from a LaunchAgent.

import AppKit
import Carbon.HIToolbox

let bundleID = ProcessInfo.processInfo.environment["REX_HOTKEY_APP"] ?? "com.superlogical.rex"
let arguments = Array(CommandLine.arguments.dropFirst())

let modifierNames: [String: Int] = [
  "ctrl": controlKey, "control": controlKey, "shift": shiftKey,
  "alt": optionKey, "opt": optionKey, "option": optionKey, "cmd": cmdKey, "command": cmdKey,
]
let keyNames: [String: Int] = [
  "grave": kVK_ANSI_Grave, "`": kVK_ANSI_Grave, "space": kVK_Space, "escape": kVK_Escape,
  "tab": kVK_Tab, "return": kVK_Return, "f1": kVK_F1, "f2": kVK_F2, "f3": kVK_F3, "f4": kVK_F4,
  "f5": kVK_F5, "f6": kVK_F6, "f7": kVK_F7, "f8": kVK_F8, "f9": kVK_F9, "f10": kVK_F10,
  "f11": kVK_F11, "f12": kVK_F12,
  "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E,
  "f": kVK_ANSI_F, "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J,
  "k": kVK_ANSI_K, "l": kVK_ANSI_L, "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O,
  "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R, "s": kVK_ANSI_S, "t": kVK_ANSI_T,
  "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X, "y": kVK_ANSI_Y,
  "z": kVK_ANSI_Z,
]

func fail(_ message: String) -> Never {
  FileHandle.standardError.write("rex-hotkey: \(message)\n".data(using: .utf8)!)
  exit(1)
}

func parse(_ spec: String) -> (key: Int, modifiers: Int) {
  var modifiers = 0
  var key = -1
  for part in spec.lowercased().split(separator: "+").map(String.init) {
    if let m = modifierNames[part] { modifiers |= m }
    else if let k = keyNames[part] { key = k }
    else { fail("unknown key \"\(part)\" in \(spec)") }
  }
  if key < 0 { fail("no key in \(spec)") }
  return (key, modifiers)
}

let verbose = ProcessInfo.processInfo.environment["REX_HOTKEY_DEBUG"] != nil
func log(_ message: String) {
  if verbose { FileHandle.standardError.write("rex-hotkey: \(message)\n".data(using: .utf8)!) }
}

func toggle() {
  let workspace = NSWorkspace.shared
  let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
  log("pressed; running=\(app != nil) active=\(app?.isActive ?? false)")
  if let app = app, app.isActive { app.hide(); return }
  // A background helper can't activate another app directly on recent macOS;
  // opening it through Launch Services brings it to the front (or starts it).
  guard let url = workspace.urlForApplication(withBundleIdentifier: bundleID) else { log("app not found"); return }
  let configuration = NSWorkspace.OpenConfiguration()
  configuration.activates = true
  workspace.openApplication(at: url, configuration: configuration) { _, error in
    if let error = error { log("open failed: \(error)") }
  }
}

if arguments.first == "--toggle" { toggle(); RunLoop.main.run(until: Date().addingTimeInterval(1)); exit(0) }

let specs = arguments.isEmpty ? ["ctrl+grave"] : arguments
var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
  var id = EventHotKeyID()
  GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
  log("key \(id.id <= specs.count ? specs[Int(id.id) - 1] : "?")")
  toggle()
  return noErr
}, 1, &eventType, nil, nil)

var hotKeys: [EventHotKeyRef?] = []
for (index, spec) in specs.enumerated() {
  let (key, modifiers) = parse(spec)
  var ref: EventHotKeyRef?
  let hotKeyID = EventHotKeyID(signature: OSType(0x5245_5848), id: UInt32(index + 1))  // "REXH"
  let status = RegisterEventHotKey(UInt32(key), UInt32(modifiers), hotKeyID, GetApplicationEventTarget(), 0, &ref)
  if status != noErr { fail("couldn't register \(spec) (error \(status)); another app may be using it") }
  hotKeys.append(ref)
  log("listening for \(spec)")
}

let application = NSApplication.shared
application.setActivationPolicy(.prohibited)  // no Dock icon, no menu bar
application.run()
