pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications

// The notification server. Incoming notifications wait in line and take turns on the
// focused screen's island for a few seconds each; one stays while the pointer is on it.
//
// Taking its turn doesn't end a notification: once its time is up, or it's hidden, it stays
// in the history (the island's inbox) until it's dismissed, cleared, or taken back by its
// app. Apps can mark one as transient, and those are let go after their turn instead.
//
// A notification is unread until it's clicked in the inbox. Only unread ones are counted.
//
// Do not disturb skips the turn: new notifications go straight to the history. Critical ones
// still show. The setting is saved, so it lasts across restarts.
Singleton {
  id: root

  readonly property int timeout: 5000          // ms a notification stays up
  readonly property int criticalTimeout: 10000
  readonly property int historyLimit: 100      // past this, the oldest are let go

  // Every notification still open, newest first.
  //
  // The linter doesn't know `values`: Quickshell's type info leaves it off the model type,
  // though every model has it at runtime.
  readonly property var history: server.trackedNotifications.values.slice().reverse() // qmllint disable missing-property
  readonly property int count: history.length

  // Waiting to show, oldest first. The first one is up.
  property list<Notification> queue: []
  readonly property Notification current: queue.length > 0 ? queue[0] : null

  property string screen: ""                   // connector name of the screen it shows on

  // Set by the island while the pointer is over the notification.
  property bool held: false

  property alias dnd: settings.dnd

  // When each notification arrived (ms since the epoch), by id. The server doesn't record
  // it. Kept across reloads, like the notifications themselves.
  property var arrivals: ({})

  onArrivalsChanged: kept.arrivals = JSON.stringify(arrivals)

  // The ids of the notifications that have been read, each mapped to true.
  property var reads: ({})

  onReadsChanged: kept.reads = JSON.stringify(reads)

  readonly property int unread: history.filter(notification => isUnread(notification)).length

  function isUnread(notification: var): bool {
    return notification !== null && !reads[notification.id];
  }

  function markRead(notification: var): void {
    if (isUnread(notification))
      reads = Object.assign({}, reads, { [notification.id]: true });
  }

  // What to draw for a notification: its text, and an image it carries (a sender's avatar,
  // album art), else its app's icon. The image's source is a name in the icon theme, a
  // path or a URL, or failing those, the icon of its desktop entry.
  //
  // `photo` says whether the image is a picture rather than an icon. Some senders pass an
  // icon-theme name as the image too (notify-send -i does), which is still an icon.
  // Quickshell hands those over as "image://icon/<name>"; an image given as a file path
  // comes as "image://icon//<path>", and image data as its own URL.
  function faceOf(notification: var): var {
    if (!notification)
      return { app: "", summary: "", body: "", image: "", photo: false };
    const image = notification.image;
    return {
      app: notification.appName,
      summary: notification.summary,
      body: notification.body,
      image: image !== "" ? image : iconFor(notification),
      photo: image !== "" && !/^image:\/\/icon\/[^/]/.test(image)
    };
  }

  function iconFor(notification: var): string {
    const icon = notification.appIcon !== ""
      ? notification.appIcon
      : DesktopEntries.byId(notification.desktopEntry)?.icon ?? "";
    if (icon === "")
      return "";
    if (icon.startsWith("/"))
      return `file://${icon}`;
    if (icon.includes("://"))
      return icon;
    return Quickshell.iconPath(icon, true);
  }

  // How long ago a notification arrived, shortest form: "now", "4m", "2h", "3d". Empty if
  // the time isn't known. Read against `now`, which moves every half minute.
  function age(notification: var): string {
    const at = arrivals[notification?.id] ?? 0;
    if (at === 0)
      return "";
    const minutes = Math.floor((now - at) / 60000);
    if (minutes < 1)
      return "now";
    if (minutes < 60)
      return `${minutes}m`;
    if (minutes < 60 * 24)
      return `${Math.floor(minutes / 60)}h`;
    return `${Math.floor(minutes / (60 * 24))}d`;
  }

  property real now: Date.now()

  // Brings `now` up to date at once, for a view that's just come up.
  function tick(): void {
    now = Date.now();
  }

  Timer {
    interval: 30000
    repeat: true
    running: true
    onTriggered: root.tick()
  }

  // Closes a notification for good, taking it out of the history. Without an argument, the
  // one that's up.
  function dismiss(notification: var): void {
    (notification ?? current)?.dismiss();
  }

  function clear(): void {
    for (const notification of history)
      notification.dismiss();
  }

  // Takes the notification that's up off the island, leaving it in the history: its time
  // is up, or it was hidden.
  function hide(): void {
    const notification = current;
    if (!notification)
      return;
    queue = queue.filter(queued => queued !== notification);
    if (notification.transient)
      notification.expire();
  }

  onCurrentChanged: {
    if (!current)
      return;
    screen = Hyprland.focusedMonitor?.name ?? "";
    restartTimer();
  }

  onHeldChanged: restartTimer()

  function restartTimer(): void {
    if (!current || held) {
      expiry.stop();
      return;
    }
    expiry.interval = current.urgency === NotificationUrgency.Critical ? criticalTimeout : timeout;
    expiry.restart();
  }

  Timer {
    id: expiry
    onTriggered: root.hide()
  }

  // A JS object can't cross into the reloaded config, so the maps go across as JSON.
  PersistentProperties {
    id: kept
    reloadableId: "notifications"

    property string arrivals: "{}"
    property string reads: "{}"

    onLoaded: {
      root.arrivals = JSON.parse(arrivals);
      root.reads = JSON.parse(reads);
    }
  }

  FileView {
    path: Quickshell.statePath("notifications.json")
    watchChanges: false
    // Saved whenever do not disturb changes, and written out the first time.
    onAdapterUpdated: writeAdapter()
    onLoadFailed: error => {
      if (error === FileViewError.FileNotFound)
        writeAdapter();
    }

    // The linter can't match the adapter's type; see the note in Theme.qml.
    adapter: settings // qmllint disable unresolved-type missing-type
  }

  JsonAdapter {
    id: settings

    property bool dnd: false
  }

  NotificationServer {
    id: server

    // Plain text bodies and the app's icon or an image. No actions: nothing here runs them,
    // so apps aren't told they can send any.
    bodySupported: true
    bodyMarkupSupported: false
    imageSupported: true
    actionsSupported: false
    // The history outlives a reload of the shell's config.
    keepOnReload: true

    onNotification: notification => {
      // Tracked (kept in the history) until it closes, however that happens; it also leaves
      // the queue then, in case it was still waiting.
      notification.tracked = true;
      root.arrivals = Object.assign({}, root.arrivals, { [notification.id]: Date.now() });
      notification.closed.connect(() => {
        root.queue = root.queue.filter(queued => queued !== notification);
        const arrivals = Object.assign({}, root.arrivals);
        delete arrivals[notification.id];
        root.arrivals = arrivals;
        if (root.reads[notification.id]) {
          const reads = Object.assign({}, root.reads);
          delete reads[notification.id];
          root.reads = reads;
        }
      });

      if (root.count > root.historyLimit)
        root.history[root.count - 1].expire();

      if (!root.dnd || notification.urgency === NotificationUrgency.Critical)
        root.queue = root.queue.concat([notification]);
    }
  }

  // `qs ipc call notifications <function>`
  IpcHandler {
    target: "notifications"

    function toggleDnd(): void {
      root.dnd = !root.dnd;
    }

    function clear(): void {
      root.clear();
    }

    // The counts and settings, as JSON, for scripts and status bars.
    function status(): string {
      return JSON.stringify({ count: root.count, unread: root.unread, dnd: root.dnd,
        arrivals: root.history.map(notification => root.arrivals[notification.id] ?? null) });
    }
  }
}
