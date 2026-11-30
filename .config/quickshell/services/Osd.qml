pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// The OSD: a level that appears for a moment after the volume changes (on the focused
// screen) or a screen's brightness changes (on that screen). There's only ever one. A new
// change updates it and resets its timer, so a held key keeps the same OSD up rather than
// piling up new ones.
Singleton {
  id: root

  enum Kind {
    Volume,
    Brightness
  }

  // How strong the level reads, for views that change with it (a quieter icon, say).
  enum Intensity {
    Off,                                       // muted, or at zero
    Low,                                       // below half
    High
  }

  readonly property int timeout: 1500          // ms shown after the last change

  property bool active: false
  property string screen: ""                   // connector name of the screen to show on
  property int kind: Osd.Kind.Volume           // an Osd.Kind
  property real level: 0                       // 0–1
  property bool muted: false

  // An Osd.Intensity. QML declares enum-valued properties as int.
  readonly property int intensity: muted || level === 0 ? Osd.Intensity.Off
                                 : level < 0.5 ? Osd.Intensity.Low
                                 : Osd.Intensity.High

  function showVolume() {
    show(Osd.Kind.Volume, Hyprland.focusedMonitor?.name ?? "", Audio.volume, Audio.muted);
  }

  function show(newKind: int, newScreen: string, newLevel: real, newMuted: bool) {
    kind = newKind;
    screen = newScreen;
    level = Math.max(0, Math.min(1, newLevel));
    muted = newMuted;
    active = true;
    hideTimer.restart();
  }

  Timer {
    id: hideTimer
    interval: root.timeout
    onTriggered: root.active = false
  }

  // Values settle on their own as the shell starts and PipeWire connects; that's not a change
  // anyone made, so nothing shows until it has.
  property bool primed: false

  Timer {
    interval: 1500
    running: true
    onTriggered: root.primed = true
  }

  Connections {
    target: Audio

    function onVolumeChanged() {
      if (root.primed && Audio.ready)
        root.showVolume();
    }

    function onMutedChanged() {
      if (root.primed && Audio.ready)
        root.showVolume();
    }
  }

  // Only user changes arrive here, so there's nothing to hold back at startup.
  Connections {
    target: Brightness

    function onAdjusted(screen: string, level: real) {
      root.show(Osd.Kind.Brightness, screen, level, false);
    }
  }
}
