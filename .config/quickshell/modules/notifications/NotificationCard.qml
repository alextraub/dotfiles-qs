import QtQuick
import "../../components/"
import "../../services/"
import "../../theme/"

// The notification that's up, as the island shows it: the app's icon (or the image the
// notification carries) in a round badge, then the app's name, the summary and up to two
// lines of the body. Hovering holds it up. Clicking it hides it, and so does its time running
// out: either way it waits in the inbox, still unread. The close button dismisses it for
// good.
Item {
  id: root

  readonly property int badgeSize: 40
  readonly property int bodyLines: 2

  // The text and image on screen, copied out of the current notification. The copy outlives
  // the notification, so the card still has its content while the island fades away.
  property var face: ({ app: "", summary: "", body: "", image: "", photo: false })

  Binding {
    target: root
    property: "face"
    when: Notifications.current !== null
    restoreMode: Binding.RestoreNone
    value: Notifications.faceOf(Notifications.current)
  }

  implicitHeight: Math.max(badgeSize, lines.implicitHeight)

  HoverHandler {
    onHoveredChanged: Notifications.held = hovered
  }

  // Under the content, so the close button still takes its own clicks.
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: Notifications.hide()
  }

  NotificationBadge {
    id: badge

    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    size: root.badgeSize
    image: root.face.image
    photo: root.face.photo
  }

  Column {
    id: lines

    anchors.left: badge.right
    anchors.leftMargin: Theme.s3
    anchors.right: close.left
    anchors.rightMargin: Theme.s2
    anchors.verticalCenter: parent.verticalCenter
    spacing: 1

    StyledText {
      width: parent.width
      variant: StyledText.Variant.Caption
      color: Theme.inkDim
      elide: Text.ElideRight
      text: root.face.app
      visible: text !== ""
    }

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
      wrapMode: Text.Wrap
      maximumLineCount: root.bodyLines
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: root.face.body
      visible: text !== ""
    }
  }

  IconButton {
    id: close

    anchors.right: parent.right
    anchors.top: parent.top
    name: "close"
    size: 24
    iconSize: 16
    onClicked: Notifications.dismiss()
  }
}
