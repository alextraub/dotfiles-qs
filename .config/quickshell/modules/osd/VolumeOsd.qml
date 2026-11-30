import QtQuick
import "../../services/"

// The volume OSD: the level line fed from the Osd service, with a speaker icon that loses its
// waves as the volume drops and is struck through when muted.
OsdLevel {
  icon: {
    switch (Osd.intensity) {
    case Osd.Intensity.Off:
      return "volume_off";
    case Osd.Intensity.Low:
      return "volume_down";
    default:
      return "volume_up";
    }
  }
  level: Osd.level
  muted: Osd.muted
}
