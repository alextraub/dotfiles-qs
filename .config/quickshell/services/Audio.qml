pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// The default audio output (sink): its volume and mute state, from PipeWire. The default
// device changes as outputs come and go; everything here follows it.
Singleton {
  id: root

  readonly property PwNode sink: Pipewire.defaultAudioSink

  readonly property bool ready: sink?.audio != null
  readonly property real volume: sink?.audio?.volume ?? 0      // 0–1 (above 1 when boosted)
  readonly property bool muted: sink?.audio?.muted ?? false

  // PipeWire only keeps a node's audio properties live while something tracks it; without
  // this, volume and muted go stale.
  PwObjectTracker {
    objects: root.sink ? [root.sink] : []
  }
}
