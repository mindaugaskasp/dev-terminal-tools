// rex-hotkey: a global hotkey that shows Rex from any app, or hides it when
// it's in front (and starts it when it isn't running).
//
//   rex-hotkey [KEYS]     KEYS like ctrl+shift+grave (the default: ctrl+~)
//
// It registers the key with Carbon's RegisterEventHotKey, which needs no
// Accessibility permission. Installed by dev-terminal-tools (rex-hotkey),
// which builds it with swiftc and runs it from a LaunchAgent.

import AppKit
import Carbon.HIToolbox

let bundleID = ProcessInfo.processInfo.environment["REX_HOTKEY_APP"] ?? "com.superlogical.rex"
let spec = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "ctrl+shift+grave"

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

var modifiers = 0
var keyCode = -1
for part in spec.lowercased().split(separator: "+").map(String.init) {
  if let m = modifierNames[part] { modifiers |= m }
  else if let k = keyNames[part] { keyCode = k }
  else { fail("unknown key \"\(part)\" in \(spec)") }
}
if keyCode < 0 { fail("no key in \(spec)") }

func toggle() {
  let workspace = NSWorkspace.shared
  if let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
    if app.isActive { app.hide() } else { app.unhide(); app.activate() }
  } else if let url = workspace.urlForApplication(withBundleIdentifier: bundleID) {
    workspace.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
  }
}

var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in toggle(); return noErr }, 1, &eventType, nil, nil)

var hotKey: EventHotKeyRef?
let hotKeyID = EventHotKeyID(signature: OSType(0x5245_5848), id: 1)  // "REXH"
let status = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hotKeyID, GetApplicationEventTarget(), 0, &hotKey)
if status != noErr { fail("couldn't register \(spec) (error \(status)); another app may be using it") }

let application = NSApplication.shared
application.setActivationPolicy(.prohibited)  // no Dock icon, no menu bar
application.run()
