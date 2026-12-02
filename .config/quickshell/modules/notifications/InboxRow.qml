import QtQuick
import Quickshell.Services.Notifications
import "../../components/"
import "../../services/"
import "../../theme/"

// One notification in the inbox: its picture, its summary, and its app and body on one line,
// with how long ago it came on the right, after a dot if it's unread. Clicking it opens it (its default action, as with
// the popup); hovering shows a close button in place of the time, which dismisses it.
Item {
  id: root

  required property Notification modelData

  readonly property int badgeSize: 34

  // Copied out of the notification, so the row keeps its content while it fades out after
  // the notification is gone.
  property var face: Notifications.faceOf(null)

  Binding {
    target: root
    property: "face"
    when: root.modelData !== null
    restoreMode: Binding.RestoreNone
    value: Notifications.faceOf(root.modelData)
  }

  implicitHeight: 52

  Rectangle {
    anchors.fill: parent
    radius: Theme.rMd
    color: hover.hovered ? Theme.fillLow : "transparent"

    Behavior on color {
      ColorAnimation { duration: Theme.dur(Theme.dFast) }
    }
  }

  HoverHandler {
    id: hover
  }

  // Under the content, so the close button still takes its own clicks.
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: Notifications.open(root.modelData)
  }

  NotificationBadge {
    id: badge

    anchors.left: parent.left
    anchors.leftMargin: Theme.s2
    anchors.verticalCenter: parent.verticalCenter
    size: root.badgeSize
    image: root.face.image
    photo: root.face.photo
  }

  Column {
    anchors.left: badge.right
    anchors.leftMargin: Theme.s3
    anchors.right: side.left
    anchors.rightMargin: Theme.s4              // room for the unread dot
    anchors.verticalCenter: parent.verticalCenter
    spacing: 1

    StyledText {
      width: parent.width
      variant: StyledText.Variant.Label
      font.weight: Theme.wSemiBold
      elide: Text.ElideRight
      text: root.face.summary
    }

    StyledText {
      width: parent.width
      variant: StyledText.Variant.Caption
      color: Theme.inkDim
      elide: Text.ElideRight
      maximumLineCount: 1
      textFormat: Text.PlainText
      // One line: the body's line breaks become spaces.
      text: [root.face.app, root.face.body.replace(/\s+/g, " ")].filter(part => part !== "").join(" · ")
    }
  }

  // Unread: arrived since the inbox was last left.
  Rectangle {
    anchors.right: side.left
    anchors.verticalCenter: parent.verticalCenter
    width: 6
    height: 6
    radius: 3
    color: Theme.accent
    visible: Notifications.isUnread(root.modelData)
    opacity: hover.hovered ? 0 : 1

    Behavior on opacity {
      FadeMotion {}
    }
  }

  // The time it came, or the close button while hovered.
  Item {
    id: side

    anchors.right: parent.right
    anchors.rightMargin: Theme.s2
    anchors.verticalCenter: parent.verticalCenter
    width: 28
    height: 28

    StyledText {
      anchors.centerIn: parent
      variant: StyledText.Variant.Caption
      color: Theme.inkFaint
      text: Notifications.age(root.modelData)
      opacity: hover.hovered ? 0 : 1

      Behavior on opacity {
        FadeMotion {}
      }
    }

    IconButton {
      anchors.centerIn: parent
      name: "close"
      size: 24
      iconSize: 16
      opacity: hover.hovered ? 1 : 0
      enabled: hover.hovered
      onClicked: Notifications.dismiss(root.modelData)
    }
  }
}
