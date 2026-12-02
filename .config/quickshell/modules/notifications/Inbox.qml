import QtQuick
import Quickshell
import "../../components/"
import "../../services/"
import "../../theme/"

// The inbox: every notification still open, newest first. The open card turns into this
// from its bell.
//
// The header has a way back to the card, do not disturb, and clear all. Under it, a row
// for each notification (InboxRow).
//
// Past `maxRows` the list scrolls. With nothing in it, it says so, and says whether
// do not disturb is on.
Item {
  id: root

  readonly property int maxRows: 5
  readonly property int rowHeight: 52         // InboxRow's height
  readonly property int rowSpacing: 2
  readonly property int headerHeight: 28
  readonly property int emptyHeight: 76

  signal back()

  implicitHeight: headerHeight + Theme.s3
    + (Notifications.count === 0 ? emptyHeight
       : Math.min(Notifications.count, maxRows) * (rowHeight + rowSpacing) - rowSpacing)

  onVisibleChanged: Notifications.tick()

  // Above the list, so the buttons' tooltips show over the rows.
  Item {
    id: headerRow

    z: 1
    width: parent.width
    height: root.headerHeight

    IconButton {
      id: backButton

      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      name: "arrow_back"
      iconSize: 18
      onClicked: root.back()
    }

    StyledText {
      anchors.left: backButton.right
      anchors.leftMargin: Theme.s2
      anchors.verticalCenter: parent.verticalCenter
      anchors.verticalCenterOffset: capCenterOffset
      variant: StyledText.Variant.Header
      text: "Notifications"
    }

    Row {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Theme.s1

      IconButton {
        name: "bedtime"
        iconSize: 18
        filled: Notifications.dnd
        color: Notifications.dnd ? Theme.accent : Theme.inkDim
        tooltip: Notifications.dnd ? "Do not disturb is on" : "Do not disturb"
        onClicked: Notifications.dnd = !Notifications.dnd
      }

      IconButton {
        name: "delete"
        iconSize: 18
        color: Theme.inkDim
        enabled: Notifications.count > 0
        tooltip: "Clear all"
        tooltipAlign: Qt.AlignRight
        onClicked: Notifications.clear()
      }
    }
  }

  // Nothing to show.
  Column {
    anchors.top: headerRow.bottom
    anchors.topMargin: Theme.s3
    width: parent.width
    height: root.emptyHeight
    topPadding: Theme.s2
    spacing: Theme.s2
    opacity: Notifications.count === 0 ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
      FadeMotion {}
    }

    Icon {
      anchors.horizontalCenter: parent.horizontalCenter
      name: Notifications.dnd ? "bedtime" : "notifications"
      size: 24
      color: Notifications.dnd ? Theme.accent : Theme.inkFaint
    }

    StyledText {
      anchors.horizontalCenter: parent.horizontalCenter
      variant: StyledText.Variant.Label
      color: Theme.inkDim
      text: Notifications.dnd ? "Do not disturb is on; new notifications wait here"
                              : "No notifications"
    }
  }

  ListView {
    id: list

    anchors.top: headerRow.bottom
    anchors.topMargin: Theme.s3
    anchors.bottom: parent.bottom
    width: parent.width
    spacing: root.rowSpacing
    clip: true
    interactive: Notifications.count > root.maxRows
    boundsBehavior: Flickable.StopAtBounds

    // Keeps each row tied to its notification, so rows come and go on their own instead
    // of the whole list being rebuilt.
    model: ScriptModel {
      values: Notifications.history
    }

    add: Transition {
      FadeMotion {
        property: "opacity"
        from: 0
        to: 1
      }
    }
    remove: Transition {
      FadeMotion {
        property: "opacity"
        to: 0
      }
    }
    displaced: Transition {
      SpringMotion {
        property: "y"
      }
    }

    delegate: InboxRow {
      width: ListView.view.width
    }
  }
}
