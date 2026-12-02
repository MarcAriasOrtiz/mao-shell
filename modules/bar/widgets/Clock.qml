import Quickshell
import QtQuick
import qs.components.text
import qs.services.config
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
                text: panelClock.date.toLocaleString(TranslationService.locale, "dddd")
            }

            TextLabel {
                size: "lg"
                text: panelClock.date.toLocaleString(TranslationService.locale, TranslationService.dateFormat)
            }

            TextLabel {
                tone: "muted"
                mono: true
                text: panelClock.date.toLocaleString(TranslationService.locale, "HH:mm:ss")
            }
        }
    }

    readonly property var checked: Logic.validateFormat(root.settings?.format)
    readonly property string formatted: clock.date.toLocaleString(TranslationService.locale, root.checked.format)

    text: root.vertical ? Logic.verticalText(root.formatted) : root.formatted
    mono: true
    horizontalAlignment: Text.AlignHCenter
    Accessible.name: `${clock.date.toLocaleDateString(TranslationService.locale, Locale.LongFormat)}, ${root.formatted}`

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
