import Quickshell
import QtQuick
import qs.services.hyprland
import qs.services.session

// Test module (P5-008): creates KeyboardLayoutService and IdleInhibitService,
// whose IPC handlers exist only once something uses them.
Scope {
    readonly property string keyboard: KeyboardLayoutService.status
    readonly property bool awake: IdleInhibitService.active
}
