import Quickshell
import QtQuick
import qs.services.timer

// Test module (P5-022): creates TimerService, whose IPC handler exists only
// once something uses it.
Scope {
    readonly property string timer: TimerService.timerState
}
