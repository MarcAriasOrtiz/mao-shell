import Quickshell
import QtQuick
import qs.services.applications
import qs.services.system

// Test module (P4-017): creates PowerService and BrightnessService, whose IPC
// handlers exist only once something uses them, and reports the settings
// applications found.
Scope {
    readonly property string power: PowerService.status
    readonly property string brightness: BrightnessService.status
    readonly property int settingsApps: ApplicationService.settingsApps.length
}
