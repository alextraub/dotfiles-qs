import QtQuick
import "../theme/"

// Text on the shell's type scale. Pick a role with `variant` (StyledText.Variant.Body by default);
// color defaults to primary ink, and any font or color set at the call site still wins.
//
// To center a single line on something by its capitals rather than its box (the box carries
// room for descenders, so box-centered text sits a little high next to icons and controls):
//
//   StyledText {
//     anchors.verticalCenter: parent.verticalCenter
//     anchors.verticalCenterOffset: capCenterOffset
//   }
Text {
  id: root

  enum Variant {
    Display,      // large numerals and data
    Title,
    Header,       // menu and section headers: tighter letter-spacing
    Body,
    Label,
    Caption
  }

  property int variant: StyledText.Variant.Body   // a StyledText.Variant

  readonly property real capHeight: metrics.capitalHeight

  // How far to move the box so the capitals' center lands where the box's center would.
  readonly property real capCenterOffset: height / 2 - (baselineOffset - metrics.capitalHeight / 2)

  color: Theme.inkPrimary
  font.family: variant === StyledText.Variant.Display ? Theme.fontDisplay : Theme.fontBody
  font.pixelSize: {
    switch (variant) {
    case StyledText.Variant.Display:
      return Theme.fsDisplay;
    case StyledText.Variant.Title:
      return Theme.fsTitle;
    case StyledText.Variant.Header:
      return Theme.fsHeader;
    case StyledText.Variant.Label:
      return Theme.fsLabel;
    case StyledText.Variant.Caption:
      return Theme.fsCaption;
    default:
      return Theme.fsBody;
    }
  }
  font.weight: variant === StyledText.Variant.Display || variant === StyledText.Variant.Title || variant === StyledText.Variant.Header
    ? Theme.wMedium
    : Theme.wRegular
  font.letterSpacing: variant === StyledText.Variant.Header ? Theme.headerTracking : 0

  // Glyphs snapped to the pixel grid: crisper at UI sizes than Qt's own rasterizer. Text that
  // moves by fractions of a pixel (like the clock's rolling digits) should not use this.
  renderType: Text.NativeRendering

  FontMetrics {
    id: metrics
    font: root.font
  }
}
