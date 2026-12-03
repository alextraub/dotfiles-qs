import Quickshell
import "./modules/bar/"
import "./modules/lock/"
import "./modules/shade/"

// Entry point. Each feature lives in modules/<name> and is instantiated here.
ShellRoot {
  // A bar for every screen. Variants creates and destroys them as screens are plugged in
  // and removed.
  Variants {
    model: Quickshell.screens
    Bar {}
  }

  LockScreen {}

  Shade {}
}
