pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.services.hyprland

// "Keep this change?" (P5-031): while a display change is on trial
// (MonitorService), a question with the seconds left in the middle of the
// monitor that changed, above everything, whatever is open. It is a surface
// of its own and not a panel, so it is there whoever asked for the change.
Scope {
    id: root

    readonly property var trial: MonitorService.trial

    // By URL, so this module also loads without Wayland layer surfaces
    // (headless tests).
    LazyLoader {
        active: root.trial !== null && root.trial.phase !== "ending"
        source: Qt.resolvedUrl("DisplayPromptWindow.qml")
    }
}
