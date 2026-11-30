import QtQuick
import "../../services/"
import "../../theme/"

// The divider in the open card's right column, which doubles as the track's progress: a
// hairline when the player doesn't report position, a slim bar in the accent showing how far through the
// track is when the player reports it.
Item {
  id: root

  implicitHeight: 3

  // MPRIS doesn't announce position as it plays, so it is asked for while this is on screen
  // and the track is moving.
  readonly property int pollInterval: 250

  Timer {
    running: root.visible && Media.playing && Media.hasProgress
    interval: root.pollInterval
    repeat: true
    triggeredOnStart: true
    onTriggered: Media.refreshPosition()
  }

  Rectangle {
    id: track

    anchors.verticalCenter: parent.verticalCenter
    width: parent.width
    height: Media.hasProgress ? root.implicitHeight : 1
    radius: height / 2
    color: Theme.hairline

    Rectangle {
      height: parent.height
      radius: parent.radius
      color: Theme.accent
      visible: Media.hasProgress
      width: parent.width * Media.progress

      // Glides between polls while playing, so it creeps rather than steps (a seek or new
      // track glides there over the same quarter second). Paused, changes land at once.
      Behavior on width {
        enabled: Media.playing

        NumberAnimation {
          duration: root.pollInterval
        }
      }
    }
  }
}
