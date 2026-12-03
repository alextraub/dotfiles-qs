pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme/"

// Fades every screen to black when the machine is about to sleep, and back in once the
// screens are really showing frames again after waking.
//
// Right after waking the graphics driver can take a few seconds before it shows new frames
// (the NVIDIA driver logs "Flip event timeout"), and monitors take their own time to show a
// picture. So the black stays up after waking while components/WakeWatch.qml, one per screen,
// watches its window's frames: once every screen draws several quick frames in a row, the
// desktop fades in. `wakeLimit` caps the wait. The pointer is hidden over the black, from the
// start of the fade to the end of the wait, so it doesn't sit alone on a dark screen.
//
// `suspend()` (`qs ipc call sleep suspend`, the sleep keybind) starts the fade at once and
// then asks systemd to suspend, without locking: the machine wakes to the desktop as it was.
//
// Any other sleep (`systemctl suspend` typed anywhere, the lock screen's button) is heard
// through logind's PrepareForSleep signal (services/Logind.qml). That one also locks the
// session first, so a sleep nobody chose here never wakes up unlocked.
//
// So that the fade (and the lock) are done before the machine sleeps, the shell holds a delay
// inhibitor: logind waits for it to be released before sleeping (5 s at most, logind's
// InhibitDelayMaxSec). It is released once the screens are black and any lock is confirmed
// by the compositor, or after `holdLimit` if either stalls.
//
// `darkness` is the fade: 0 is the desktop as normal, 1 is black. modules/shade/Shade.qml
// draws it over the desktop and modules/lock/LockScreen.qml over the lock screen.
//
// `qs ipc call sleep preview` fades down, holds, then waits and fades in as after a wake,
// without sleeping.
Singleton {
  id: root

  property real darkness: 0

  // logind has asked to sleep and the inhibitor is still held.
  property bool falling: false

  // suspend() asked for this sleep, so it doesn't lock.
  property bool chosen: false

  // A preview is playing: the fade runs, but nothing sleeps or locks.
  property bool previewing: false

  // The fade has reached black.
  property bool faded: false

  // Released to sleep, and not yet woken.
  property bool asleep: false

  // Woken, waiting for every screen to show frames again before fading in.
  property bool waking: false

  // The screens (connector names) that have shown they're drawing again, while waking.
  property var readyScreens: ({})

  // A sleep is under way, from the fade to the end of the wait after waking: the black layer
  // hides the pointer.
  readonly property bool covering: falling || asleep || waking

  readonly property int fadeOutDuration: 220   // ms to black
  readonly property int fadeInDuration: 600    // ms back in once the screens are drawing
  readonly property int wakeLimit: 6000        // ms waited at most after waking
  readonly property int holdLimit: 3000        // ms the inhibitor is held at most
  readonly property int previewHold: 1200      // ms a preview stays black

  // Fades out and suspends, without locking.
  function suspend(): void {
    if (falling || suspendRequest.running)
      return;
    endPreview();
    chosen = true;
    fadeDown();
    suspendRequest.running = true;
  }

  function beforeSleep(): void {
    endPreview();
    falling = true;
    holdTimeout.restart();
    stillAwake.stop();
    if (!chosen)
      Lock.lock();
    if (!faded && !darken.running)
      fadeDown();
    tryRelease();
  }

  function afterWake(): void {
    asleep = false;
    falling = false;
    chosen = false;
    holdTimeout.stop();
    settle.stop();
    stillAwake.stop();
    inhibitor.running = true;
    // Some monitors wake up still off after a sleep that began with them turned off.
    Hyprland.dispatch('hl.dsp.dpms({ action = "enable" })');
    darken.stop();
    settle.stop();
    faded = false;
    if (darkness > 0)
      beginWaking();
  }

  function beginWaking(): void {
    readyScreens = {};
    waking = true;
    wakeTimeout.restart();
  }

  // Called by WakeWatch once its screen is drawing smoothly.
  function screenReady(name: string): void {
    if (!waking || readyScreens[name])
      return;
    const ready = Object.assign({}, readyScreens);
    ready[name] = true;
    readyScreens = ready;
    if (Quickshell.screens.every(screen => ready[screen.name]))
      finishWaking();
  }

  function finishWaking(): void {
    if (!waking)
      return;
    waking = false;
    wakeTimeout.stop();
    fadeUp();
  }

  function preview(): void {
    if (falling || chosen || previewing || waking)
      return;
    previewing = true;
    previewTimer.restart();
    fadeDown();
  }

  function endPreview(): void {
    previewing = false;
    previewTimer.stop();
  }

  function fadeDown(): void {
    waking = false;
    wakeTimeout.stop();
    faded = false;
    brighten.stop();
    darken.restart();
  }

  function fadeUp(): void {
    darken.stop();
    settle.stop();
    faded = false;
    brighten.restart();
  }

  // Lets logind go ahead once the screens are black and any lock is in place.
  function tryRelease(): void {
    if (falling && faded && (!Lock.locked || Lock.secure))
      release();
  }

  // Lets logind go ahead.
  function release(): void {
    if (!falling)
      return;
    falling = false;
    asleep = true;
    holdTimeout.stop();
    inhibitor.running = false;
    stillAwake.restart();
  }

  NumberAnimation {
    id: darken

    target: root
    property: "darkness"
    to: 1
    duration: Theme.dur(root.fadeOutDuration)
    easing.type: Easing.OutQuad
    // A short pause so the black frame reaches the monitors before they go off.
    onFinished: settle.restart()
  }

  NumberAnimation {
    id: brighten

    target: root
    property: "darkness"
    to: 0
    duration: Theme.dur(root.fadeInDuration)
    easing.type: Easing.OutCubic
  }

  Timer {
    id: settle

    interval: 80
    onTriggered: {
      root.faded = true;
      root.tryRelease();
    }
  }

  Timer {
    id: previewTimer

    interval: root.previewHold
    onTriggered: {
      root.previewing = false;
      root.beginWaking();
    }
  }

  Timer {
    id: wakeTimeout

    interval: root.wakeLimit
    onTriggered: root.finishWaking()
  }

  // Sleep is never held back for long, whatever became of the fade or the lock.
  Timer {
    id: holdTimeout

    interval: root.holdLimit
    onTriggered: root.release()
  }

  // Timers don't advance while the machine sleeps, so this counts only time awake. Started
  // on release, or by suspend() in case logind never answers: if the screens are still black
  // by then, the sleep was cancelled or the wake signal was missed, so bring the desktop back.
  Timer {
    id: stillAwake

    interval: 6000
    onTriggered: root.afterWake()
  }

  Process {
    id: suspendRequest

    command: ["systemctl", "suspend"]

    onExited: code => {
      if (code !== 0)
        root.afterWake();
      else if (!root.falling)
        stillAwake.restart();
    }
  }

  // The delay inhibitor, held for as long as this runs; stopping it releases the hold. Its
  // child is a `cat` reading the shell's end of a pipe: if the shell dies without stopping
  // it, the pipe closes, cat exits and the inhibitor goes with it, so logind is never left
  // waiting out the full delay on every sleep.
  Process {
    id: inhibitor

    command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=Quickshell",
      "--why=Fading the screens out", "cat"]
    stdinEnabled: true
    running: true
  }

  Connections {
    target: Logind

    function onPrepareForSleep(sleeping: bool): void {
      if (sleeping)
        root.beforeSleep();
      else
        root.afterWake();
    }
  }

  Connections {
    target: Lock

    function onSecureChanged(): void {
      root.tryRelease();
    }
  }

  // `qs ipc call sleep <function>`
  IpcHandler {
    target: "sleep"

    function suspend(): void {
      root.suspend();
    }

    function preview(): void {
      root.preview();
    }
  }
}
