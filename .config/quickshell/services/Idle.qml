pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../theme/"

// What happens as the session sits idle: the screens dim, then the displays turn off, then
// the session locks. Any input undoes the dim and turns the displays back on; the lock stays
// until the password is given.
//
// Apps that ask the compositor not to idle (a video playing, a game) hold all three off.
// Requests over the older D-Bus ScreenSaver API and `systemd-inhibit --what=idle` are not
// heard.
//
// `dim` is how dark the screens are, from 0 to dimLevel. modules/shade/Shade.qml draws it
// over the desktop and modules/lock/LockScreen.qml over the lock screen.
Singleton {
  id: root

  readonly property int dimAfter: 4 * 60       // seconds idle
  readonly property int offAfter: 5 * 60
  readonly property int lockAfter: 8 * 60

  readonly property real dimLevel: 0.6
  readonly property int dimDuration: 3000      // ms to dim, slow so it reads as a warning
  readonly property int undimDuration: 200     // ms back on any input

  property real dim: 0

  IdleMonitor {
    respectInhibitors: true
    timeout: root.dimAfter

    onIsIdleChanged: {
      if (isIdle) {
        undim.stop();
        dimDown.restart();
      } else {
        dimDown.stop();
        undim.restart();
      }
    }
  }

  IdleMonitor {
    respectInhibitors: true
    timeout: root.offAfter

    onIsIdleChanged: Hyprland.dispatch(`hl.dsp.dpms({ action = "${isIdle ? "disable" : "enable"}" })`)
  }

  IdleMonitor {
    respectInhibitors: true
    timeout: root.lockAfter

    onIsIdleChanged: {
      if (isIdle)
        Lock.lock();
    }
  }

  NumberAnimation {
    id: dimDown

    target: root
    property: "dim"
    to: root.dimLevel
    duration: Theme.dur(root.dimDuration)
    easing.type: Easing.InOutSine
  }

  NumberAnimation {
    id: undim

    target: root
    property: "dim"
    to: 0
    duration: Theme.dur(root.undimDuration)
    easing.type: Easing.OutCubic
  }
}
