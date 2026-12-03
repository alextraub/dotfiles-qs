import QtQuick
import QtQuick.Effects
import "../../components/"
import "../../services/"
import "../../theme/"
import "../bar/"

// What one screen shows while locked. The wallpaper, blurred and darkened, fills the screen.
// At the top, where the bar's island rests, a small pill holds a padlock and the number of
// unread notifications. In the middle: a large clock, the date, and the password field. At
// the bottom: suspend, restart and shut down. Restart and shut down ask for a second click.
//
// It fades in over the black of the lock surface, and fades out once the password is
// accepted. In a preview, Escape closes it and the power buttons do nothing.
Item {
  id: root

  property string screenName: ""
  property bool preview: false

  readonly property int islandGap: 15          // the pill sits where the bar's island rests
  readonly property int pillHeight: 34
  readonly property int clockSize: 104
  readonly property real clockScale: clockSize / Theme.fsClock
  readonly property int fieldWidth: 320
  readonly property int powerButtonSize: 44
  readonly property int powerGap: 48           // from the bottom edge to the power buttons
  readonly property int armTime: 3000          // ms a restart or shut down waits for its second click

  // What the power row is waiting on a second click for: "", "reboot" or "poweroff".
  property string armed: ""

  readonly property string wallpaper: Lock.wallpapers[screenName] ?? ""

  function power(action: string): void {
    if (preview)
      return;
    if (action === "suspend")
      Lock.suspend();
    else if (action === "reboot")
      Lock.reboot();
    else
      Lock.powerOff();
  }

  function arm(action: string): void {
    if (armed === action) {
      armed = "";
      power(action);
      return;
    }
    armed = action;
    disarm.restart();
  }

  Timer {
    id: disarm
    interval: root.armTime
    onTriggered: root.armed = ""
  }

  Connections {
    target: Lock

    function onRejected(): void {
      field.text = "";
      field.wobble();
      field.focusInput();
    }
  }

  Component.onCompleted: {
    HyprlandInstance.refreshCapsLock();
    Qt.callLater(() => field.focusInput());
  }

  // Everything fades together: in when it appears, out once the password is accepted.
  opacity: 0
  states: State {
    name: "shown"
    when: !Lock.leaving

    PropertyChanges {
      root.opacity: 1
    }
  }
  transitions: Transition {
    NumberAnimation {
      property: "opacity"
      duration: Theme.dur(Lock.leaving ? Lock.leaveDuration : Theme.dEnter)
      easing.type: Easing.OutCubic
    }
  }

  // Under the wallpaper, and all there is when it can't be loaded.
  Rectangle {
    anchors.fill: parent
    color: Theme.base
  }

  Image {
    id: picture

    anchors.fill: parent
    source: root.wallpaper !== "" ? `file://${root.wallpaper}` : ""
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    visible: false                             // drawn through the blur below
  }

  MultiEffect {
    anchors.fill: parent
    source: picture
    visible: picture.status === Image.Ready
    blurEnabled: true
    blur: 1
    blurMax: 48
    brightness: -0.18
  }

  // Keeps the text readable over a bright wallpaper.
  Rectangle {
    anchors.fill: parent
    color: Theme.alpha(Theme.base, 0.35)
  }

  // The pill at the top: a padlock, and the unread count when there's any.
  Rectangle {
    anchors.horizontalCenter: parent.horizontalCenter
    y: root.islandGap
    width: pillRow.implicitWidth + 2 * Theme.s4
    height: root.pillHeight
    radius: height / 2
    color: Theme.base
    border.color: Theme.hairline
    border.width: 1

    Row {
      id: pillRow

      anchors.centerIn: parent
      spacing: Theme.s3

      Icon {
        anchors.verticalCenter: parent.verticalCenter
        name: "lock"
        filled: true
        size: 16
        color: Theme.accent
      }

      Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        visible: Notifications.unread > 0

        Icon {
          anchors.verticalCenter: parent.verticalCenter
          name: "notifications"
          filled: true
          size: 15
          color: Theme.inkDim
        }

        StyledText {
          anchors.verticalCenter: parent.verticalCenter
          anchors.verticalCenterOffset: capCenterOffset
          variant: StyledText.Variant.Caption
          font.weight: Theme.wSemiBold
          color: Theme.inkDim
          text: Notifications.unread
        }
      }
    }
  }

  // The middle: the clock, the date, then the field and a line under it for what went wrong.
  Column {
    anchors.centerIn: parent
    spacing: Theme.s5

    Column {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Theme.s2

      // Scaled up from the bar's clock, so the digits roll the same way.
      Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: clock.implicitWidth * root.clockScale
        height: clock.implicitHeight * root.clockScale

        Clock {
          id: clock

          transformOrigin: Item.TopLeft
          scale: root.clockScale
        }
      }

      StyledText {
        anchors.horizontalCenter: parent.horizontalCenter
        variant: StyledText.Variant.Title
        color: Theme.inkDim
        text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
      }
    }

    Column {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Theme.s2

      PasswordField {
        id: field

        width: root.fieldWidth
        placeholder: Lock.checking ? "Checking…" : "Password"
        error: Lock.error !== ""
        busy: Lock.checking || Lock.leaving
        onAccepted: Lock.submit(text)
        onEscaped: {
          if (root.preview)
            Lock.endPreview();
          else
            text = "";
        }
        onTextChanged: {
          if (text !== "")
            Lock.error = "";
        }
      }

      // Holds its height when empty, so the field doesn't move when a message comes or goes.
      StyledText {
        anchors.horizontalCenter: parent.horizontalCenter
        height: implicitHeight
        variant: StyledText.Variant.Caption
        color: Theme.bad
        text: Lock.error || " "
      }
    }
  }

  // Suspend, restart, shut down.
  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: root.powerGap
    spacing: Theme.s4

    IconButton {
      name: "mode_standby"
      size: root.powerButtonSize
      iconSize: 22
      color: Theme.inkDim
      tooltip: "Suspend"
      onClicked: root.power("suspend")
    }

    IconButton {
      name: "restart_alt"
      size: root.powerButtonSize
      iconSize: 22
      color: root.armed === "reboot" ? Theme.bad : Theme.inkDim
      tooltip: root.armed === "reboot" ? "Click again to restart" : "Restart"
      onClicked: root.arm("reboot")
    }

    IconButton {
      name: "power_settings_new"
      size: root.powerButtonSize
      iconSize: 22
      color: root.armed === "poweroff" ? Theme.bad : Theme.inkDim
      tooltip: root.armed === "poweroff" ? "Click again to shut down" : "Shut down"
      onClicked: root.arm("poweroff")
    }
  }

  StyledText {
    anchors.left: parent.left
    anchors.bottom: parent.bottom
    anchors.margins: Theme.s5
    variant: StyledText.Variant.Caption
    color: Theme.inkFaint
    text: "Preview · Esc to close"
    visible: root.preview
  }
}
