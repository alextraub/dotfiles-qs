import QtQuick
import Quickshell.Widgets
import "../../components/"
import "../../theme/"

// A notification's picture in a round badge. A photo (an avatar, album art) fills the
// circle; an app icon sits inside it with room around it. A bell stands in until the image
// loads, or when there is none.
ClippingRectangle {
  id: root

  property string image: ""
  property bool photo: false
  property real size: 40

  implicitWidth: size
  implicitHeight: size
  radius: width / 2
  color: Theme.fillHigh

  Icon {
    anchors.centerIn: parent
    name: "notifications"
    size: Math.round(root.size / 2)
    color: Theme.accent
    visible: picture.status !== Image.Ready
  }

  Image {
    id: picture

    anchors.fill: parent
    anchors.margins: root.photo ? 0 : Math.round(root.size * 0.18)
    source: root.image
    sourceSize.width: root.size * 2            // sharp on scaled screens too
    sourceSize.height: root.size * 2
    fillMode: root.photo ? Image.PreserveAspectCrop : Image.PreserveAspectFit
    asynchronous: true
    mipmap: true
  }
}
