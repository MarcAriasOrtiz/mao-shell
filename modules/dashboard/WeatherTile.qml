pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.weather
import "../bar/widgets/clockLogic.js" as Clock

// Dashboard tile (P5-024): the current weather. 1×1: icon and temperature;
// 1×2: also the condition and today's range, stacked; 2×1: with details;
// 2×2: and the next hours (or days: option `forecast`) below; 4×1: beside it.
// A click opens the weather card as a subpanel.
DashboardBlock {
    id: root

    readonly property var forecast: WeatherService.weather
    readonly property bool byDay: root.options.forecast === "days"

    icon: "weather-partly"
    title: TranslationService.tr("weather.title")
    onClicked: PanelService.openSubpanel("weather")

    Grid {
        width: parent.width
        columns: root.cells.width >= 4 ? 2 : 1
        columnSpacing: ThemeService.spacingLg
        rowSpacing: ThemeService.spacingMd
        verticalItemAlignment: Grid.AlignVCenter
        visible: root.forecast !== null

        Grid {
            columns: root.size === "tall" ? 1 : 3
            spacing: ThemeService.spacingMd
            horizontalItemAlignment: Grid.AlignHCenter

            Icon {
                name: root.forecast?.current.icon ?? "unknown"
                size: root.size === "small" ? "lg" : "xl"
            }

            TextLabel {
                font.pixelSize: Math.round(ThemeService.textSizeXl * (root.size === "small" ? 1.1 : 1.4))
                mono: true
                text: `${root.forecast?.current.temperature ?? ""}${WeatherService.units}`
            }

            Column {
                visible: root.size !== "small"

                TextLabel {
                    text: TranslationService.tr(`weather.condition.${root.forecast?.current.condition ?? "unknown"}`)
                }

                TextLabel {
                    visible: root.forecast?.today != null
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr("weather.maxMin", { max: `${root.forecast?.today?.max}°`, min: `${root.forecast?.today?.min}°` })
                }

                TextLabel {
                    size: "sm"
                    tone: "muted"
                    text: WeatherService.location?.name ?? ""
                    visible: text !== ""
                }
            }
        }

        TextLabel {
            visible: root.size === "small"
            width: parent.width
            elide: Text.ElideRight
            size: "sm"
            text: TranslationService.tr(`weather.condition.${root.forecast?.current.condition ?? "unknown"}`)
        }

        // The next hours or days (option `forecast`).
        Row {
            visible: root.size === "large" || root.cells.width >= 4
            spacing: ThemeService.spacingMd

            Repeater {
                model: root.byDay ? [] : (root.forecast?.hourly ?? []).slice(0, 5)

                Column {
                    id: hour

                    required property var modelData

                    spacing: ThemeService.spacingSm

                    TextLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        size: "sm"
                        tone: "muted"
                        text: `${hour.modelData.hour}h`
                    }

                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: hour.modelData.icon ?? "unknown"
                        size: "md"
                    }

                    TextLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        size: "sm"
                        mono: true
                        text: `${hour.modelData.temperature}°`
                    }
                }
            }

            Repeater {
                model: root.byDay ? (root.forecast?.daily ?? []).slice(0, 5) : []

                Column {
                    id: day

                    required property var modelData

                    spacing: ThemeService.spacingSm

                    TextLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        size: "sm"
                        tone: "muted"
                        text: Clock.parseDate(day.modelData.date)?.toLocaleString(TranslationService.locale, "ddd") ?? ""
                    }

                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: day.modelData.icon ?? "unknown"
                        size: "md"
                    }

                    TextLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        size: "sm"
                        mono: true
                        text: `${day.modelData.max}°/${day.modelData.min}°`
                    }
                }
            }
        }
    }

    TextLabel {
        visible: root.forecast === null
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        size: root.size === "small" ? "sm" : "normal"
        text: TranslationService.tr(WeatherService.status === "loading" || WeatherService.status === "ready" ? "weather.loading"
            : `weather.${["noLocation", "unavailable", "disabled", "offline"].includes(WeatherService.status) ? WeatherService.status : "error"}`)
    }
}
