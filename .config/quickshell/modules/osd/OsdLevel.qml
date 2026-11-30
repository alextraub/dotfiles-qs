import QtQuick
import "../../components/"
import "../../theme/"

// One OSD line: an icon, a level bar in the accent, and the value as a percentage. The bar
// and icon go dim when `muted`.
Item {
  id: root

  property string icon
  property real level: 0                       // 0–1
  property bool muted: false

  // Set while the OSD is on screen. The bar snaps to the first value and only animates
  // changes after that: growing from empty on every appearance reads as a glitch.
  property bool shown: false
  property bool settled: false

  implicitHeight: 24

  onShownChanged: {
    settled = false;
    if (shown)
      settleTimer.restart();
  }

  Timer {
    id: settleTimer
    interval: Theme.dSpring                    // the island's own reshape
    onTriggered: root.settled = true
  }

  Icon {
    id: glyph

    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    name: root.icon
    color: root.muted ? Theme.inkDim : Theme.inkPrimary
  }

  StyledText {
    id: percent

    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    anchors.verticalCenterOffset: capCenterOffset
    width: 38
    horizontalAlignment: Text.AlignRight
    variant: StyledText.Variant.Caption
    font.features: { "tnum": 1 }               // even-width digits, so it never twitches
    text: `${Math.round(root.level * 100)}%`
    color: Theme.inkDim
  }

  Rectangle {
    id: track

    anchors.left: glyph.right
    anchors.right: percent.left
    anchors.leftMargin: Theme.s3
    anchors.rightMargin: Theme.s3
    anchors.verticalCenter: parent.verticalCenter
    height: 6
    radius: height / 2
    color: Theme.fillHigh

    Rectangle {
      // Never narrower than it is tall, so 0% is still a round dot.
      width: Math.max(track.height, track.width * root.level)
      height: track.height
      radius: track.radius
      color: root.muted ? Theme.inkDim : Theme.accent

      // Critically damped: a level that overshoots would show a value it never had.
      Behavior on width {
        enabled: root.settled

        NumberAnimation {
          duration: Theme.dur(Theme.dEffects)
          easing.type: Easing.Bezier
          easing.bezierCurve: Theme.effectsBezier
        }
      }
      Behavior on color {
        ColorAnimation { duration: Theme.dur(Theme.dFast) }
      }
    }
  }
}
