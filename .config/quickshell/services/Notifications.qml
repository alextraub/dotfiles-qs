pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Notifications

// The notification server. Incoming notifications wait in line and take turns on the
// focused screen's island for a few seconds each; one stays while the pointer is on it.
// Nothing is kept afterwards: there is no history yet.
Singleton {
  id: root

  readonly property int timeout: 5000          // ms a notification stays up
  readonly property int criticalTimeout: 10000

  // Waiting to show, oldest first. The first one is up.
  property list<Notification> queue: []
  readonly property Notification current: queue.length > 0 ? queue[0] : null

  property string screen: ""                   // connector name of the screen it shows on

  // Set by the island while the pointer is over the notification.
  property bool held: false

  // The notification that's up, left alone: its time ran out.
  function expire() {
    current?.expire();
  }

  // The notification that's up, opened: runs its default action when it has one (most
  // open the app on the message), then closes it.
  function open() {
    const notification = current;
    if (!notification)
      return;
    for (const action of notification.actions) {
      if (action.identifier === "default") {
        action.invoke();
        break;
      }
    }
    notification.dismiss();
  }

  // The notification that's up, closed without opening.
  function dismiss() {
    current?.dismiss();
  }

  onCurrentChanged: {
    if (!current)
      return;
    screen = Hyprland.focusedMonitor?.name ?? "";
    restartTimer();
  }

  onHeldChanged: restartTimer()

  function restartTimer() {
    if (!current || held) {
      expiry.stop();
      return;
    }
    expiry.interval = current.urgency === NotificationUrgency.Critical ? criticalTimeout : timeout;
    expiry.restart();
  }

  Timer {
    id: expiry
    onTriggered: root.expire()
  }

  NotificationServer {
    // Plain text bodies and the app's icon or an image; a click opens the default action.
    bodySupported: true
    bodyMarkupSupported: false
    imageSupported: true
    actionsSupported: true
    keepOnReload: false

    onNotification: notification => {
      // Tracked until it closes, however that happens (timeout, click, or the app taking
      // it back); it then leaves the queue.
      notification.tracked = true;
      notification.closed.connect(() => {
        root.queue = root.queue.filter(queued => queued !== notification);
      });
      root.queue = root.queue.concat([notification]);
    }
  }
}
