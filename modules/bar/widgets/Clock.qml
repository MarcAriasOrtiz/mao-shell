import Quickshell
import QtQuick
import qs.components.text
import qs.services.theme
import "clockLogic.js" as Logic

// Clock widget for the bars. It uses Quickshell's SystemClock, which ticks
// with the format's precision (minutes, or seconds when the format shows
// them), so there is no polling timer here.
//
// Settings:
//   format - Qt date/time format, default "HH:mm" (24-hour). Validated by
//            clockLogic.js; an invalid format falls back to the default and
//            logs a warning.
// On a vertical bar each group is shown on its own line.
//
// Panel: hovering shows the full date and the time with seconds (information
// only); a click pins it. Its seconds clock only runs while the panel exists.
TextLabel {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        Column {
            spacing: ThemeService.spacingSm

            SystemClock {
                id: panelClock

                precision: SystemClock.Seconds
            }

            TextLabel {
                size: "xl"
                text: Qt.formatDateTime(panelClock.date, "dddd")
            }

            TextLabel {
                size: "lg"
                text: Qt.formatDateTime(panelClock.date, "d MMMM yyyy")
            }

            TextLabel {
                tone: "muted"
                mono: true
                text: Qt.formatDateTime(panelClock.date, "HH:mm:ss")
            }
        }
    }

    readonly property var checked: Logic.validateFormat(root.settings?.format)
    readonly property string formatted: Qt.formatDateTime(clock.date, root.checked.format)

    text: root.vertical ? Logic.verticalText(root.formatted) : root.formatted
    mono: true
    horizontalAlignment: Text.AlignHCenter
    Accessible.name: Qt.formatDateTime(clock.date, "dddd d MMMM, HH:mm")

    SystemClock {
        id: clock

        precision: Logic.showsSeconds(root.checked.format) ? SystemClock.Seconds : SystemClock.Minutes
    }

    LoggingCategory {
        id: log
        name: "mao.modules.bar.clock"
        defaultLogLevel: LoggingCategory.Info
    }

    // The rejected format last reported, so each one is logged once.
    property string reportedError: ""

    function reportFormat() {
        if (root.checked.error === "" || root.checked.error === root.reportedError)
            return;
        root.reportedError = root.checked.error;
        console.warn(log, `${root.checked.error}; using "${root.checked.format}"`);
    }

    onCheckedChanged: root.reportFormat()
    Component.onCompleted: root.reportFormat()
}
