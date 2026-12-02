import QtQuick
import "../../components/"
import "../../services/"
import "../../theme/"

// The divider in the open card's right column, which doubles as the track's progress: a
// hairline when the player doesn't report position, a slim bar in the accent showing how far
// through the track is when the player reports it.
//
// When the player can seek, the bar is also a scrubber. Pointing at it thickens it and shows
// the time under the pointer; clicking jumps there, and dragging moves the fill along with
// the pointer and jumps on release. If the player turns out to ignore seeks, a note says so
// for a moment and the bar goes back to only showing progress.
Item {
  id: root

  implicitHeight: 3

  // MPRIS doesn't announce position as it plays, so it is asked for while this is on screen
  // and the track is moving.
  readonly property int pollInterval: 250

  readonly property int activeHeight: 6        // the bar while pointed at or dragged
  readonly property int reach: 8               // extra grab room above and below the bar

  readonly property bool active: Media.canSeek && (scrub.containsMouse || scrub.pressed)

  // Where the pointer is along the bar, 0–1.
  readonly property real pointerFraction: Theme.clamp(scrub.mouseX / width, 0, 1)

  // What the fill shows: the pointer while dragging, otherwise the player.
  readonly property real shownProgress: scrub.pressed ? pointerFraction : Media.progress

  readonly property int refusedNoteTime: 2500  // ms the "can't seek" note stays up

  // Where the pointer last was, so the note shows where the seek was tried.
  property real noteFraction: 0

  Connections {
    target: Media

    function onSeekRefusedChanged(): void {
      if (!Media.seekRefused)
        return;
      root.noteFraction = root.pointerFraction;
      refusedNote.restart();
    }
  }

  Timer {
    id: refusedNote
    interval: root.refusedNoteTime
  }

  // "m:ss", or "h:mm:ss" past an hour.
  function clockTime(seconds: real): string {
    const total = Math.max(0, Math.floor(seconds));
    const hours = Math.floor(total / 3600);
    const minutes = Math.floor(total / 60) % 60;
    const secs = String(total % 60).padStart(2, "0");
    return hours > 0 ? `${hours}:${String(minutes).padStart(2, "0")}:${secs}` : `${minutes}:${secs}`;
  }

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
    height: !Media.hasProgress ? 1 : root.active ? root.activeHeight : root.implicitHeight
    radius: height / 2
    color: Theme.hairline

    Behavior on height {
      SpringMotion {}
    }

    Rectangle {
      height: parent.height
      radius: parent.radius
      color: Theme.accent
      visible: Media.hasProgress
      width: parent.width * root.shownProgress

      // Glides between polls while playing, so it creeps rather than steps (a seek or new
      // track glides there over the same quarter second). Paused, or under the pointer,
      // changes land at once.
      Behavior on width {
        enabled: Media.playing && !scrub.pressed

        NumberAnimation {
          duration: root.pollInterval
        }
      }
    }
  }

  // Taller than the bar, so it's easy to catch.
  MouseArea {
    id: scrub

    anchors.fill: parent
    anchors.topMargin: -root.reach
    anchors.bottomMargin: -root.reach
    enabled: Media.canSeek
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    preventStealing: true
    onReleased: Media.seek(root.pointerFraction)
  }

  // The time at the pointer, over the bar; or, after a refused seek, a note saying so.
  Tooltip {
    readonly property real fraction: refusedNote.running ? root.noteFraction : root.pointerFraction

    x: Math.round(Theme.clamp(fraction * root.width - width / 2, 0, root.width - width))
    y: -height - Theme.s2
    text: refusedNote.running ? "Can't seek in this media" : root.clockTime(fraction * Media.length)
    shown: root.active || refusedNote.running
  }
}
