pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The running Hyprland instance, as the shell needs it: config options the shell lays itself
// out around, the keyboard's lock state, and the actions it sends. Options are read at startup and again whenever
// Hyprland reloads its config, so editing the Hyprland config is enough.
Singleton {
  id: root

  // ── options ─────────────────────────────────────────────────────────────────────────────

  // general:gaps_out, top side.
  property int gapsOutTop: 0

  Process {
    id: gapsOutQuery

    command: ["hyprctl", "-j", "getoption", "general:gaps_out"]
    running: true

    // Reply looks like {"option": "general:gaps_out", "css": "10 10 10 10", "set": true}
    // (CSS order: top right bottom left).
    stdout: StdioCollector {
      onStreamFinished: {
        const option = JSON.parse(text);
        root.gapsOutTop = parseInt(option.css.split(" ")[0]) || 0;
      }
    }
  }

  Connections {
    target: Hyprland

    function onRawEvent(event: HyprlandEvent) {
      if (event.name === "configreloaded")
        gapsOutQuery.running = true;
    }
  }

  // ── keyboard ────────────────────────────────────────────────────────────────────────────

  // Whether Caps Lock is on, as of the last refreshCapsLock(). Hyprland sends no event when
  // it changes, so views that show it ask: when they appear, and after a Caps Lock press.
  property bool capsLock: false

  function refreshCapsLock() {
    devicesQuery.running = true;
  }

  Process {
    id: devicesQuery

    command: ["hyprctl", "-j", "devices"]

    // Reply has {"keyboards": [{"name": ..., "capsLock": true, "main": true}, ...]}; the
    // main keyboard is the one typing goes through.
    stdout: StdioCollector {
      onStreamFinished: {
        const keyboards = JSON.parse(text).keyboards ?? [];
        root.capsLock = keyboards.find(keyboard => keyboard.main)?.capsLock ?? false;
      }
    }
  }

  // ── actions ─────────────────────────────────────────────────────────────────────────────

  // Uses the Lua-config dispatch syntax; HyprlandWorkspace.activate() sends the old
  // `workspace N` form, which a Lua-configured Hyprland rejects.
  function focusWorkspace(id: int) {
    Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`);
  }
}
