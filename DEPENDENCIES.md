# qs dependencies

Stowing this package links `~/.config/quickshell/{shell.qml,modules,components,services,theme,pam}`, plus a pywal16 template and hook: `~/.config/wal/templates/quickshell-colors.json` and `~/.config/wal/post-wal.d/00-quickshell.sh`. Install the following first.

This module is the desktop shell, built with Quickshell. `shell.qml` is the entry point; each feature is a folder under `modules/` that it loads. So far that is `modules/bar/`, one floating island per screen holding the Hyprland workspaces and the time (it opens into a card with a large clock, the date and what's playing on hover), `modules/osd/`, the volume or brightness level the island turns into when either changes, `modules/notifications/`, the card it turns into when a notification arrives and the inbox the open card turns into from its bell (also reachable as `qs ipc call notifications toggleDnd|clear|status`), `modules/polkit/`, the password prompt it turns into when an app asks for elevated rights, and `modules/lock/`, the lock screen (`qs ipc call lock lock` locks the session, which the `hyprland` module binds to `SUPER + Escape`; `qs ipc call lock preview` shows the screen in an ordinary window without locking, and Escape closes it), and `modules/shade/`, a black layer over every screen for the sleep fade, the logout fade and the idle dim (the `hyprland` module turns off Hyprland's layer animation for it, which would otherwise make it a wipe). `services/Idle.qml` handles idle: it dims the screens after 4 minutes, turns the displays off after 5 and locks after 8, unless an app asks the compositor not to idle. `services/Sleep.qml` fades the screens to black before the machine sleeps; after waking the black, with no cursor over it, stays until every screen is drawing frames smoothly again (half a second of smooth frames each, `components/WakeWatch.qml`; at least 2.5 s, since a monitor switched back on can take that long to show a picture, and 6 s at most), then fades in. A screen that still isn't drawing by then (the NVIDIA driver sometimes leaves one stuck after a wake) gets one reset of every monitor's mode through Hyprland's `force_renderer_reload`, still behind the black, and up to 4 s more. `qs ipc call sleep suspend` fades out and suspends without locking (the `hyprland` module binds it to `SUPER + SHIFT + L`); a sleep asked for any other way also locks the session first. `qs ipc call sleep preview` plays the fade out and back in without sleeping. `services/Session.qml` logs out (`qs ipc call session logout`, which the `hyprland` module binds to its logout keys): it asks every window to close with the desktop still in view, calls the logout off if an app opens a window of its own meanwhile (a save-changes question) or a window is still open after 6 s, and otherwise fades the screens to black, asks the programs Hyprland started to quit and exits Hyprland. `services/Logind.qml` hears logind's signals, so `loginctl lock-session` also locks. Design tokens (colors, spacing, type, motion) live in `theme/Theme.qml`, `components/` holds small building blocks shared across modules (text on the type scale, icons, and the spring and fade animations), and `services/` holds state and actions shared across modules, such as the Hyprland options the shell lays itself out around, the audio volume, monitor brightness, notifications (`services/Notifications.qml` is the notification server), polkit requests (`services/Polkit.qml` is the authentication agent) and the current media player (also reachable over IPC as `qs ipc call media togglePlaying|next|previous`, which the `hyprland` module binds to the media keys). The `hyprland` module starts the shell and points it at this repo's files; see [After stowing](#after-stowing).

## Required

| Dependency | Why | Install docs |
|---|---|---|
| Quickshell | Runs the shell. Tested on 0.3.2 | https://quickshell.org/docs/ |
| Hyprland >= 0.55 and the `hyprland` module | Workspaces come from Quickshell's Hyprland integration. Clicking a workspace sends `hl.dsp.focus(...)`, the Lua-config dispatch syntax from 0.55. `services/HyprlandInstance.qml` reads `general:gaps_out` with `hyprctl` at startup and after every `hyprctl reload`, so the space the shell reserves at the top of the screen stays right. The `hyprland` module's `modules/env.lua` sets `QS_CONFIG_PATH` and its `modules/autostarts.lua` runs `qs -d` | https://wiki.hypr.land/Getting-Started/Installation/ |
| Adwaita Sans (`adwaita-fonts`) | `fontDisplay` / `fontBody` in `theme/Theme.qml`. Without it Qt falls back to another sans and the clock's metrics change | https://gitlab.gnome.org/GNOME/adwaita-fonts |
| Material Symbols Rounded, variable (`ttf-material-symbols-variable`, AUR) | `components/Icon.qml` draws icons from it by name (`fontIcon` in `theme/Theme.qml`). The variable version is needed for the fill, weight and optical-size axes. Without it icons render as their names in plain text | https://github.com/google/material-design-icons |
| systemd (`busctl`, `systemd-inhibit`, logind) | `services/Media.qml` asks the player for its real position over D-Bus after a seek, to notice players that say they can seek and then ignore it (Firefox does on some pages). Without it a refused seek goes unnoticed and the bar shows the target instead of the real position. `services/Sleep.qml` holds a logind delay inhibitor with `systemd-inhibit`, so sleep waits (at most logind's `InhibitDelayMaxSec`, 5 s by default) for the lock and the fade to black | https://www.freedesktop.org/software/systemd/man/latest/systemd-inhibit.html |
| GLib (`gdbus`) | `services/Logind.qml` runs `gdbus monitor` to hear logind's signals: `PrepareForSleep`, which starts the lock and fade before sleep and the fade back in after waking, and this session's `Lock`. Without it sleep neither locks nor fades, and `loginctl lock-session` does nothing | https://docs.gtk.org/gio/ |
| PAM (`pam_unix`) | The lock screen checks the password with PAM, using this repo's `pam/lock` instead of the system's login stack. That file runs only `pam_unix`, so wrong passwords at the lock screen never trip `pam_faillock`; `pam_unix` still waits about two seconds after each wrong one | https://github.com/linux-pam/linux-pam |
| PipeWire and WirePlumber | `services/Audio.qml` reads the default output's volume and mute state through Quickshell's PipeWire integration, for the volume OSD | https://pipewire.org/ |

Install commands (copied from the linked docs for convenience; if they disagree, the linked docs win):

```sh
# Arch / CachyOS
sudo pacman -S --needed quickshell adwaita-fonts pipewire wireplumber
paru -S --needed ttf-material-symbols-variable   # AUR (any AUR helper)
```

The shell is the notification daemon: it takes the `org.freedesktop.Notifications` name on D-Bus. Another daemon (mako, dunst, swaync) can't run alongside it, and an installed one may still be started by D-Bus activation if something notifies before the shell is up, so uninstall it.

The shell is also the polkit authentication agent. Only one agent registers per session, so another one (hyprpolkitagent, polkit-gnome) must not be started; whichever registers first answers every request.

When several accounts can authorize (by default every member of `wheel`), polkit offers all of them and the agent asks for the first one's password, which may not be yours. Switching identities in the agent counts as a failed login in Quickshell 0.3.2, so the choice is made in polkit instead: `system/polkit-1/rules.d/49-admin-self.rules` makes polkit offer only the requester when they are in `wheel`. It is not stowed; install it with

```sh
sudo install -Dm644 system/polkit-1/rules.d/49-admin-self.rules /etc/polkit-1/rules.d/49-admin-self.rules
```

## Optional

| Dependency | Why | Install docs |
|---|---|---|
| qt6-declarative (`qmlls6`) | `scripts/lint` runs the QML language server over every file, the same check the editor shows. The `nvim` module uses the same server | https://doc.qt.io/qt-6/qtqml-tooling-qmlls.html |
| hyprlock | Only for recovery, if the lock screen fails while locked: started from a TTY (see below) to unlock the session. No config needed | https://wiki.hypr.land/Hypr-Ecosystem/hyprlock/ |
| awww | The lock screen shows each screen's wallpaper, blurred, and asks `awww query` which one that is. Without it the lock screen is a plain dark color | https://codeberg.org/LGFae/awww |
| ddcutil and the `i2c-dev` kernel module | Monitor brightness: `services/Brightness.qml` finds monitors with `ddcutil detect` and reads and sets brightness over DDC/CI. ddcutil's udev rule gives the logged-in user access to the monitors' I2C devices, so no group is needed. The monitor must have DDC/CI turned on in its own menu. The `hyprland` module binds the keys (`qs ipc call brightness adjust <percent>`). Without it the brightness keys do nothing | https://www.ddcutil.com/ |
| pywal16 and the theming repo's `wal` package | Colors. Each `wal` run renders `templates/quickshell-colors.json`, and the `00-quickshell.sh` hook writes it to `~/.config/quickshell/colors.json`: flat `"name": "#rrggbb"` pairs for `background`, `foreground`, `cursor` and `color0`–`color15`. `theme/Theme.qml` watches that file, so the shell restyles live. It is also the colors file other configs read directly (the `hyprland` module's `wal.lua`); the hook's name sorts first so it runs before their reload hooks. Without pywal16 the file is never written and the shell uses built-in colors | https://github.com/eylles/pywal16 |

## Verify

```sh
qs --version   # tested on 0.3.2
for c in qs hyprctl busctl; do command -v "$c" >/dev/null && echo "$c ok" || echo "$c MISSING"; done
fc-list | grep -q AdwaitaSans && echo "adwaita-fonts ok" || echo "adwaita-fonts MISSING"
fc-list | grep -q "Material Symbols Rounded" && echo "material symbols ok" || echo "material symbols MISSING"
wpctl get-volume @DEFAULT_AUDIO_SINK@   # prints the volume when PipeWire is running
test -f ~/.config/quickshell/colors.json && echo "colors ok" || echo "colors MISSING (run wal with -o ~/.config/wal/post-wal.sh)"
ddcutil detect --terse                  # optional: lists each monitor that answers DDC/CI
```

## After stowing

- Quickshell runs from the real files in this repo, not the links in `~/.config/quickshell`. Its hot reload misses editor saves (write to a temp file, then rename) made through per-file links, so the `hyprland` module's `modules/env.lua` follows the link and sets `QS_CONFIG_PATH` to this folder. Every `qs` command reads it, including `qs kill` and `qs ipc`. Terminals opened before that change don't have it: open a new one.
- For the QML language server, create an empty `.config/quickshell/.qmlls.ini` here. Quickshell only manages that file when it already exists, and replaces it with a link to its generated config on the next start. It is gitignored and never stowed.
- To check every QML file the way the editor does, run `scripts/lint` (from anywhere). It prints each warning as `file:line:column: message` and exits non-zero if there are any. `scripts/` is never stowed.
- For brightness, load `i2c-dev` now and at every boot (once per machine, outside the repo):

  ```sh
  sudo pacman -S --needed ddcutil
  sudo modprobe i2c-dev
  echo i2c-dev | sudo tee /etc/modules-load.d/i2c-dev.conf
  ```

- If the lock screen ever stops answering while the session is locked, unlock from a TTY (Ctrl+Alt+F3, then log in). The `hyprland` module sets `misc:allow_session_lock_restore`, so another locker can take over a lock whose owner is gone:

  ```sh
  pkill -x qs                                                  # if qs is still running
  hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("hyprlock")'  # unlock with hyprlock, then Ctrl+Alt+F1 back
  hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("qs -d")'     # start the shell again
  ```

- Each machine also needs the `hyprland` module's quiet-console setting (`system/sysctl.d/20-quiet-console.conf` there; see its After stowing). Without it the NVIDIA driver's errors on waking from sleep print as text over the screens, on top of the shell's black. It is a kernel setting, so it is installed once per machine, not per user, and it is not stowed.
- If a screen stays black after waking even after the shell's reset, run this from the screen that works (or a TTY, with `--instance 0`):

  ```sh
  hyprctl dispatch 'hl.dsp.force_renderer_reload()'
  ```

- In a running session, start or restart the shell with:

  ```sh
  qs kill; qs -d
  ```
