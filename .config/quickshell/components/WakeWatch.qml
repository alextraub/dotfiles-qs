import QtQuick
import "../services/"

// Watches its window's frames while Sleep is waiting after a wake, and tells Sleep once its
// screen is drawing smoothly again: `goal` frames in a row, each within `quick` seconds of
// the last. While the driver or the monitor isn't presenting, the compositor holds back the
// window's frames, so they come slowly or not at all.
//
// It must sit inside the window it watches: a running FrameAnimation keeps that window
// drawing every frame, and is driven by it.
FrameAnimation {
  id: root

  required property string screenName

  // Off for a window that's hidden (the desktop's layer under the lock screen).
  property bool watching: true

  readonly property real quick: 0.05
  readonly property int goal: 10

  property int streak: 0

  running: Sleep.waking && watching
  onRunningChanged: streak = 0

  onTriggered: {
    root.streak = root.frameTime < root.quick ? root.streak + 1 : 0;
    if (root.streak >= root.goal)
      Sleep.screenReady(root.screenName);
  }
}
