import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import "../../components/"
import "../../services/"
import "../../theme/"

// One screen's Hyprland workspaces, each a small accent pill (a dot in the open card). The
// active one is longer, a bit bigger, and glows. Only the accent's strength tells them
// apart: full for active, 42% for workspaces with windows, 16% for empty ones. Click one to
// switch to it, or scroll to move along.
Item {
  id: root

  required property ShellScreen screen

  // The open card's look: round dots, larger and further apart.
  property bool open: false

  readonly property real capsuleWidth: open ? Theme.capsuleOpenWidth : Theme.capsuleWidth
  readonly property real capsuleHeight: open ? Theme.capsuleOpenHeight : Theme.capsuleHeight
  readonly property real capsuleGap: open ? Theme.capsuleOpenGap : Theme.capsuleGap

  readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)

  // This monitor's regular workspaces, sorted by id. Special workspaces have negative ids
  // and are shown and hidden rather than switched to, so they get no capsule.
  readonly property list<HyprlandWorkspace> workspaces: Hyprland.workspaces.values
    .filter(ws => ws.id > 0 && ws.monitor === monitor)
    .sort((a, b) => a.id - b.id)

  readonly property int activeIndex: workspaces.findIndex(ws => ws.active)

  // The row's width in each look. It never changes as the active one moves: one capsule is
  // always wider.
  readonly property real restWidth: rowWidth(Theme.capsuleWidth, Theme.capsuleGap)
  readonly property real openWidth: rowWidth(Theme.capsuleOpenWidth, Theme.capsuleOpenGap)

  implicitWidth: open ? openWidth : restWidth
  implicitHeight: capsuleHeight

  function rowWidth(capsule: real, gap: real): real {
    const n = workspaces.length;
    return n > 0 ? n * capsule + (n - 1) * gap + Theme.capsuleActiveExtraWidth : 0;
  }

  // Move one workspace left (-1) or right (+1), stopping at the ends.
  function step(direction: int) {
    const next = Math.max(0, Math.min(workspaces.length - 1, activeIndex + direction));
    if (next !== activeIndex)
      HyprlandInstance.focusWorkspace(workspaces[next].id);
  }

  // While the pointer is on any capsule, a faint backing appears behind the whole row so it
  // looks like a single control.
  Rectangle {
    anchors.centerIn: parent
    width: parent.width + 12
    height: parent.height + 8
    radius: height / 2
    color: hover.hovered ? Theme.fillLow : "transparent"

    Behavior on color {
      ColorAnimation { duration: Theme.dur(Theme.dFast) }
    }
  }

  HoverHandler {
    id: hover
    margin: 4
  }

  WheelHandler {
    id: wheel

    // A workspace per wheel notch, then a short pause so one quick scroll can't run the
    // length of the row.
    property bool coolingDown: false

    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: event => {
      const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
      if (coolingDown || delta === 0)
        return;
      root.step(delta < 0 ? 1 : -1);
      coolingDown = true;
      cooldown.restart();
    }
  }

  Timer {
    id: cooldown
    interval: 140
    onTriggered: wheel.coolingDown = false
  }

  Repeater {
    // ScriptModel compares each new list with the previous one and only adds or removes what
    // changed, so a capsule exists exactly as long as its workspace and the others keep
    // their state and animations. Giving the Repeater the array directly would recreate
    // every capsule each time the list changes.
    model: ScriptModel {
      values: [...root.workspaces]               // takes a JS array, not a typed list
    }

    delegate: Rectangle {
      id: capsule

      required property HyprlandWorkspace modelData
      required property int index

      // The row this capsule sits in (a Repeater parents its delegates to its own parent),
      // for the current size. Null for a moment while the capsule is being created.
      readonly property Workspaces row: parent as Workspaces

      readonly property bool occupied: modelData.toplevels.values.length > 0

      // The active workspace on this capsule's monitor. Capsules are in id order, so the
      // ones after the active capsule are exactly those with a higher id.
      readonly property HyprlandWorkspace activeOnMonitor: modelData.monitor?.activeWorkspace ?? null

      // 0 → 1 as this capsule becomes active, and as the active one moves to its left.
      // Both animate with SpringMotion, so the long pill passes from one capsule to the next
      // without a jump.
      property real grow: modelData.active ? 1 : 0
      property real pushed: activeOnMonitor !== null && modelData.id > activeOnMonitor.id ? 1 : 0

      Behavior on grow {
        SpringMotion {}
      }
      Behavior on pushed {
        SpringMotion {}
      }

      x: index * ((row?.capsuleWidth ?? 0) + (row?.capsuleGap ?? 0)) + Theme.capsuleActiveExtraWidth * pushed
      anchors.verticalCenter: parent.verticalCenter
      width: (row?.capsuleWidth ?? 0) + Theme.capsuleActiveExtraWidth * grow
      height: row?.capsuleHeight ?? 0
      radius: height / 2
      antialiasing: true

      color: modelData.active ? Theme.accent
           : occupied ? Theme.alpha(Theme.accent, 0.42)
           : Theme.alpha(Theme.accent, 0.16)

      Behavior on color {
        ColorAnimation { duration: Theme.dur(Theme.dFast) }
      }

      scale: modelData.active ? Theme.capsuleActiveScale : mouse.containsMouse ? 1.1 : 1

      Behavior on scale {
        SpringMotion {}
      }

      // Fade in when the workspace appears.
      opacity: 0
      Component.onCompleted: opacity = 1

      Behavior on opacity {
        FadeMotion {}
      }

      // The active capsule's glow: the same pill, blurred, underneath it.
      layer.enabled: modelData.active
      layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: Theme.alpha(Theme.accent, 0.85)
        shadowBlur: 1.0
        shadowOpacity: 0.9
        shadowVerticalOffset: 0
        blurMax: 14
        autoPaddingEnabled: true
      }

      MouseArea {
        id: mouse

        anchors.fill: parent
        anchors.margins: -4                 // capsules are tiny; give them a fair target
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: HyprlandInstance.focusWorkspace(capsule.modelData.id)
      }
    }
  }
}
