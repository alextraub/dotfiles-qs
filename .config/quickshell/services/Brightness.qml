pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Monitor brightness over DDC/CI, through ddcutil. Monitors are found by `ddcutil detect`
// at startup and whenever screens change, then each one's brightness is read once.
//
// A ddcutil call takes around 300ms, far slower than key repeat. So instead of a backlog,
// each monitor holds at most one pending write, which sends the newest level once the
// previous write is done. With a key held down the level moves at repeat speed, the monitor
// catches up as fast as DDC allows, and it always ends on the final value.
//
// Changes made with the monitor's own buttons aren't seen until the next detect.
//
//   qs ipc call brightness adjust 10    brighten the focused screen by 10%
//   qs ipc call brightness adjust -10   dim it
//   qs ipc call brightness set 50       set it to 50%
Singleton {
  id: root

  // Screen name (DRM connector, e.g. "DP-1") -> { bus, max, level } for every monitor that
  // answers DDC/CI. `level` is 0–1. Replaced, never mutated, so bindings see each change.
  property var displays: ({})

  // A user change: the screen and its new level. Not emitted for detection or reads.
  signal adjusted(string screen, real level)

  function adjust(screen: string, delta: real) {
    const display = displays[screen];
    if (display)
      setLevel(screen, display.level + delta);
  }

  function setLevel(screen: string, level: real) {
    const display = displays[screen];
    if (!display)
      return;
    const clamped = Math.max(0, Math.min(1, Math.round(level * 100) / 100));
    // At either end, a press still shows the OSD but sends nothing.
    if (clamped !== display.level) {
      displays = Object.assign({}, displays, { [screen]: Object.assign({}, display, { level: clamped }) });
      if (!writeQueue.includes(screen))
        writeQueue.push(screen);
      writeNext();
    }
    adjusted(screen, clamped);
  }

  function focusedScreen(): string {
    return Hyprland.focusedMonitor?.name ?? "";
  }

  IpcHandler {
    target: "brightness"

    // Change the focused screen's brightness by `percent` (negative to dim).
    function adjust(percent: int): void {
      root.adjust(root.focusedScreen(), percent / 100);
    }

    // Set the focused screen's brightness to `percent`.
    function set(percent: int): void {
      root.setLevel(root.focusedScreen(), percent / 100);
    }
  }

  // ── detect ──────────────────────────────────────────────────────────────────────────────

  Component.onCompleted: detector.running = true

  // A plugged-in monitor's bus takes a moment to come up, and screens change in bursts.
  Timer {
    id: redetect
    interval: 1000
    onTriggered: detector.running = true
  }

  Connections {
    target: Quickshell

    function onScreensChanged() {
      redetect.restart();
    }
  }

  Process {
    id: detector

    command: ["ddcutil", "detect", "--terse"]
    stdout: StdioCollector {
      onStreamFinished: root.readAll(root.parseDetect(text))
    }
  }

  // `ddcutil detect --terse` lists each working monitor as a "Display N" block with its bus
  // ("I2C bus: /dev/i2c-3") and connector ("DRM connector: card1-DP-1"). Monitors without
  // DDC/CI are listed as "Invalid display" and skipped.
  function parseDetect(text: string): var {
    const found = [];
    for (const block of text.split(/\n\s*\n/)) {
      if (!block.trim().startsWith("Display"))
        continue;
      const bus = block.match(/I2C bus:\s*\/dev\/i2c-(\d+)/);
      const connector = block.match(/DRM connector:\s*card\d+-(\S+)/);
      if (bus && connector)
        found.push({ screen: connector[1], bus: Number(bus[1]) });
    }
    return found;
  }

  // ── read ────────────────────────────────────────────────────────────────────────────────

  property var readQueue: []                   // { screen, bus } still to read
  property var detected: ({})                  // the displays being rebuilt by this detect

  function readAll(found: var) {
    detected = {};
    readQueue = found;
    readNext();
  }

  function readNext() {
    if (reader.running)
      return;
    if (readQueue.length === 0) {
      displays = detected;
      return;
    }
    reader.target = readQueue.shift();
    reader.command = ["ddcutil", "--bus", String(reader.target.bus), "--brief", "getvcp", "10"];
    reader.running = true;
  }

  Process {
    id: reader

    property var target: null

    // Brief output is "VCP 10 C <current> <max>". The next read starts from here rather than
    // from onExited, so `target` can't change before this output is used.
    stdout: StdioCollector {
      onStreamFinished: {
        const values = text.match(/VCP 10 C (\d+) (\d+)/);
        if (values && Number(values[2]) > 0)
          root.detected[reader.target.screen] = {
            bus: reader.target.bus,
            max: Number(values[2]),
            level: Number(values[1]) / Number(values[2])
          };
        root.readNext();
      }
    }
  }

  // ── write ───────────────────────────────────────────────────────────────────────────────

  property var writeQueue: []                  // screens whose level hasn't been sent yet

  function writeNext() {
    if (writer.running || writeQueue.length === 0)
      return;
    const display = displays[writeQueue.shift()];
    if (!display)
      return writeNext();
    // --noverify skips reading the value back, about 50ms per write.
    writer.command = ["ddcutil", "--bus", String(display.bus), "--noverify",
                      "setvcp", "10", String(Math.round(display.level * display.max))];
    writer.running = true;
  }

  Process {
    id: writer
    onExited: root.writeNext()
  }
}
