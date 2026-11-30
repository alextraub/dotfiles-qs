pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Media players (MPRIS), narrowed to the one worth showing: whichever is playing, or else
// the first one paused on a track. `player` is null when there's nothing to show.
Singleton {
  id: root

  // playerctld is a proxy that mirrors another player, not a player of its own.
  //
  // The linter can't see `values` on the Mpris module's player list, though it is the same
  // ObjectModel type it resolves for Hyprland's workspaces: a gap in Quickshell's type info
  // for this module. The directive silences that line.
  readonly property list<MprisPlayer> players: Mpris.players.values // qmllint disable missing-property
    .filter(player => !player.dbusName.includes("playerctld"))

  readonly property MprisPlayer player: players.find(player => player.isPlaying)
    ?? players.find(player => player.trackTitle !== "")
    ?? null

  // Whether there is anything to show at all.
  readonly property bool active: player !== null
  readonly property bool playing: player?.isPlaying ?? false
  readonly property bool canTogglePlaying: player?.canTogglePlaying ?? false

  // The current track, empty when there's no player.
  readonly property string title: player?.trackTitle ?? ""
  readonly property string artist: player?.trackArtist ?? ""
  readonly property string artUrl: player?.trackArtUrl ?? ""

  // How far through the track, 0–1, when the player reports both position and length.
  readonly property bool hasProgress: (player?.positionSupported ?? false)
    && (player?.lengthSupported ?? false) && (player?.length ?? 0) > 0
  readonly property real progress: hasProgress
    ? Math.max(0, Math.min(1, player.position / player.length))
    : 0

  function togglePlaying() {
    if (canTogglePlaying)
      player.togglePlaying();
  }

  function next() {
    if (player?.canGoNext)
      player.next();
  }

  function previous() {
    if (player?.canGoPrevious)
      player.previous();
  }

  // MPRIS doesn't announce position as it plays; it is worked out when asked. Views that
  // show it call this on a timer while they're on screen.
  function refreshPosition() {
    player?.positionChanged();
  }

  // For the media keys (`qs ipc call media <function>`).
  IpcHandler {
    target: "media"

    function togglePlaying(): void {
      root.togglePlaying();
    }

    function next(): void {
      root.next();
    }

    function previous(): void {
      root.previous();
    }
  }
}
