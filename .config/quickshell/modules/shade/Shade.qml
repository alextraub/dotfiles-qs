import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../components/"
import "../../services/"

// A black layer over the desktop on every screen, for the sleep fade (Sleep.darkness), the
// logout fade (Session.darkness) and the idle dim (Idle.dim), whichever is darkest. The list of screens is empty when neither is
// showing, so the layers come and go with them. The `hyprland` module turns off Hyprland's
// animation for these layers (namespace quickshell:shade), which would otherwise slide them
// in as a wipe.
//
// During a sleep (Sleep.covering) or a logout's fade (Session.leaving) the layers also take the
// pointer and show no cursor over the black. Each one tells Sleep when its screen is drawing
// again after a wake.
Variants {
  model: Sleep.falling || Sleep.previewing || Sleep.darkness > 0 || Session.darkness > 0
    || Session.leaving || Idle.dim > 0
    ? Quickshell.screens : []

  // The linter flags PanelWindow as not creatable; see the note in Bar.qml.
  PanelWindow { // qmllint disable uncreatable-type
    id: window

    required property ShellScreen modelData

    screen: modelData
    color: "transparent"
    WlrLayershell.namespace: "quickshell:shade"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }

    readonly property bool covering: Sleep.covering || Session.leaving

    // Clicks go through to whatever is underneath, except during a sleep or a logout.
    mask: Region {
      item: window.covering ? pointerBlocker : null
    }

    Rectangle {
      anchors.fill: parent
      color: "black"
      opacity: Math.max(Sleep.darkness, Session.darkness, Idle.dim)
    }

    MouseArea {
      id: pointerBlocker

      anchors.fill: parent
      enabled: window.covering
      hoverEnabled: true
      cursorShape: Qt.BlankCursor
    }

    // Under the lock screen this layer isn't shown; the lock screen's own WakeWatch reports.
    WakeWatch {
      screenName: window.modelData.name
      watching: !Lock.locked
    }
  }
}
