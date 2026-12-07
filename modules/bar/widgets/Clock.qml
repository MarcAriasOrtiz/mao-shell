pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.timer
import qs.services.weather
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
// Joined to the weather (setting weather.withClock, P5-007): WeatherBadge
// before the hour and the weather card in the panel.
// Joined to the timer (setting timer.withClock, P5-022): TimerBadge without
// its icon before the hour (after the weather), only while the timer or the stopwatch runs or is
// paused (a click pauses or resumes it, a right click pins the panel), and
// the timer card in the panel.
//
// Panel (COMPONENT_SPECS.md §16.2): hovering shows the time with seconds, the
// date, the month calendar and, joined, the weather and timer cards; a
// click pins it. Its seconds
// clock only runs while the panel exists, and opening it asks for no data.
Item {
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
    readonly property bool withWeather: WeatherService.withClock
    readonly property bool withTimer: TimerService.withClock
    // The id its panel is named after (WidgetHost), for the badge's right click.
    property string widgetId: ""

    width: row.implicitWidth
    height: row.implicitHeight

    Grid {
        id: row

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        WeatherBadge {
            visible: root.withWeather
            vertical: root.vertical
        }

        TimerBadge {
            visible: root.withTimer && TimerService.shownTime !== ""
            icon: false
            vertical: root.vertical
            onOpenPanel: PanelService.toggle(root.widgetId, root.screenScope?.name ?? "")
        }

        TextLabel {
            text: root.vertical ? Logic.verticalText(root.formatted) : root.formatted
            mono: true
            horizontalAlignment: Text.AlignHCenter
            Accessible.name: `${clock.date.toLocaleDateString(TranslationService.locale, Locale.LongFormat)}, ${root.formatted}`
        }
    }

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
