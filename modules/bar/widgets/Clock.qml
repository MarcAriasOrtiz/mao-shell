pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.timer
import "clockLogic.js" as Logic

// Clock widget for the bars. It uses Quickshell's SystemClock, which ticks
// with the format's precision (minutes, or seconds when the format shows
// them), so there is no polling timer here.
//
// Settings:
//   format - Qt date/time format, default "HH:mm" (24-hour). Validated by
//            clockLogic.js; an invalid format falls back to the default and
//            logs a warning.
//   weather - true (default): the weather card in its panel; false leaves
//            it to the "weather" widget.
//   timer  - true (default): the timer and stopwatch in its panel and their
//            time next to the hour; false leaves them to the "timer" widget.
// On a vertical bar each group is shown on its own line.
//
// Panel (COMPONENT_SPECS.md §16.2): hovering shows the time with seconds, the
// date, the month calendar, the weather card and the timer and stopwatch
// (TimerCard); a click pins it. While the timer or the stopwatch runs (or is
// paused), its time is shown after the hour (the timer's first). Its seconds
// clock only runs while the panel exists, and opening it asks for no data.
TextLabel {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        Row {
            spacing: ThemeService.spacingLg

            Column {
                spacing: ThemeService.spacingSm

                SystemClock {
                    id: panelClock

                    precision: SystemClock.Seconds
                }

                TextLabel {
                    font.pixelSize: Math.round(ThemeService.textSizeXl * 1.6)
                    mono: true
                    text: panelClock.date.toLocaleString(TranslationService.locale, "HH:mm:ss")
                }

                TextLabel {
                    size: "lg"
                    text: {
                        const t = panelClock.date.toLocaleString(TranslationService.locale, "dddd");
                        return t.charAt(0).toLocaleUpperCase() + t.slice(1);
                    }
                }

                TextLabel {
                    tone: "muted"
                    text: panelClock.date.toLocaleString(TranslationService.locale, TranslationService.dateFormat)
                    bottomPadding: ThemeService.spacing
                }

                CalendarView {}
            }

            Rectangle {
                visible: root.withWeather
                width: 1
                height: parent.height
                color: ThemeService.border
            }

            WeatherCard {
                visible: root.withWeather
            }

            Rectangle {
                visible: root.withTimer
                width: 1
                height: parent.height
                color: ThemeService.border
            }

            TimerCard {
                visible: root.withTimer
            }
        }
    }

    readonly property var checked: Logic.validateFormat(root.settings?.format)
    readonly property string formatted: clock.date.toLocaleString(TranslationService.locale, root.checked.format)
    readonly property bool withWeather: root.settings?.weather !== false
    readonly property bool withTimer: root.settings?.timer !== false
    readonly property string counting: root.withTimer ? TimerService.shownTime : ""

    text: {
        const time = root.vertical ? Logic.verticalText(root.formatted) : root.formatted;
        if (root.counting === "")
            return time;
        return root.vertical ? `${time}\n${Logic.verticalText(root.counting)}` : `${time} · ${root.counting}`;
    }
    mono: true
    horizontalAlignment: Text.AlignHCenter
    Accessible.name: `${clock.date.toLocaleDateString(TranslationService.locale, Locale.LongFormat)}, ${root.formatted}`
        + (root.counting === "" ? "" : `, ${TranslationService.tr("timer.left", { time: root.counting })}`)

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
