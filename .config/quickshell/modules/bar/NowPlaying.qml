import QtQuick
import Quickshell.Widgets
import "../../components/"
import "../../services/"
import "../../theme/"

// The current track, top of the open card's right column. From left to right: play/pause,
// then the title and artist set flush right, then the cover. Scrolling over it skips
// forward or back.
Item {
  id: root

  readonly property int artSize: 36
  readonly property int textWidth: 168
  readonly property int gap: 10                // between the text and the art
  readonly property int buttonGap: 8           // between the button and the text

  implicitWidth: playButton.implicitWidth + buttonGap + textWidth + gap + artSize
  implicitHeight: artSize

  Item {
    id: art

    // The card's corner radius would make a cover this size nearly round. About a quarter of
    // its width keeps the same look at this scale.
    readonly property real radius: Math.min(Theme.rMd, width * 0.24)

    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: root.artSize
    height: root.artSize

    // Shown until the cover loads, and when there is none.
    Rectangle {
      anchors.fill: parent
      radius: art.radius
      color: Theme.surfaceOverlay
      opacity: cover.ready ? 0 : 1

      Behavior on opacity {
        FadeMotion {}
      }

      Icon {
        anchors.centerIn: parent
        name: "music_note"
        size: 18
        color: Theme.accent
      }
    }

    // Clipped by an actual rounded rectangle, which antialiases the corners; a mask leaves
    // them jagged.
    ClippingRectangle {
      anchors.fill: parent
      radius: art.radius
      color: "transparent"
      opacity: cover.ready ? 1 : 0
      visible: opacity > 0

      Behavior on opacity {
        FadeMotion {}
      }

      Image {
        id: cover

        readonly property bool ready: status === Image.Ready && source.toString() !== ""

        anchors.fill: parent
        source: Media.artUrl
        sourceSize.width: root.artSize * 2   // sharp on scaled screens too
        sourceSize.height: root.artSize * 2
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
      }
    }
  }

  IconButton {
    id: playButton

    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    enabled: Media.canTogglePlaying
    name: Media.playing ? "pause" : "play_arrow"
    filled: true
    onClicked: Media.togglePlaying()
  }

  Column {
    anchors.left: playButton.right
    anchors.leftMargin: root.buttonGap
    anchors.right: art.left
    anchors.rightMargin: root.gap
    anchors.verticalCenter: parent.verticalCenter
    spacing: 1

    // Long names end in "…" and roll to show the rest while hovered.
    MarqueeText {
      width: parent.width
      horizontalAlignment: Text.AlignRight
      variant: StyledText.Variant.Label
      font.weight: Theme.wSemiBold
      text: Media.title
    }

    MarqueeText {
      width: parent.width
      horizontalAlignment: Text.AlignRight
      variant: StyledText.Variant.Caption
      color: Theme.inkDim
      text: Media.artist
      visible: text !== ""
    }
  }

  WheelHandler {
    id: wheel

    // A track per wheel notch. After each skip it ignores the wheel briefly, otherwise one
    // fast scroll could run through half the album.
    property bool coolingDown: false

    enabled: Media.active
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: event => {
      const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
      if (coolingDown || delta === 0)
        return;
      if (delta < 0)
        Media.next();
      else
        Media.previous();
      coolingDown = true;
      cooldown.restart();
    }
  }

  Timer {
    id: cooldown
    interval: 300
    onTriggered: wheel.coolingDown = false
  }
}
