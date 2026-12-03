pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme/"

// Logging out (`qs ipc call session logout`, which the `hyprland` module binds to its logout
// keys).
//
// Every window is asked to close first, with the desktop still in view, because an app may
// answer with a question of its own (save changes?). If a window the logout didn't ask to close
// turns up meanwhile, or one is still open after `closeLimit`, the logout is called off and
// the desktop stays as it is, the question on it. Only once every window has gone do the
// screens fade to black (modules/shade/Shade.qml draws `darkness`). Behind the black, the
// programs Hyprland started itself (the daemons it runs at login) are asked to quit, since
// nothing else ends them with the session, and then Hyprland exits.
//
// The `hyprland` module puts Hyprland in an empty `logout` submap before calling this, so no
// other keybind fires while it runs, and turns animations off while it's in it. Calling the
// logout off leaves the submap.
Singleton {
  id: root

  // Waiting for the windows to close.
  property bool closing: false

  // Every window has closed: fading out and ending the session.
  property bool leaving: false

  // 0 is the desktop as normal, 1 is black.
  property real darkness: 0

  readonly property int closeLimit: 6000       // ms the windows get to close
  readonly property int pollInterval: 150      // ms between looks at the window list
  readonly property int fadeDuration: 400      // ms to black
  readonly property int exitLimit: 5000        // ms after asking Hyprland to exit, then give up

  // Addresses of the windows open when the logout began; null before the first look.
  property var asked: null

  // Hyprland's process id, for the programs it started.
  property int hyprlandPid: 0

  // Starts a logout: "started", "running" if one already is, or "locked" (nothing happens
  // while the session is locked).
  function logout(): string {
    if (closing || leaving)
      return "running";
    if (Lock.locked) {
      Hyprland.dispatch('hl.dsp.submap("reset")');
      return "locked";
    }
    closing = true;
    asked = null;
    instancesQuery.running = true;
    clientsQuery.running = true;
    closeTimeout.restart();
    return "started";
  }

  // Calls the logout off, leaving whatever is open where it is.
  function cancel(reason: string): void {
    console.info(`Session: logout called off: ${reason}`);
    closing = false;
    leaving = false;
    asked = null;
    closeTimeout.stop();
    poll.stop();
    exitTimeout.stop();
    darken.stop();
    darkness = 0;
    Hyprland.dispatch('hl.dsp.submap("reset")');
  }

  function windowsSeen(clients: var): void {
    if (!closing)
      return;
    const addresses = clients.map(client => client.address);
    if (asked === null) {
      asked = addresses;
      for (const address of addresses)
        Hyprland.dispatch(`hl.dsp.window.close({ window = "address:${address}" })`);
    } else {
      const opened = clients.filter(client => !asked.includes(client.address));
      if (opened.length > 0) {
        cancel(`${opened[0].class} opened a window`);
        return;
      }
    }
    if (addresses.length === 0) {
      closing = false;
      closeTimeout.stop();
      leaving = true;
      darken.restart();
    } else {
      poll.restart();
    }
  }

  NumberAnimation {
    id: darken

    target: root
    property: "darkness"
    to: 1
    duration: Theme.dur(root.fadeDuration)
    easing.type: Easing.InOutQuad
    onFinished: ending.running = true
  }

  Timer {
    id: poll

    interval: root.pollInterval
    onTriggered: clientsQuery.running = true
  }

  Timer {
    id: closeTimeout

    interval: root.closeLimit
    onTriggered: root.cancel("windows still open")
  }

  // Hyprland didn't exit; bring the desktop back rather than leave it black.
  Timer {
    id: exitTimeout

    interval: root.exitLimit
    onTriggered: root.cancel("Hyprland didn't exit")
  }

  Process {
    id: clientsQuery

    command: ["hyprctl", "-j", "clients"]

    stdout: StdioCollector {
      onStreamFinished: {
        try {
          root.windowsSeen(JSON.parse(text));
        } catch (error) {
          root.cancel(`couldn't read the window list: ${error}`);
        }
      }
    }
  }

  Process {
    id: instancesQuery

    command: ["hyprctl", "-j", "instances"]

    // A list of {"instance": signature, "pid": ...}, one per running Hyprland.
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const signature = Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE");
          const instance = JSON.parse(text).find(entry => entry.instance === signature);
          root.hyprlandPid = instance ? instance.pid : 0;
        } catch (error) {
          root.hyprlandPid = 0;
        }
      }
    }
  }

  // Asks the programs Hyprland started to quit (SIGTERM; never Xwayland, nor this shell if
  // Hyprland started it directly) and waits up to 3 s for them, then exits Hyprland.
  Process {
    id: ending

    command: ["sh", "-c", `
      [ "$1" -gt 0 ] 2>/dev/null || exit 0
      started=
      for pid in $(pgrep -P "$1"); do
        [ "$pid" = "$PPID" ] && continue
        [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = Xwayland ] && continue
        kill -TERM "$pid" 2>/dev/null && started="$started $pid"
      done
      for _ in $(seq 30); do
        alive=
        for pid in $started; do kill -0 "$pid" 2>/dev/null && alive=1; done
        [ -z "$alive" ] && exit 0
        sleep 0.1
      done
    `, "sh", String(root.hyprlandPid)]

    onExited: {
      Hyprland.dispatch("hl.dsp.exit()");
      exitTimeout.restart();
    }
  }

  // `qs ipc call session <function>`
  IpcHandler {
    target: "session"

    // Prints "started", "running" or "locked"; see Session.logout().
    function logout(): string {
      return root.logout();
    }
  }
}
