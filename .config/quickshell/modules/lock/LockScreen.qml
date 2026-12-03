import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../components/"
import "../../services/"

// The session lock, and the preview of it. Both draw LockContent.
//
// While Lock.locked is set, the compositor shows only the lock's surfaces and sends them all
// input: one surface per screen. The surfaces are black underneath, so the screen is covered
// from the first frame even before the content has faded in, or if it fails to draw.
//
// The preview is an ordinary full-screen layer on one screen. It takes the keyboard while
// it's up, but locks nothing.
Scope {
  WlSessionLock {
    id: sessionLock

    locked: Lock.locked
    onSecureChanged: Lock.secure = sessionLock.secure

    surface: WlSessionLockSurface {
      id: lockSurface

      color: "black"

      // The linter can't see `name`: Quickshell's type info gives the surface's screen a
      // type without the properties the screen has at runtime. The directive silences that
      // line.
      LockContent {
        anchors.fill: parent
        screenName: lockSurface.screen?.name ?? "" // qmllint disable missing-property redundant-optional-chaining
      }

      // The sleep fade and the idle dim, which the lock hides on the desktop.
      Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: Math.max(Sleep.darkness, Idle.dim)
      }

      WakeWatch {
        screenName: lockSurface.screen?.name ?? "" // qmllint disable missing-property redundant-optional-chaining
      }
    }
  }

  LazyLoader {
    active: Lock.previewing

    // The linter flags PanelWindow as not creatable; see the note in Bar.qml.
    PanelWindow { // qmllint disable uncreatable-type
      screen: Quickshell.screens.find(screen => screen.name === Lock.previewScreen) ?? null
      color: "black"
      WlrLayershell.namespace: "quickshell:lock-preview"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      exclusionMode: ExclusionMode.Ignore

      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      LockContent {
        anchors.fill: parent
        screenName: Lock.previewScreen
        preview: true
      }
    }
  }
}
