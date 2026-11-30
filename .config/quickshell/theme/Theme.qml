pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Design tokens. Written as constants until there is a settings UI to tune them.
//
// Colors come from pywal (~/.cache/wal/colors.json) and nowhere else. The file is watched, so
// running `wal` restyles the shell live. The defaults below only show until the file loads.
Singleton {
  id: root

  // ── palette (pywal) ─────────────────────────────────────────────────────────────────────

  FileView {
    path: `${Quickshell.env("HOME")}/.cache/wal/colors.json`
    watchChanges: true
    onFileChanged: reload()

    // The linter reports this as an incomplete type: Quickshell's type info names the
    // property's type `FileViewAdapter` but registers it as `qs::io::FileViewAdapter`, so the
    // two never match. JsonAdapter is a FileViewAdapter, and this works at runtime. The
    // adapter is declared outside the FileView so `wal` stays in this file's scope.
    adapter: wal // qmllint disable unresolved-type missing-type
  }

  // The two sections of pywal's colors.json, as named types so the linter knows their fields.
  component WalSpecial: JsonObject {
    property string background: "#131318"
    property string foreground: "#e7e2e3"
  }

  component WalColors: JsonObject {
    property string color1: "#f17070"
    property string color2: "#94e997"
    property string color3: "#f5d983"
    property string color6: "#55cee1"
  }

  JsonAdapter {
    id: wal

    property WalSpecial special: WalSpecial {}
    property WalColors colors: WalColors {}
  }

  readonly property color background: wal.special.background
  readonly property color foreground: wal.special.foreground

  // The one accent every colored thing wears.
  readonly property color accent: wal.colors.color6
  readonly property color onAccent: luminance(accent) > 0.55 ? "#0b0b0b" : "#f6f6f6"

  readonly property color good: wal.colors.color2
  readonly property color warn: wal.colors.color3
  readonly property color bad: wal.colors.color1

  // ── surfaces ────────────────────────────────────────────────────────────────────────────

  // A light scheme is one whose foreground is the darker of the two, whatever its colors.
  readonly property bool isLight: luminance(background) > luminance(foreground)

  // Behind everything: pure black for dark schemes, the scheme's own background for light.
  readonly property color base: isLight ? background : "#000000"

  // Ink and flat fills are the foreground at an alpha, so they work on either polarity.
  readonly property color inkPrimary: foreground
  readonly property color inkDim: alpha(foreground, 0.55)
  readonly property color inkFaint: alpha(foreground, 0.50)
  readonly property color fillLow: alpha(foreground, 0.08)    // hover plates
  readonly property color fillHigh: alpha(foreground, 0.13)
  readonly property color hairline: alpha(foreground, 0.15)   // 1px borders and dividers

  // A raised surface inside the island (a placeholder tile, say): the base lifted a few
  // percent toward the foreground.
  readonly property color surfaceOverlay: Qt.tint(base, alpha(foreground, 0.066))

  // Floating surfaces get one soft shadow beneath them; that is the only depth in the shell.
  readonly property color shadow: Qt.rgba(0, 0, 0, 0.63)
  readonly property real shadowBlur: 1.0
  readonly property int shadowY: 8
  readonly property int shadowBlurMax: 74

  // ── shape ───────────────────────────────────────────────────────────────────────────────

  readonly property int rSm: 10
  readonly property int rMd: 14
  readonly property int rLg: 18
  readonly property int rPill: 999
  readonly property int rIsland: 25          // the resting pill
  readonly property int rIslandOpen: 33      // the open card

  // ── spacing (4px unit) ──────────────────────────────────────────────────────────────────

  readonly property int s1: 4
  readonly property int s2: 8
  readonly property int s3: 12
  readonly property int s4: 16
  readonly property int s5: 24
  readonly property int s6: 32

  // ── type ────────────────────────────────────────────────────────────────────────────────

  // Adwaita Sans: GNOME's Inter derivative. Display is for numerals and data, body for
  // everything else.
  readonly property string fontDisplay: "Adwaita Sans"
  readonly property string fontBody: "Adwaita Sans"

  // The scale is relative to one base size, so changing `fontSize` resizes everything.
  readonly property int fontSize: 15
  readonly property int fsDisplay: Math.round(fontSize * 2.4)
  readonly property int fsTitle: Math.round(fontSize * 1.35)
  readonly property int fsHeader: Math.round(fontSize * 1.2)   // menu and section headers
  readonly property real headerTracking: -0.4                  // headers sit a little tighter
  readonly property int fsBody: fontSize
  readonly property int fsLabel: Math.round(fontSize * 0.9)
  readonly property int fsCaption: Math.round(fontSize * 0.78)
  readonly property int fsClock: fontSize + 2

  readonly property int wRegular: 400
  readonly property int wMedium: 500
  readonly property int wSemiBold: 600

  readonly property font fontClock: Qt.font({
    family: fontDisplay,
    pixelSize: fsClock,
    weight: wSemiBold
  })

  // ── icons ───────────────────────────────────────────────────────────────────────────────

  // Material Symbols, a variable font: icons are named by ligature ("volume_up", "wifi").
  readonly property string fontIcon: "Material Symbols Rounded"
  readonly property int iconSize: 20

  // ── workspace capsules ──────────────────────────────────────────────────────────────────

  readonly property real capsuleWidth: 7
  readonly property real capsuleHeight: 12
  readonly property real capsuleGap: 5
  readonly property real capsuleActiveExtraWidth: 10   // capsules after the active one shift by this
  readonly property real capsuleActiveScale: 1.3
  // In the open card they are round dots, a little larger and further apart.
  readonly property real capsuleOpenWidth: 9
  readonly property real capsuleOpenHeight: 9
  readonly property real capsuleOpenGap: 7

  // ── motion ──────────────────────────────────────────────────────────────────────────────

  readonly property bool reducedMotion: false
  readonly property real bounce: 0.40          // overshoot, from none (0) to the most (1)

  readonly property int dFast: 150             // hover, color
  readonly property int dEffects: 180          // opacity
  readonly property int dSpring: 420           // position, size, scale
  readonly property int dEnter: Math.round(dSpring * 1.5)
  readonly property int stagger: Math.round(dSpring * 0.225)

  // Movement may overshoot a little; opacity may not. Opacity can't go past 0 or 1, so an
  // overshooting fade would stop dead at the end instead of easing in.
  readonly property var springBezier: springCurve(1.0 - bounce * 0.5)
  readonly property var effectsBezier: springCurve(1.0)

  function dur(ms: int): int {
    return reducedMotion ? 0 : ms;
  }

  // ── helpers ─────────────────────────────────────────────────────────────────────────────

  // `a` at t = 0, `b` at t = 1, and the straight line between (and beyond, for springs).
  function mix(a: real, b: real, t: real): real {
    return a + (b - a) * t;
  }

  function clamp(x: real, low: real, high: real): real {
    return Math.max(low, Math.min(high, x));
  }

  function alpha(c: color, a: real): color {
    return Qt.rgba(c.r, c.g, c.b, a);
  }

  function luminance(c: color): real {
    return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
  }

  // An easing curve shaped like a spring settling, for Easing.Bezier: the spring's motion
  // from 0 to 1, sampled and joined up as cubic pieces. `zeta` sets how damped it is. At 1
  // it arrives without passing the target; below 1 it passes it and comes back, and 0.72 is
  // close to how iOS moves.
  //
  // 8 pieces, no more: with shorter pieces Qt crashed solving curves that overshoot (seen at
  // 10 to 12 pieces).
  function springCurve(zeta: real): var {
    const segments = 8;
    const z = Math.max(0.4, Math.min(1.0, zeta));
    const w = 6.5 / z;                                  // settles to ~0.1% by t = 1
    const under = z < 0.999;
    const wd = under ? w * Math.sqrt(1 - z * z) : 0;    // damped frequency
    const k = under ? z * w / wd : 0;

    const value = t => under
      ? 1 - Math.exp(-z * w * t) * (Math.cos(wd * t) + k * Math.sin(wd * t))
      : 1 - (1 + w * t) * Math.exp(-w * t);
    const slope = t => under
      ? (w * w / wd) * Math.exp(-z * w * t) * Math.sin(wd * t)
      : w * w * t * Math.exp(-w * t);

    // One cubic per sample interval, its handles a third of the way along each slope.
    const h = 1 / segments;
    const points = [];
    for (let i = 0; i < segments; i++) {
      const last = i === segments - 1;
      const t0 = i * h;
      const t1 = last ? 1 : (i + 1) * h;
      const y0 = value(t0);
      const y1 = last ? 1 : value(t1);                // land exactly on 1
      const s0 = slope(t0);
      const s1 = last ? 0 : slope(t1);
      points.push(t0 + h / 3, y0 + s0 * h / 3,
                  t1 - h / 3, y1 - s1 * h / 3,
                  t1, y1);
    }
    return points;
  }
}
