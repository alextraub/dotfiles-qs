import QtQuick
import "../../components/"
import "../../services/"
import "../../theme/"

// The resting pill's word on notifications: a bell and how many are unread, or a moon while
// do not disturb is on (with the count too, if any came in meanwhile). `wanted` says whether
// there is anything to show.
Row {
  id: root

  readonly property bool wanted: Notifications.unread > 0 || Notifications.dnd

  spacing: 3

  Icon {
    anchors.verticalCenter: parent.verticalCenter
    name: Notifications.dnd ? "bedtime" : "notifications"
    filled: true
    size: 15
    color: Theme.accent
  }

  StyledText {
    anchors.verticalCenter: parent.verticalCenter
    anchors.verticalCenterOffset: capCenterOffset
    variant: StyledText.Variant.Caption
    font.weight: Theme.wSemiBold
    text: Notifications.unread
    visible: Notifications.unread > 0
  }
}
