pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pam

// The lock screen's state and its password check.
//
// `lock()` locks the session at once. Only a password PAM accepts unlocks it: every other
// outcome (a wrong password, an error, PAM not starting) leaves it locked. The password is
// handed to PAM and dropped; it's never stored or logged.
//
// PAM reads the `lock` file in this shell's `pam` folder, not the system's login stack, so
// wrong passwords here never trip pam_faillock (see that file).
//
// `loginctl lock-session` locks it too (services/Logind.qml); `loginctl unlock-session` does
// not unlock it.
//
// `preview()` shows the same screen in an ordinary window on the focused screen, without
// locking anything, for working on its look. Escape closes it.
Singleton {
  id: root

  readonly property int leaveDuration: 320     // ms the screen takes to fade on unlock

  // Kept across a reload of the shell's config, so a reload can't unlock the session.
  property alias locked: kept.locked

  property bool previewing: false

  // The compositor has confirmed the lock: only the lock screen is showing. Set by
  // modules/lock/LockScreen.qml.
  property bool secure: false
  property string previewScreen: ""            // connector name of the preview's screen

  // A password is with PAM.
  readonly property bool checking: pam.active

  // Set once the password is accepted, while the screen fades away.
  property bool leaving: false

  // Why the last try failed, for the screen to show. Empty when there's nothing to say.
  property string error: ""

  // Emitted for a wrong password, so the field can wobble.
  signal rejected()

  // The wallpaper on each screen (connector name → image path), read when the screen locks.
  property var wallpapers: ({})

  // Held only until PAM asks for it.
  property string pending: ""

  function lock(): void {
    if (locked)
      return;
    reset();
    locked = true;
    wallpaperQuery.running = true;
  }

  function preview(): void {
    if (locked || previewing)
      return;
    reset();
    previewScreen = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
    previewing = true;
    wallpaperQuery.running = true;
  }

  function endPreview(): void {
    if (!previewing)
      return;
    pam.abort();
    previewing = false;
  }

  function submit(password: string): void {
    if ((!locked && !previewing) || leaving || checking || password === "")
      return;
    error = "";
    pending = password;
    if (!pam.start()) {
      pending = "";
      error = "Couldn't check the password";
      rejected();
    }
  }

  function reset(): void {
    leaving = false;
    error = "";
    pending = "";
  }

  // Power actions offered on the lock screen. systemd's polkit rules let the active local
  // session do these without a password.
  function suspend(): void {
    Sleep.suspend();
  }

  function reboot(): void {
    Quickshell.execDetached(["systemctl", "reboot"]);
  }

  function powerOff(): void {
    Quickshell.execDetached(["systemctl", "poweroff"]);
  }

  PamContext {
    id: pam

    configDirectory: Quickshell.shellPath("pam")
    config: "lock"

    // pam_unix asks once, for the password. Anything else it asks is left unanswered,
    // which fails the check.
    onResponseRequiredChanged: {
      if (!responseRequired)
        return;
      if (root.pending === "") {
        abort();
        return;
      }
      respond(root.pending);
      root.pending = "";
    }

    onCompleted: result => {
      root.pending = "";
      if (result === PamResult.Success) {
        root.leaving = true;
        leave.restart();
        return;
      }
      root.error = result === PamResult.Failed ? "Wrong password" : "Couldn't check the password";
      root.rejected();
    }

    onError: () => {
      root.pending = "";
      root.error = "Couldn't check the password";
      root.rejected();
    }
  }

  // The one place the lock is let go, and only ever started by an accepted password.
  Timer {
    id: leave
    interval: root.leaveDuration
    onTriggered: {
      root.locked = false;
      root.previewing = false;
      root.leaving = false;
    }
  }

  Connections {
    target: Logind

    function onLockRequested(): void {
      root.lock();
    }
  }

  PersistentProperties {
    id: kept
    reloadableId: "lock"

    property bool locked: false
  }

  // Answers one line per screen: ": DP-1: 2560x1440, scale: 1, currently displaying: image: /path".
  Process {
    id: wallpaperQuery

    command: ["awww", "query"]

    stdout: StdioCollector {
      onStreamFinished: {
        const wallpapers = {};
        for (const line of text.split("\n")) {
          const match = line.match(/^:?\s*([^:\s]+):.*image:\s*(.+)$/);
          if (match)
            wallpapers[match[1]] = match[2].trim();
        }
        root.wallpapers = wallpapers;
      }
    }
  }

  // `qs ipc call lock <function>`
  IpcHandler {
    target: "lock"

    function lock(): void {
      root.lock();
    }

    // Shows the lock screen without locking. Escape, or calling this again, closes it.
    function preview(): void {
      if (root.previewing)
        root.endPreview();
      else
        root.preview();
    }
  }
}
