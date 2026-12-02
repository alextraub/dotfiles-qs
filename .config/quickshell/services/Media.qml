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

  // The track's length in seconds, 0 when unknown. Firefox stops reporting the length for a
  // few seconds after every seek, so the last length reported for the current track is kept
  // and used through that gap. It's forgotten when the track or the player changes.
  readonly property string trackKey: player ? `${player.dbusName}\n${title}\n${artist}` : ""
  property real length: 0

  onTrackKeyChanged: {
    length = (player?.lengthSupported ?? false) ? player.length : 0;
    seekCheck.stop();
    seekRefused = false;
  }

  Binding {
    target: root
    property: "length"
    when: (root.player?.lengthSupported ?? false) && root.player.length > 0
    value: root.player?.length ?? 0
    restoreMode: Binding.RestoreNone
  }

  // How far through the track, 0–1, when the player reports position and the length is known.
  readonly property bool hasProgress: (player?.positionSupported ?? false) && length > 0
  readonly property real progress: hasProgress
    ? Math.max(0, Math.min(1, player.position / length))
    : 0

  // Whether the player takes a new position. Seeking needs the progress to aim at.
  //
  // Players don't always mean it: Firefox says every tab can seek, and some pages ignore it.
  // So each seek is checked a moment later, and one that didn't land sets `seekRefused`,
  // which turns seeking off until the track changes.
  readonly property bool canSeek: hasProgress && (player?.canSeek ?? false) && !seekRefused
  property bool seekRefused: false

  readonly property int seekCheckDelay: 1500   // ms before looking where a seek landed
  readonly property real seekSlack: 3          // s: how far off a seek can land and still count
  property real seekTarget: 0

  // Jumps to `fraction` (0–1) of the way through the track.
  function seek(fraction: real): void {
    if (!canSeek)
      return;
    seekTarget = Math.max(0, Math.min(1, fraction)) * length;
    player.position = seekTarget;
    seekCheck.restart();
  }

  // A seek that landed leaves the track within a few seconds of the target, however it has
  // played on since. The player itself is asked where it is: Quickshell takes a seek it sent as done and
  // reports the target as the position, landed or not.
  Timer {
    id: seekCheck
    interval: root.seekCheckDelay
    onTriggered: {
      if (root.player)
        positionProbe.running = true;
    }
  }

  Process {
    id: positionProbe

    command: ["busctl", "--user", "get-property", root.player?.dbusName ?? "", "/org/mpris/MediaPlayer2",
      "org.mpris.MediaPlayer2.Player", "Position"]

    // Answers "x <microseconds>".
    stdout: StdioCollector {
      onStreamFinished: {
        const microseconds = Number(text.trim().split(" ")[1]);
        if (!root.player || !Number.isFinite(microseconds))
          return;
        const position = microseconds / 1e6;
        if (Math.abs(position - root.seekTarget) <= root.seekSlack)
          return;
        root.seekRefused = true;
        // Puts Quickshell's idea of the position back where the player really is.
        root.player.position = position;
      }
    }
  }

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
