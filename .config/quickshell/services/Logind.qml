pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The logind signals the shell acts on: sleep coming and going, and requests to lock this
// session (`loginctl lock-session`, or anything else that asks logind to lock it).
//
// Requests to unlock (`loginctl unlock-session`) are ignored on purpose: only the password
// at the lock screen unlocks it.
Singleton {
  id: root

  // The machine is about to sleep (true) or has just woken (false).
  signal prepareForSleep(bool sleeping)

  // Something asked logind to lock this session.
  signal lockRequested()

  // This session's object path, e.g. /org/freedesktop/login1/session/_38. Empty until known.
  property string sessionPath: ""

  // Answers with this session's path: o "/org/freedesktop/login1/session/_38".
  Process {
    command: ["sh", "-c", 'if [ -n "$XDG_SESSION_ID" ]; then set -- GetSession s "$XDG_SESSION_ID"; '
      + 'else set -- GetSessionByPID u "$PPID"; fi; '
      + 'busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager "$@"']
    running: true

    stdout: StdioCollector {
      onStreamFinished: root.sessionPath = text.split('"')[1] ?? ""
    }
  }

  // Prints a line for every signal logind sends, such as
  //   /org/freedesktop/login1: org.freedesktop.login1.Manager.PrepareForSleep (true,)
  //   /org/freedesktop/login1/session/_38: org.freedesktop.login1.Session.Lock ()
  // Run directly, not from a shell, so that stopping it (a reload) stops gdbus itself. Should
  // the shell die, gdbus ends at the next signal, when it finds no one reading.
  Process {
    id: watcher

    command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]
    running: true

    stdout: SplitParser {
      onRead: line => {
        if (line.includes(".Manager.PrepareForSleep ")) {
          root.prepareForSleep(line.includes("(true"));
        } else if (line.includes(".Session.Lock ") && root.sessionPath !== ""
            && line.startsWith(root.sessionPath + ":")) {
          root.lockRequested();
        }
      }
    }

    onExited: rewatch.restart()
  }

  Timer {
    id: rewatch

    interval: 2000
    onTriggered: watcher.running = true
  }
}
