pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Design tokens. Written as constants until there is a settings UI to tune them.
//
// Colors come from the shell's colors file, ~/.config/quickshell/colors.json, and nowhere
// else. pywal16 writes it on every `wal` run (this repo's wal template and post-wal.d hook),
// and it is watched, so a new scheme restyles the shell live. Until the file exists, the
// defaults below are used.
Singleton {
  id: root

  // ── palette ─────────────────────────────────────────────────────────────────────────────

  FileView {
    path: `${Quickshell.env("HOME")}/.config/quickshell/colors.json`
    watchChanges: true
    onFileChanged: reload()

    // The linter reports this as an incomplete type: Quickshell's type info names the
    // property's type `FileViewAdapter` but registers it as `qs::io::FileViewAdapter`, so the
    // two never match. JsonAdapter is a FileViewAdapter, and this works at runtime. The
    // adapter is declared outside the FileView so `scheme` stays in this file's scope.
    adapter: scheme // qmllint disable unresolved-type missing-type
  }

  // The colors file's slots, as flat "name": "#rrggbb" pairs. The defaults are Wisteria
  // Dusk, the committed scheme, for when the file isn't there yet.
  JsonAdapter {
    id: scheme

    property string background: "#131318"
    property string foreground: "#e7e2e3"
    property string cursor: "#e7e2e3"
    property string color0: "#42424d"
    property string color1: "#f17070"
    property string color2: "#94e997"
    property string color3: "#f5d983"
    property string color4: "#81b7fd"
    property string color5: "#bb92e9"
    property string color6: "#55cee1"
    property string color7: "#cdc6cc"
    property string color8: "#68666c"
    property string color9: "#ea89a1"
    property string color10: "#9ff8a5"
    property string color11: "#caaf59"
    property string color12: "#cdd0fe"
    property string color13: "#feaddb"
    property string color14: "#89edd7"
    property string color15: "#fffeff"
  }

  readonly property color background: scheme.background
  readonly property color foreground: scheme.foreground

  // ── hues ────────────────────────────────────────────────────────────────────────────────

  // The scheme's colors by name, in the terminal order the slots follow. Components ask
  // for a hue or a role below, never a slot number.
  readonly property color red: scheme.color1
  readonly property color green: scheme.color2
  readonly property color yellow: scheme.color3
  readonly property color blue: scheme.color4
  readonly property color magenta: scheme.color5
  readonly property color cyan: scheme.color6
  readonly property color grayDark: scheme.color8
  readonly property color grayLight: scheme.color7

  // ── roles ───────────────────────────────────────────────────────────────────────────────

  // The shell's one accent: active workspaces, focus rims, progress, the main button. The
  // magenta slot, which is purple in Wisteria Dusk and is also Hyprland's border accent.
  readonly property color accent: magenta
  readonly property color onAccent: luminance(accent) > 0.55 ? "#0b0b0b" : "#f6f6f6"

  // States, kept for what they mean: success, caution, failure, and plain information.
  readonly property color good: green
  readonly property color warn: yellow
  readonly property color bad: red
  readonly property color info: blue

  // ── surfaces ────────────────────────────────────────────────────────────────────────────

  // A light scheme is one whose foreground is the darker of the two, whatever its colors.
  readonly property bool isLight: luminance(background) > luminance(foreground)

  // How far the shell's neutrals lean toward the accent, 0 (plain grays) to 1. Text never
  // leans, so it reads the same on any scheme; fills, rims and surfaces do, which is what
  // makes the island look like part of the scheme rather than gray on black.
  readonly property real tint: 0.35

  // The neutral every fill and rim is made from: the foreground, leaning toward the accent.
  readonly property color neutral: mixColor(foreground, accent, tint)

  // Behind everything. Dark schemes get black with a trace of the accent in it, light ones
  // the scheme's own background.
  readonly property color base: isLight ? background : Qt.tint("#000000", alpha(accent, tint * 0.08))

  // Ink is the foreground at an alpha; fills and rims are the neutral at an alpha. Both work
  // on either polarity.
  readonly property color inkPrimary: foreground
  readonly property color inkDim: alpha(foreground, 0.55)
  readonly property color inkFaint: alpha(foreground, 0.50)
  readonly property color fillLow: alpha(neutral, 0.08)       // hover plates
  readonly property color fillHigh: alpha(neutral, 0.13)
  readonly property color hairline: alpha(neutral, 0.18)      // 1px borders and dividers

  // A raised surface inside the island (a placeholder tile, the password field): the base
  // lifted a few percent toward the neutral.
  readonly property color surfaceOverlay: Qt.tint(base, alpha(neutral, 0.08))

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

  // Color `a` at t = 0, `b` at t = 1, blended channel by channel in between.
  function mixColor(a: color, b: color, t: real): color {
    return Qt.rgba(mix(a.r, b.r, t), mix(a.g, b.g, t), mix(a.b, b.b, t), mix(a.a, b.a, t));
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
