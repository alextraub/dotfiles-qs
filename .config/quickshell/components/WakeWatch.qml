import QtQuick
import "../services/"

// Watches its window's frames while Sleep is waiting after a wake, and tells Sleep once its
// screen has drawn smoothly for `steady` seconds: every frame within `quick` seconds of the
// last. While the driver or the monitor isn't presenting, the compositor holds back the
// window's frames, so they come slowly or not at all. Frames can flow again a moment before
// the monitor shows a picture (right after it's switched back on), so a short burst isn't
// enough: the fade-in would play on a screen that's still dark.
//
// It must sit inside the window it watches: a running FrameAnimation keeps that window
// drawing every frame, and is driven by it.
FrameAnimation {
  id: root

  required property string screenName

  // Off for a window that's hidden (the desktop's layer under the lock screen).
  property bool watching: true

  readonly property real quick: 0.05
  readonly property real steady: 0.5

  // Seconds of smooth frames so far.
  property real streak: 0

  running: Sleep.waking && watching
  onRunningChanged: streak = 0

  onTriggered: {
    if (root.frameTime >= root.quick)
      console.info("Sleep[debug]: stall", root.screenName, root.frameTime.toFixed(3));
    root.streak = root.frameTime < root.quick ? root.streak + root.frameTime : 0;
    if (root.streak >= root.steady)
      Sleep.screenReady(root.screenName);
  }
}
