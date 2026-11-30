import QtQuick
import "../theme/"

// A fade. It eases in without overshooting: opacity stops at 0 and 1, so a fade that tried
// to pass them would end with a jolt.
NumberAnimation {
  duration: Theme.dur(Theme.dEffects)
  easing.type: Easing.Bezier
  easing.bezierCurve: Theme.effectsBezier
}
