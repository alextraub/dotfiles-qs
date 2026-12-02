import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../../components/"
import "../../services/"
import "../../theme/"
import "../notifications/"
import "../osd/"
import "../polkit/"

// The bar. Each screen gets one "island": a black pill floating a little way down from the
// top, outlined by a thin rim and casting a soft shadow. Resting, it holds the workspaces
// and the time, then a bell with the unread count when there's anything unread (a moon
// while do not disturb is on).
//
// Point at it and it grows into a card. The time becomes a big clock with the date beneath,
// and on the right sit the current track and, under it, the workspaces (just the
// workspaces, centered, when nothing is playing). Move away and it shrinks back. Clicking
// keeps it open until the island is clicked again or a click lands anywhere else.
//
// Beside the large time sits the bell, with the number of unread notifications. It turns the
// card into the inbox, which stays open until the way back is taken or a click lands
// outside it.
//
// When the volume or a screen's brightness changes, the island briefly becomes a level pill
// (the OSD) instead, then goes back to whatever it was. A new notification does the same on
// the focused screen, showing it as a card, unless an OSD has the island: a key just pressed
// is the more direct feedback.
//
// When an app asks for elevated rights, the island on the focused screen becomes the password
// prompt, ahead of everything else, and holds the keyboard until it's answered or cancelled.
//
// The linter flags PanelWindow as not creatable: Quickshell's type info only lists its
// interface, and the creatable type is registered at runtime. The directive silences that line.
PanelWindow { // qmllint disable uncreatable-type
  id: root

  // Set by Variants: the ShellScreen this bar belongs to.
  required property ShellScreen modelData

  // The resting pill.
  readonly property int islandGap: 15          // space over the island, and the same under it
  readonly property int restHeight: 34
  readonly property int restMinWidth: 90
  readonly property int restPadding: Theme.s5

  // The open card.
  readonly property int openMinWidth: 654      // with media; without, the card hugs its content
  readonly property int openHeight: 150
  readonly property int openPadding: 26        // content inset from the card's edges
  readonly property int heroClockSize: 40      // the time, grown
  readonly property int heroDateGap: 14        // from the time's baseline to the date's capitals
  readonly property real heroScale: heroClockSize / Theme.fsClock

  // The open card's right column, top to bottom: the current track, a line that doubles as
  // its progress, and the workspaces. The track and the workspaces are centered
  // `columnRowOffset` above and below the card's middle. The track row is the taller of the
  // two, which made the column look top-heavy, so `columnDrop` lowers it all by a quarter of
  // the height difference.
  //
  // With no media the first two rows fade out and the workspaces glide to the center line,
  // driven by `mediaT`: 1 with media, 0 without.
  readonly property int columnWidth: 250
  readonly property int columnRowOffset: 18
  readonly property real columnDrop: Math.round((nowPlaying.implicitHeight - Theme.capsuleOpenHeight) / 4)

  property real mediaT: Media.active ? 1 : 0

  Behavior on mediaT {
    SpringMotion {}
  }

  // The OSD pill.
  readonly property int osdWidth: 300
  readonly property int osdPadding: Theme.s3

  readonly property bool showingOsd: !showingPolkit && Osd.active && Osd.screen === modelData.name

  // The notification card.
  readonly property int notificationWidth: 380
  readonly property int notificationPadding: Theme.s4

  // Not over the inbox: the notification is already in its list.
  readonly property bool showingNotification: !showingPolkit && !showingOsd && !showingInbox
    && Notifications.current !== null && Notifications.screen === modelData.name

  // The inbox, in place of the open card's content.
  readonly property int inboxWidth: 440
  readonly property int inboxPadding: Theme.s4

  property bool inbox: false
  readonly property bool showingInbox: inbox && open && !showingPolkit && !showingOsd

  // The password prompt.
  readonly property int polkitWidth: 420
  readonly property int polkitPadding: Theme.s5

  readonly property bool showingPolkit: Polkit.active && Polkit.screen === modelData.name

  // Something else has the island, so its own content steps aside.
  readonly property bool takenOver: showingPolkit || showingOsd || showingNotification

  // When something that had the island lets it go (a popup just clicked or closed, say),
  // pointing doesn't open the card for a moment, nor until the pointer has left the island if
  // it was still on it. Otherwise the card would open on its own, under a pointer that was
  // aiming at the popup.
  readonly property int hoverCooldown: 500     // ms
  property bool hoverSpent: false

  onTakenOverChanged: {
    if (takenOver)
      return;
    hoverSpent = hover.hovered;
    cooldown.restart();
  }

  Timer {
    id: cooldown
    interval: root.hoverCooldown
  }

  // Open while pointed at, or while pinned by a click.
  property bool pinned: false
  readonly property bool open: (hover.hovered && !hoverSpent && !cooldown.running) || pinned

  // Closing the card leaves the inbox too, so it opens on the card next time.
  onOpenChanged: {
    if (!open)
      inbox = false;
  }

  // The room the unread mark takes in the resting row, eased so the row makes way for it
  // smoothly.
  property real unreadSpan: unreadMark.wanted ? Theme.s3 + unreadMark.implicitWidth : 0

  Behavior on unreadSpan {
    SpringMotion {}
  }

  // 0 at rest, 1 open. Everything that travels between the two layouts is placed by mixing
  // its two positions with this, so one spring drives the whole change and nothing ever
  // animates toward a target that is itself moving.
  property real openT: open ? 1 : 0

  Behavior on openT {
    SpringMotion {}
  }

  screen: modelData
  WlrLayershell.namespace: "quickshell:bar"

  anchors {
    top: true
    left: true
    right: true
  }

  // As tall as the screen, so that while pinned (or while the password prompt is up) a click
  // anywhere can be caught. Otherwise the mask lets clicks outside the island through.
  implicitHeight: modelData.height
  color: "transparent"

  exclusionMode: ExclusionMode.Normal
  // Windows make room for the resting pill only; the open card covers them. Hyprland puts
  // its own outer gap after this zone, so that gap is taken off here, or the space under the
  // island would be bigger than the space over it.
  exclusiveZone: Math.max(0, islandGap * 2 + restHeight - HyprlandInstance.gapsOutTop)

  // The prompt takes every key while it's up, so typing can't reach the window behind it.
  WlrLayershell.keyboardFocus: showingPolkit ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  mask: Region {
    item: root.pinned || root.showingPolkit ? backdrop : island
  }

  // Catches clicks that miss the island while it's pinned or prompting.
  MouseArea {
    id: backdrop

    anchors.fill: parent
    enabled: root.pinned || root.showingPolkit
    // A click off the prompt cancels it rather than leaving it waiting.
    onClicked: {
      if (root.showingPolkit)
        Polkit.cancel();
      else
        root.pinned = false;
    }
  }

  Item {
    id: island

    // The pill hugs its row: workspaces, a gap, the time, then the unread mark if there is one.
    readonly property real restRowWidth: workspaces.restWidth + Theme.s5 + clock.implicitWidth + root.unreadSpan
    readonly property real restWidth: Math.max(root.restMinWidth, restRowWidth + 2 * root.restPadding)

    // The card fits the large clock and the bell (or the date, if longer) on the left and the
    // right column on the right.
    readonly property real heroWidth: Math.max(clock.implicitWidth * root.heroScale + Theme.s4 + inboxChip.implicitWidth,
      date.implicitWidth)

    // Nothing playing leaves only the workspaces on the right, and the card shrinks to suit.
    readonly property real mediaOpenWidth: Math.max(root.openMinWidth,
      heroWidth + Theme.s6 + root.columnWidth + 2 * root.openPadding)
    readonly property real bareOpenWidth: heroWidth + Theme.s6 + workspaces.openWidth + 2 * root.openPadding
    readonly property real openWidth: Media.active ? mediaOpenWidth : bareOpenWidth

    // The open width in motion between those two. `mediaT` moves on the same curve and
    // timing as the island's width does, so anything placed from this stays against the
    // card's edges while it resizes.
    readonly property real liveOpenWidth: Theme.mix(bareOpenWidth, mediaOpenWidth, root.mediaT)

    // The island's current height as a fraction from resting (0) to the open card (1).
    // The date, the track row and the progress line appear only near the top of that range,
    // so they come in once there's room and leave before the edge would cut them.
    //
    // `openT` is checked as well: the password prompt is taller than the card, and on its
    // way back down the height alone would bring them in for a moment.
    readonly property real sizeT: Theme.clamp((height - root.restHeight) / (root.openHeight - root.restHeight), 0, 1)
    readonly property real detailOpacity: Math.min(Theme.clamp((sizeT - 0.6) / 0.32, 0, 1),
      Theme.clamp((root.openT - 0.6) / 0.32, 0, 1))

    // Corner radius goes from the pill's to the card's with the island's current height, so
    // mid-animation the corners always suit the size it actually is.
    readonly property real cornerRadius: Math.min(height / 2, Theme.mix(Theme.rIsland, Theme.rIslandOpen,
      Theme.clamp((height - root.restHeight) / (2 * Theme.rIslandOpen - root.restHeight), 0, 1)))

    // Even widths keep the centered island on whole pixels, so its contents never shimmy.
    y: root.islandGap
    x: Math.round((parent.width - width) / 2)
    width: 2 * Math.round((root.showingPolkit ? root.polkitWidth
                          : root.showingOsd ? root.osdWidth
                          : root.showingNotification ? root.notificationWidth
                          : root.showingInbox ? root.inboxWidth
                          : root.open ? openWidth
                          : restWidth) / 2)
    height: root.showingPolkit ? polkitPrompt.implicitHeight + 2 * root.polkitPadding
          : root.showingOsd ? osd.current.implicitHeight + 2 * root.osdPadding
          : root.showingNotification ? notification.implicitHeight + 2 * root.notificationPadding
          : root.showingInbox ? inboxPage.implicitHeight + 2 * root.inboxPadding
          : root.open ? root.openHeight
          : root.restHeight

    Behavior on width {
      SpringMotion {}
    }
    Behavior on height {
      SpringMotion {}
    }

    // Drop-in entrance: fades in while sliding down from above.
    opacity: 0
    transform: Translate {
      id: entranceOffset
      y: -22
    }

    Component.onCompleted: entrance.start()

    ParallelAnimation {
      id: entrance

      NumberAnimation {
        target: island
        property: "opacity"
        to: 1
        duration: Theme.dur(Theme.dEnter)
        easing.type: Easing.OutCubic
      }
      SpringMotion {
        target: entranceOffset
        property: "y"
        to: 0
        duration: Theme.dur(Theme.dEnter)
      }
    }

    HoverHandler {
      id: hover

      onHoveredChanged: {
        if (!hovered)
          root.hoverSpent = false;
      }
    }

    Rectangle {
      id: fill

      anchors.fill: parent
      radius: island.cornerRadius
      color: Theme.base
      border.color: Theme.hairline
      border.width: 1
      antialiasing: true

      layer.enabled: true
      layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: Theme.shadow
        shadowBlur: Theme.shadowBlur
        shadowVerticalOffset: Theme.shadowY
        blurMax: Theme.shadowBlurMax
        autoPaddingEnabled: true
      }
    }

    // Clicking the island's background pins or unpins it. Being below the content, it
    // leaves clicks on the workspaces and buttons to them.
    MouseArea {
      anchors.fill: parent
      enabled: !root.takenOver
      onClicked: root.pinned = !root.pinned
    }

    // The island's own content, cut off at its edge while it changes size. Everything is
    // placed relative to the island's middle, which stays put, using the sizes it will end
    // at; that gives each item one fixed resting spot and one fixed open spot to blend.
    Item {
      id: content

      readonly property real centerX: width / 2
      readonly property real restLeft: centerX - island.restRowWidth / 2
      readonly property real openLeft: centerX - island.liveOpenWidth / 2 + root.openPadding
      readonly property real openRight: centerX + island.liveOpenWidth / 2 - root.openPadding

      // The open card's left column, centered as a block: the large time's capitals, the
      // gap, then the date's capitals.
      readonly property real heroCapHeight: clock.capHeight * root.heroScale
      readonly property real stackTop: (root.openHeight - heroCapHeight - root.heroDateGap - date.capHeight) / 2

      anchors.fill: parent
      clip: true

      // Fades out while the prompt, the OSD, a notification or the inbox is using the island.
      opacity: root.takenOver || root.showingInbox ? 0 : 1
      enabled: !root.takenOver && !root.showingInbox
      visible: opacity > 0

      Behavior on opacity {
        FadeMotion {}
      }

      // The open card's right column, top row and divider. Like the date, they hold their
      // place and fade in late.
      NowPlaying {
        id: nowPlaying

        x: Math.round(content.openRight - width)
        y: Math.round(root.openHeight / 2 - root.columnRowOffset + root.columnDrop - height / 2)
        width: root.columnWidth
        height: implicitHeight
        opacity: island.detailOpacity * Theme.clamp(root.mediaT, 0, 1)
        visible: opacity > 0
      }

      // Halfway down the gap from the album art to the workspaces.
      TrackProgress {
        x: Math.round(content.openRight - width)
        y: Math.round(root.openHeight / 2 + root.columnDrop
          + (nowPlaying.implicitHeight - Theme.capsuleOpenHeight) / 4 - height / 2)
        width: root.columnWidth
        height: implicitHeight
        opacity: island.detailOpacity * Theme.clamp(root.mediaT, 0, 1)
        visible: opacity > 0
      }

      // Resting, the workspaces are left of the time; open, they're at the right edge. Moving
      // them over would drag them across the clock, so they fade out in place, jump to the
      // other spot (turning from pills into dots) at the midpoint, and fade back in.
      Workspaces {
        id: workspaces

        readonly property bool openHome: root.openT > 0.5

        screen: root.modelData
        open: openHome
        width: implicitWidth
        height: implicitHeight
        x: Math.round(openHome ? content.openRight - width : content.restLeft)
        y: Math.round(openHome
          ? root.openHeight / 2 + (root.columnRowOffset + root.columnDrop) * root.mediaT - height / 2
          : (root.restHeight - height) / 2)
        opacity: Theme.clamp(Math.abs(root.openT - 0.5) * 2, 0, 1)
        visible: opacity > 0
      }

      // Scaled from its top-left corner, so it grows out from where it is placed.
      Clock {
        id: clock

        readonly property real restX: content.restLeft + workspaces.restWidth + Theme.s5
        readonly property real restY: (root.restHeight - implicitHeight) / 2
        readonly property real openY: content.stackTop - capTop * root.heroScale

        x: Math.round(Theme.mix(restX, content.openLeft, root.openT))
        y: Math.round(Theme.mix(restY, openY, root.openT))
        transformOrigin: Item.TopLeft
        scale: Theme.mix(1, root.heroScale, root.openT)
      }

      // The date, shown under the time in the open card and following it as it moves. It
      // appears only when the card is almost fully open and leaves soon after closing starts.
      StyledText {
        id: date

        x: clock.x
        y: Math.round(content.stackTop + content.heroCapHeight + root.heroDateGap - (baselineOffset - capHeight))
        text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
        color: Theme.inkDim
        opacity: island.detailOpacity
        visible: opacity > 0
      }

      // After the time in the resting pill. It fades as the card opens, where the bell by the
      // date takes over.
      UnreadMark {
        id: unreadMark

        x: Math.round(clock.restX + clock.implicitWidth + Theme.s3)
        y: Math.round((root.restHeight - height) / 2)
        opacity: (wanted ? 1 : 0) * Theme.clamp(1 - root.openT * 2, 0, 1)
        visible: opacity > 0

        Behavior on opacity {
          FadeMotion {}
        }
      }

      // The bell, after the large time and centered on its digits. Placed from the clock's
      // current position and scale, so it keeps to the time's side as the card opens.
      InboxChip {
        id: inboxChip

        x: Math.round(clock.x + clock.implicitWidth * clock.scale + Theme.s4)
        y: Math.round(clock.y + (clock.capTop + clock.capHeight / 2) * clock.scale - height / 2)
        width: implicitWidth
        height: implicitHeight
        opacity: island.detailOpacity
        visible: opacity > 0
        onClicked: {
          root.inbox = true;
          root.pinned = true;
        }
      }
    }

    // The OSD, centered and cut off at the island's edge, so the changing shape uncovers
    // it. There's a view for each kind, and the island takes the size of the one in use.
    Item {
      id: osd

      readonly property Item current: Osd.kind === Osd.Kind.Brightness ? brightnessOsd : volumeOsd

      anchors.fill: parent
      clip: true
      opacity: root.showingOsd ? 1 : 0
      visible: opacity > 0

      Behavior on opacity {
        FadeMotion {}
      }

      VolumeOsd {
        id: volumeOsd

        anchors.centerIn: parent
        width: root.osdWidth - 2 * root.osdPadding
        visible: osd.current === this
        shown: root.showingOsd && visible
      }

      BrightnessOsd {
        id: brightnessOsd

        anchors.centerIn: parent
        width: root.osdWidth - 2 * root.osdPadding
        visible: osd.current === this
        shown: root.showingOsd && visible
      }
    }

    // The notification card, centered and clipped like the OSD.
    Item {
      anchors.fill: parent
      clip: true
      opacity: root.showingNotification ? 1 : 0
      enabled: root.showingNotification
      visible: opacity > 0

      Behavior on opacity {
        FadeMotion {}
      }

      NotificationCard {
        id: notification

        anchors.centerIn: parent
        width: root.notificationWidth - 2 * root.notificationPadding
        height: implicitHeight
      }
    }

    // The inbox, clipped like the OSD and held to the top, so the list grows downward.
    Item {
      anchors.fill: parent
      clip: true
      opacity: root.showingInbox ? 1 : 0
      enabled: root.showingInbox
      visible: opacity > 0

      Behavior on opacity {
        FadeMotion {}
      }

      Inbox {
        id: inboxPage

        x: root.inboxPadding
        y: root.inboxPadding
        width: root.inboxWidth - 2 * root.inboxPadding
        height: implicitHeight
        onBack: root.inbox = false
      }
    }

    // The password prompt, centered and clipped like the OSD.
    Item {
      anchors.fill: parent
      clip: true
      opacity: root.showingPolkit ? 1 : 0
      enabled: root.showingPolkit
      visible: opacity > 0

      Behavior on opacity {
        FadeMotion {}
      }

      PolkitPrompt {
        id: polkitPrompt

        anchors.centerIn: parent
        width: root.polkitWidth - 2 * root.polkitPadding
        height: implicitHeight
        shown: root.showingPolkit
      }
    }
  }
}
