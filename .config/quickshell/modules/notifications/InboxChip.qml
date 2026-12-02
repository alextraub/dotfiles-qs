import QtQuick
import "../../components/"
import "../../services/"
import "../../theme/"

// The way into the inbox from the open card: a bell and how many notifications are unread,
// or a moon while do not disturb is on. A plate shows on hover, like the icon buttons.
Item {
  id: root

  readonly property int iconSize: 16
  readonly property int padding: Theme.s2

  signal clicked()

  implicitWidth: row.implicitWidth + 2 * padding
  implicitHeight: 24
  scale: mouse.pressed ? 0.94 : 1

  Behavior on scale {
    SpringMotion {}
  }

  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: mouse.containsMouse ? Theme.fillHigh : Theme.fillLow

    Behavior on color {
      ColorAnimation { duration: Theme.dur(Theme.dFast) }
    }
  }

  Row {
    id: row

    anchors.centerIn: parent
    spacing: Theme.s1

    Icon {
      anchors.verticalCenter: parent.verticalCenter
      name: Notifications.dnd ? "bedtime" : "notifications"
      filled: Notifications.dnd || Notifications.unread > 0
      size: root.iconSize
      color: Notifications.dnd || Notifications.unread > 0 ? Theme.accent : Theme.inkDim
    }

    StyledText {
      anchors.verticalCenter: parent.verticalCenter
      anchors.verticalCenterOffset: capCenterOffset
      variant: StyledText.Variant.Caption
      font.weight: Theme.wMedium
      color: Theme.inkDim
      text: Notifications.unread
      visible: Notifications.unread > 0
    }
  }

  MouseArea {
    id: mouse

    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
