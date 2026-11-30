import QtQuick
import Quickshell.Services.Polkit
import "../../components/"
import "../../services/"
import "../../theme/"

// What the island shows when an app asks for admin rights. It quotes the request exactly as
// polkit words it, with the action's id under it, so the person typing can see which action
// they are allowing and an app can't dress one action up as another. Below that: the
// password, then Cancel and Confirm. Return confirms and Escape cancels.
//
// A rejected password empties the field and wobbles it. A Caps Lock icon shows in the field
// while Caps Lock is on.
//
// `shown` is set while the prompt is visible; becoming visible empties the field and focuses it.
Item {
  id: root

  enum Phase {
    Typing,                                    // polkit wants a password
    Checking                                   // a password is with polkit
  }

  property bool shown: false

  readonly property AuthFlow flow: Polkit.flow

  // A Phase. QML declares enum-valued properties as int.
  readonly property int phase: (flow?.isResponseRequired ?? true) ? PolkitPrompt.Phase.Typing
                                                                  : PolkitPrompt.Phase.Checking

  // One line under the field: a rejected password, or whatever polkit has to add.
  readonly property string note: (flow?.supplementaryMessage ?? "") !== "" ? flow.supplementaryMessage
                               : (flow?.failed ?? false) ? "Wrong password, try again"
                               : ""
  readonly property bool noteIsError: (flow?.supplementaryMessage ?? "") !== ""
    ? flow.supplementaryIsError
    : flow?.failed ?? false

  // Whose password it is, from the request.
  //
  // The linter can't resolve `selectedIdentity`: Quickshell's type info leaves its Identity
  // type out entirely, a gap in Quickshell's type info. The directive silences that line.
  readonly property string identity: flow?.selectedIdentity?.displayName ?? "" // qmllint disable unresolved-type

  readonly property int badgeSize: 40
  readonly property int fieldHeight: 40

  implicitHeight: column.implicitHeight

  onShownChanged: {
    field.text = "";
    if (!shown)
      return;
    HyprlandInstance.refreshCapsLock();
    Qt.callLater(() => field.forceActiveFocus());
  }

  // The field's placeholder: polkit's own label ("Password:") minus the colon, falling back
  // to "Password", plus whose it is.
  function placeholder(): string {
    if (phase === PolkitPrompt.Phase.Checking)
      return "Checking…";
    const label = String(flow?.inputPrompt ?? "").replace(/:\s*$/, "") || "Password";
    return identity !== "" ? `${label} for ${identity}` : label;
  }

  function confirm() {
    if (phase !== PolkitPrompt.Phase.Typing || field.text === "")
      return;
    Polkit.submit(field.text);
    field.text = "";
  }

  Connections {
    target: root.flow

    function onAuthenticationFailed() {
      field.text = "";
      wobble.restart();
      field.forceActiveFocus();
    }
  }

  Column {
    id: column

    width: parent.width
    spacing: Theme.s4

    // The request: a lock badge, then the title over polkit's message and the action's id.
    Item {
      width: parent.width
      height: Math.max(root.badgeSize, request.implicitHeight)

      Rectangle {
        id: badge

        anchors.left: parent.left
        anchors.top: parent.top
        width: root.badgeSize
        height: root.badgeSize
        radius: width / 2
        color: Theme.fillHigh

        Icon {
          anchors.centerIn: parent
          name: "lock"
          filled: true
          color: Theme.accent
        }
      }

      Column {
        id: request

        anchors.left: badge.right
        anchors.leftMargin: Theme.s3
        anchors.right: parent.right
        spacing: 2

        StyledText {
          width: parent.width
          variant: StyledText.Variant.Label
          font.weight: Theme.wSemiBold
          text: "Permission needed"
        }

        StyledText {
          width: parent.width
          variant: StyledText.Variant.Label
          color: Theme.inkDim
          wrapMode: Text.Wrap
          textFormat: Text.PlainText
          text: root.flow?.message || "An app is asking for admin rights."
        }

        StyledText {
          width: parent.width
          variant: StyledText.Variant.Caption
          color: Theme.inkFaint
          elide: Text.ElideMiddle
          textFormat: Text.PlainText
          text: root.flow?.actionId ?? ""
          visible: text !== ""
        }
      }
    }

    Column {
      width: parent.width
      spacing: Theme.s2

      // The password. The outline turns accent while typing and red after a rejection.
      Rectangle {
        id: fieldBox

        // 0 → 1 over a wobble; the field swings side to side, less each time.
        property real wobbleT: 1

        width: parent.width
        height: root.fieldHeight
        radius: height / 2
        color: Theme.surfaceOverlay
        border.width: 1
        border.color: root.noteIsError ? Theme.bad
                    : field.activeFocus ? Theme.accent
                    : Theme.hairline

        transform: Translate {
          x: 8 * Math.sin(fieldBox.wobbleT * 6 * Math.PI) * (1 - fieldBox.wobbleT)
        }

        Behavior on border.color {
          ColorAnimation { duration: Theme.dur(Theme.dFast) }
        }

        NumberAnimation {
          id: wobble

          target: fieldBox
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
          name: root.phase === PolkitPrompt.Phase.Checking ? "hourglass_top" : "key"
          size: 18
          color: root.noteIsError ? Theme.bad : Theme.inkDim
        }

        Icon {
          id: capsIcon

          anchors.right: parent.right
          anchors.rightMargin: Theme.s3
          anchors.verticalCenter: parent.verticalCenter
          name: "keyboard_capslock"
          size: 18
          color: Theme.inkFaint                // matches the placeholder
          opacity: HyprlandInstance.capsLock ? 1 : 0

          Behavior on opacity {
            FadeMotion {}
          }
        }

        TextInput {
          id: field

          anchors.left: key.right
          anchors.leftMargin: Theme.s2
          anchors.right: capsIcon.left
          anchors.rightMargin: Theme.s2
          anchors.verticalCenter: parent.verticalCenter
          enabled: root.phase === PolkitPrompt.Phase.Typing
          clip: true
          echoMode: (root.flow?.responseVisible ?? false) ? TextInput.Normal : TextInput.Password
          passwordCharacter: "•"
          color: Theme.inkPrimary
          selectionColor: Theme.alpha(Theme.accent, 0.4)
          font.family: Theme.fontBody
          font.pixelSize: Theme.fsBody
          onAccepted: root.confirm()
          Keys.onEscapePressed: Polkit.cancel()
          // Hyprland reports no Caps Lock changes, but while the prompt is up it gets every
          // key, Caps Lock included, so it asks again on each release of it.
          Keys.onReleased: event => {
            if (event.key === Qt.Key_CapsLock)
              HyprlandInstance.refreshCapsLock();
          }

          StyledText {
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.inkFaint
            text: root.placeholder()
            visible: field.text === ""
          }
        }
      }

      StyledText {
        width: parent.width
        leftPadding: Theme.s3
        variant: StyledText.Variant.Caption
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        color: root.noteIsError ? Theme.bad : Theme.inkDim
        text: root.note
        visible: text !== ""
      }
    }

    Row {
      anchors.right: parent.right
      spacing: Theme.s2

      PromptButton {
        text: "Cancel"
        onClicked: Polkit.cancel()
      }

      PromptButton {
        text: "Confirm"
        primary: true
        enabled: root.phase === PolkitPrompt.Phase.Typing && field.text !== ""
        onClicked: root.confirm()
      }
    }
  }

  // A rounded text button. The main one is filled with the accent, the other is a faint fill
  // that strengthens under the pointer.
  component PromptButton: Rectangle {
    id: button

    property alias text: label.text
    property bool primary: false

    signal clicked()

    width: label.implicitWidth + 2 * Theme.s4
    height: 32
    radius: height / 2
    color: primary ? Theme.accent : mouse.containsMouse ? Theme.fillHigh : Theme.fillLow
    opacity: enabled ? 1 : 0.4

    Behavior on color {
      ColorAnimation { duration: Theme.dur(Theme.dFast) }
    }
    Behavior on opacity {
      FadeMotion {}
    }

    StyledText {
      id: label

      anchors.centerIn: parent
      anchors.verticalCenterOffset: capCenterOffset
      variant: StyledText.Variant.Label
      font.weight: Theme.wSemiBold
      color: button.primary ? Theme.onAccent : Theme.inkPrimary
    }

    MouseArea {
      id: mouse

      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: button.clicked()
    }
  }
}
