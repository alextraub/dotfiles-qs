import QtQuick
import "../services/"
import "../theme/"

// A pill-shaped password field: a key on the left, the typed characters as dots, and a Caps
// Lock icon on the right while Caps Lock is on. The outline turns accent while the field has
// focus and red while `error` is set. `busy` swaps the key for an hourglass and stops typing.
// `wobble()` swings it side to side, less each time, for a rejected password.
//
// Return emits `accepted`; Escape emits `escaped`.
Rectangle {
  id: root

  property alias text: input.text
  property string placeholder: "Password"
  property bool error: false
  property bool busy: false
  property bool showText: false                // echo the characters (some PAM prompts aren't secret)

  signal accepted()
  signal escaped()

  // 0 → 1 over a wobble.
  property real wobbleT: 1

  function wobble(): void {
    wobbleAnimation.restart();
  }

  function focusInput(): void {
    input.forceActiveFocus();
  }

  implicitHeight: 40
  radius: height / 2
  color: Theme.surfaceOverlay
  border.width: 1
  border.color: error ? Theme.bad
              : input.activeFocus ? Theme.accent
              : Theme.hairline

  transform: Translate {
    x: 8 * Math.sin(root.wobbleT * 6 * Math.PI) * (1 - root.wobbleT)
  }

  Behavior on border.color {
    ColorAnimation { duration: Theme.dur(Theme.dFast) }
  }

  NumberAnimation {
    id: wobbleAnimation

    target: root
    property: "wobbleT"
    from: 0
    to: 1
    duration: Theme.dur(Theme.dSpring)
  }

  Icon {
    id: key

    anchors.left: parent.left
    anchors.leftMargin: Theme.s3
    anchors.verticalCenter: parent.verticalCenter
    name: root.busy ? "hourglass_top" : "key"
    size: 18
    color: root.error ? Theme.bad : Theme.inkDim
  }

  Icon {
    id: capsIcon

    anchors.right: parent.right
    anchors.rightMargin: Theme.s3
    anchors.verticalCenter: parent.verticalCenter
    name: "keyboard_capslock"
    size: 18
    color: Theme.inkFaint                      // matches the placeholder
    opacity: HyprlandInstance.capsLock ? 1 : 0

    Behavior on opacity {
      FadeMotion {}
    }
  }

  TextInput {
    id: input

    anchors.left: key.right
    anchors.leftMargin: Theme.s2
    anchors.right: capsIcon.left
    anchors.rightMargin: Theme.s2
    anchors.verticalCenter: parent.verticalCenter
    enabled: !root.busy
    clip: true
    echoMode: root.showText ? TextInput.Normal : TextInput.Password
    passwordCharacter: "•"
    color: Theme.inkPrimary
    selectionColor: Theme.alpha(Theme.accent, 0.4)
    font.family: Theme.fontBody
    font.pixelSize: Theme.fsBody
    onAccepted: root.accepted()
    Keys.onEscapePressed: root.escaped()
    // Hyprland reports no Caps Lock changes, but the field gets every key while it has
    // focus, Caps Lock included, so it asks again on each release of it.
    Keys.onReleased: event => {
      if (event.key === Qt.Key_CapsLock)
        HyprlandInstance.refreshCapsLock();
    }

    StyledText {
      anchors.verticalCenter: parent.verticalCenter
      color: Theme.inkFaint
      text: root.placeholder
      visible: input.text === ""
    }
  }
}
