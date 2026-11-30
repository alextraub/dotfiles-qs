import QtQuick
import "../../services/"

// The brightness OSD: the level line fed from the Osd service, with a sun that fills in as
// the screen gets brighter.
OsdLevel {
  icon: {
    switch (Osd.intensity) {
    case Osd.Intensity.Off:
      return "brightness_empty";
    case Osd.Intensity.Low:
      return "brightness_low";
    default:
      return "brightness_high";
    }
  }
  level: Osd.level
}
