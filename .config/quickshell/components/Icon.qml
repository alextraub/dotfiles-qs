import QtQuick
import "../theme/"

// A Material Symbols icon, named by its ligature ("volume_up", "wifi", "bluetooth"); browse
// names at https://fonts.google.com/icons. Drawn as text, so it takes `color` like text. The
// box is a square of `size`, with the glyph centered, so icons line up like images.
Item {
  id: root

  property string name
  property real size: Theme.iconSize
  property bool filled: false
  property int weight: 400              // 100–700: match the stroke to the text beside it
  property alias color: glyph.color

  implicitWidth: size
  implicitHeight: size

  Text {
    id: glyph

    anchors.centerIn: parent
    text: root.name
    color: Theme.inkPrimary
    font.family: Theme.fontIcon
    font.pixelSize: root.size
    // Qt's own glyph renderer leaves holes in filled icons (FILL 1 glyphs overlap their own
    // outlines); the native rasterizer fills them properly.
    renderType: Text.NativeRendering
    // Fill, weight, grade and optical size. Optical size tracks the pixel size, held to
    // the 20–48 range the font has, so small icons keep the heavier strokes made for them.
    font.variableAxes: ({
      "FILL": root.filled ? 1 : 0,
      "wght": root.weight,
      "GRAD": 0,
      "opsz": Math.max(20, Math.min(48, root.size))
    })
  }
}
