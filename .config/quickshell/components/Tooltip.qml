import QtQuick
import "../theme/"

// A short label for a control, in a small raised pill. The control places it and sets
// `shown`; it fades in and drops into place, and fades straight out.
Rectangle {
  id: root

  property string text: ""
  property bool shown: false

  implicitWidth: label.implicitWidth + 2 * Theme.s2
  implicitHeight: label.implicitHeight + Theme.s1 * 1.5
  radius: height / 2
  color: Theme.surfaceOverlay
  border.color: Theme.hairline
  border.width: 1
  z: 10

  opacity: shown ? 1 : 0
  visible: opacity > 0 && text !== ""

  Behavior on opacity {
    FadeMotion {}
  }

  transform: Translate {
    y: root.shown ? 0 : -3

    Behavior on y {
      SpringMotion {}
    }
  }

  StyledText {
    id: label

    anchors.centerIn: parent
    variant: StyledText.Variant.Caption
    font.weight: Theme.wMedium
    color: Theme.inkPrimary
    text: root.text
  }
}
