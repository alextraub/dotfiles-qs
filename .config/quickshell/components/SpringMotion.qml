import QtQuick
import "../theme/"

// Movement (position, size, scale) with a little bounce at the end. Put it in a Behavior
// (`Behavior on x { SpringMotion {} }`) or give it a target and property.
NumberAnimation {
  duration: Theme.dur(Theme.dSpring)
  easing.type: Easing.Bezier
  easing.bezierCurve: Theme.springBezier
}
