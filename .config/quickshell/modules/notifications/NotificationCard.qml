import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../components/"
import "../../services/"
import "../../theme/"

// The notification that's up, as the island shows it: the app's icon (or the image the
// notification carries) in a round badge, then the app's name, the summary and up to two
// lines of the body. Click to open it, or the close button to dismiss it; hovering holds it
// up.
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
    value: {
      const notification = Notifications.current;
      return {
        app: notification?.appName ?? "",
        summary: notification?.summary ?? "",
        body: notification?.body ?? "",
        image: root.imageFor(notification),
        photo: root.isPhoto(notification)
      };
    }
  }

  // An image the notification carries (a sender's avatar, album art), else its app's icon,
  // given as a name in the icon theme, a path, or a URL, or else found by its desktop entry.
  function imageFor(notification: var): string {
    if (!notification)
      return "";
    if (notification.image !== "")
      return notification.image;
    const icon = notification.appIcon !== ""
      ? notification.appIcon
      : DesktopEntries.byId(notification.desktopEntry)?.icon ?? "";
    if (icon === "")
      return "";
    if (icon.startsWith("/"))
      return `file://${icon}`;
    if (icon.includes("://"))
      return icon;
    return Quickshell.iconPath(icon, true);
  }

  // Whether the image is a picture (an avatar, album art) rather than an icon. Some senders
  // pass an icon-theme name as the image too (notify-send -i does), which is still an icon.
  // Quickshell hands those over as "image://icon/<name>"; an image given as a file path
  // comes as "image://icon//<path>", and image data as its own URL.
  function isPhoto(notification: var): bool {
    const image = notification?.image ?? "";
    return image !== "" && !/^image:\/\/icon\/[^/]/.test(image);
  }

  implicitHeight: Math.max(badgeSize, lines.implicitHeight)

  HoverHandler {
    onHoveredChanged: Notifications.held = hovered
  }

  // Under the content, so the close button still takes its own clicks.
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: Notifications.open()
  }

  ClippingRectangle {
    id: badge

    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    width: root.badgeSize
    height: root.badgeSize
    radius: width / 2
    color: Theme.fillHigh

    Icon {
      anchors.centerIn: parent
      name: "notifications"
      color: Theme.accent
      visible: image.status !== Image.Ready
    }

    // A photo fills the circle; an app icon sits inside it with room around it.
    Image {
      id: image

      anchors.fill: parent
      anchors.margins: root.face.photo ? 0 : 7
      source: root.face.image
      sourceSize.width: root.badgeSize * 2     // sharp on scaled screens too
      sourceSize.height: root.badgeSize * 2
      fillMode: root.face.photo ? Image.PreserveAspectCrop : Image.PreserveAspectFit
      asynchronous: true
      mipmap: true
    }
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
