import QtQuick
import "../theme/"

// A round button holding one icon. A quiet plate shows on hover, it dips a little while
// pressed, and it dims when disabled.
Item {
  id: root

  property alias name: glyph.name
  property alias filled: glyph.filled
  property real size: 28                       // the plate, and the hit area
  property real iconSize: Theme.iconSize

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
  }
}
