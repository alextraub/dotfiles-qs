import QtQuick
import Quickshell
import "../../components/"
import "../../theme/"

// The time, with each character in its own cell so a digit can change on its own: the old
// digit lifts away and fades while the new one comes up from underneath, the way an iPhone
// lock screen does it. Cells whose character didn't change stay still.
Item {
  id: root

  property string format: "HH:mm"

  readonly property string time: Qt.formatDateTime(clock.date, format)
  readonly property alias date: clock.date

  // Where the digits' ink sits in the box, for lining the time up by its capitals.
  readonly property real capTop: metrics.ascent - metrics.capitalHeight
  readonly property real capHeight: metrics.capitalHeight

  // How wide the time will be when every cell is done changing. The cells animate their own
  // widths, but this is all the island is told, so it resizes once toward a value that holds
  // still rather than following one that changes every frame. Measured the way the cells
  // measure themselves (FontMetrics comes out narrower for this font).
  implicitWidth: settledWidth.advanceWidth
  implicitHeight: metrics.height

  SystemClock {
    id: clock
    precision: root.format.includes("s") ? SystemClock.Seconds : SystemClock.Minutes
  }

  FontMetrics {
    id: metrics
    font: Theme.fontClock
  }

  TextMetrics {
    id: settledWidth
    font: Theme.fontClock
    text: root.time
  }

  // A model entry for each character, edited in place rather than replaced. Cells therefore
  // stay alive from tick to tick, a new digit arrives as a changed `character`, and only that
  // cell animates. Handing the Repeater a fresh array on every tick would recreate them all.
  ListModel {
    id: characters
  }

  onTimeChanged: syncCharacters()
  Component.onCompleted: syncCharacters()

  function syncCharacters() {
    for (let i = 0; i < time.length; i++) {
      if (i < characters.count)
        characters.setProperty(i, "character", time[i]);
      else
        characters.append({ character: time[i] });
    }
    if (characters.count > time.length)
      characters.remove(time.length, characters.count - time.length);
  }

  Row {
    Repeater {
      model: characters
      delegate: RollingChar {}
    }
  }

  // A cell for one character. It is as wide as its glyph (the font is proportional, so a
  // "1" is narrow), and when the glyph changes the width eases to the new one.
  component RollingChar: Item {
    id: cell

    required property string character

    // False until the first glyph is in place, so a new cell appears as it is instead of
    // rolling in from blank and growing from zero width.
    property bool ready: false

    width: advance.advanceWidth
    height: lineMetrics.height
    clip: true                              // hides the digits outside the cell mid-change

    TextMetrics {
      id: advance
      font: Theme.fontClock
      text: cell.character
    }

    FontMetrics {
      id: lineMetrics
      font: Theme.fontClock
    }

    Behavior on width {
      enabled: cell.ready
      SpringMotion {}
    }

    Component.onCompleted: {
      incoming.text = character;
      ready = true;
    }

    onCharacterChanged: {
      if (!ready || incoming.text === character)
        return;
      outgoing.text = incoming.text;
      incoming.text = character;
      roll.restart();
    }

    // Set imperatively (not bound to `character`), so the handler above still sees the
    // old glyph when the character changes.
    Glyph {
      id: incoming
    }

    Glyph {
      id: outgoing
      opacity: 0
    }

    ParallelAnimation {
      id: roll

      readonly property real travel: cell.height * 0.6

      // The new digit comes up into the cell,
      SpringMotion { target: incoming; property: "y"; from: roll.travel; to: 0 }
      FadeMotion { target: incoming; property: "opacity"; from: 0; to: 1 }
      // and the old one leaves through the top.
      SpringMotion { target: outgoing; property: "y"; from: 0; to: -roll.travel }
      FadeMotion { target: outgoing; property: "opacity"; from: 1; to: 0 }
    }
  }

  component Glyph: Text {
    anchors.horizontalCenter: parent.horizontalCenter
    font: Theme.fontClock
    color: Theme.inkPrimary
    renderType: Text.QtRendering            // smooth sub-pixel motion while rolling
  }
}
