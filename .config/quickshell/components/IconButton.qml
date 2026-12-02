import QtQuick
import "../theme/"

// A round button holding one icon. A quiet plate shows on hover, it dips a little while
// pressed, and it dims when disabled.
//
// With `tooltip` set, resting the pointer on it brings up that label underneath. The label
// is centered under the button; `tooltipAlign` set to Qt.AlignRight lines its right edge up
// with the button's instead, for a button against the right edge of something that clips.
Item {
  id: root

  property alias name: glyph.name
  property alias filled: glyph.filled
  property alias color: glyph.color
  property real size: 28                       // the plate, and the hit area
  property real iconSize: Theme.iconSize
  property string tooltip: ""
  property int tooltipAlign: Qt.AlignHCenter

  readonly property int tooltipDelay: 450      // ms of resting before the label shows
  property bool tooltipUp: false

  signal clicked()

  implicitWidth: size
  implicitHeight: size
  opacity: enabled ? 1 : 0.35
  scale: mouse.pressed ? 0.9 : 1

  Behavior on opacity {
    FadeMotion {}
  }
  Behavior on scale {
    SpringMotion {}
  }

  Rectangle {
    anchors.fill: parent
    radius: width / 2
    color: mouse.containsMouse ? Theme.fillHigh : "transparent"

    Behavior on color {
      ColorAnimation { duration: Theme.dur(Theme.dFast) }
    }
  }

  Icon {
    id: glyph

    anchors.centerIn: parent
    size: root.iconSize
  }

  MouseArea {
    id: mouse

    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
    onContainsMouseChanged: {
      if (!containsMouse)
        root.tooltipUp = false;
    }
  }

  // Waits for the pointer to settle, so passing over the button doesn't flash the label.
  Timer {
    id: settle
    interval: root.tooltipDelay
    running: mouse.containsMouse && root.tooltip !== ""
    onTriggered: root.tooltipUp = true
  }

  Tooltip {
    x: root.tooltipAlign === Qt.AlignRight ? root.width - width : Math.round((root.width - width) / 2)
    y: root.height + Theme.s1
    text: root.tooltip
    shown: root.tooltipUp && !mouse.pressed
  }
}
