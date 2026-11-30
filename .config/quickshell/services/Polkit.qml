pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Polkit

// Answers polkit's requests for authentication. When an app needs admin rights, polkitd
// sends the request to this agent, and the island on the focused screen asks for a
// password. The shell never judges the password: `flow.submit()` passes it on and polkitd
// says yes or no.
//
// A session can have a single agent. If another agent (hyprpolkitagent, polkit-gnome) was
// running first, it keeps getting the requests and this one never sees any.
Singleton {
  id: root

  // The request being answered, null between requests.
  //
  // The linter can't resolve the agent's `flow`: Quickshell's type info names its type
  // "AuthFlow" without the namespace it registers it under, a gap in Quickshell's type info.
  // The directive silences that line.
  readonly property AuthFlow flow: agent.flow // qmllint disable unresolved-type
  readonly property bool active: agent.isActive && flow !== null

  property string screen: ""                   // connector name of the screen it shows on

  function submit(password: string) {
    if (flow?.isResponseRequired)
      flow.submit(password);
  }

  // Polkit counts a cancelled request as denied, so the app doesn't get the rights.
  function cancel() {
    flow?.cancelAuthenticationRequest();
  }

  PolkitAgent {
    id: agent

    onAuthenticationRequestStarted: root.screen = Hyprland.focusedMonitor?.name ?? ""
  }
}
