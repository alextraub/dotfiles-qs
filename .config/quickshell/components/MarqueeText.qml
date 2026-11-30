import QtQuick
import "../theme/"

// One line of StyledText that doesn't have to fit. Too long, it ends in "…"; hovered, it
// rolls left in a loop to show the rest. A copy follows one gap behind, so when the text has
// rolled out the copy is exactly where it started, and the loop wraps around without a jump.
// Each pass pauses at the start so the beginning can be read. Text that fits never moves.
Item {
  id: root

  property alias text: label.text
  property alias variant: label.variant
  property alias color: label.color
  property alias font: label.font
  property alias horizontalAlignment: label.horizontalAlignment

  readonly property real gap: Theme.s6         // between the text's end and its copy
  readonly property real speed: 30             // px per second while rolling
  readonly property int pause: 1000            // ms at the start of each pass

  readonly property bool overflowing: label.implicitWidth > width
  readonly property bool hovered: hover.hovered

  // How far the text has rolled left. One full pass is the text plus the gap.
  property real offset: 0
  readonly property real passLength: label.implicitWidth + gap
  readonly property bool moved: offset !== 0 || rolling.running || settling.running

  implicitWidth: label.implicitWidth
  implicitHeight: label.implicitHeight
  clip: true

  HoverHandler {
    id: hover
  }

  StyledText {
    id: label

    x: -root.offset
    width: root.moved ? implicitWidth : root.width
    elide: root.moved ? Text.ElideNone : Text.ElideRight
  }

  StyledText {
    x: label.x + root.passLength
    visible: root.moved
    text: label.text
    color: label.color
    font: label.font
  }

  SequentialAnimation {
    id: rolling

    running: root.hovered && root.overflowing && !settling.running
    loops: Animation.Infinite

    PauseAnimation {
      duration: Theme.dur(root.pause)
    }
    NumberAnimation {
      target: root
      property: "offset"
      from: 0
      to: root.passLength
      duration: Theme.dur(root.passLength / root.speed * 1000)
    }
  }

  // Let go mid-pass, the text eases on to whichever start is nearer: back to the beginning,
  // or forward to where the copy takes its place. Either way it ends at rest.
  onHoveredChanged: {
    if (hovered || offset === 0)
      return;
    settling.to = offset > passLength / 2 ? passLength : 0;
    settling.start();
  }

  NumberAnimation {
    id: settling

    target: root
    property: "offset"
    duration: Theme.dur(Theme.dSpring)
    easing.type: Easing.Bezier
    easing.bezierCurve: Theme.effectsBezier
    onFinished: root.offset = 0
  }
}
