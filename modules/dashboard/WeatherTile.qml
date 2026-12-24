pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.weather
import "../bar/widgets/clockLogic.js" as Clock

// Dashboard tile (P5-024): the weather, drawn from the room the tile has.
//   1×1  icon, temperature and condition;
//   2×1  icon, temperature, condition, today's range and the place;
//   1×2  the same stacked, then the next hours (or days: option `forecast`)
//        as rows, as many as fit;
//   2×2  the current weather, humidity, wind and feeling, then the next
//        hours and the next days, each in a row spread across the tile;
//   4×1  the current weather beside the next hours (or days), as many as fit.
// A click opens the weather card as a subpanel.
DashboardBlock {
    id: root

    readonly property var forecast: WeatherService.weather
    readonly property var current: root.forecast?.current ?? null
    readonly property bool byDay: root.options.forecast === "days"
    readonly property var hours: root.forecast?.hourly ?? []
    readonly property var days: (root.forecast?.daily ?? []).slice(1)
    // Width of one hour or day of a forecast row.
    readonly property int slot: Math.round(ThemeService.textSize * 3.2)
    readonly property string condition: TranslationService.tr(`weather.condition.${root.current?.condition ?? "unknown"}`)

    icon: "weather-partly"
    title: TranslationService.tr("weather.title")
    onClicked: PanelService.openSubpanel("weather")

    function dayName(date: string): string {
        return Clock.parseDate(date)?.toLocaleString(TranslationService.locale, "ddd") ?? "";
    }

    // The current weather: icon, temperature and, beside them, what fits.
    component Now: Row {
        id: now

        property bool withDetails: true
        property bool large: false

        spacing: ThemeService.spacingMd

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.current?.icon ?? "unknown"
            size: "xl"
        }

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: Math.round(ThemeService.textSizeXl * (now.large ? 1.8 : 1.4))
            mono: true
            text: `${root.current?.temperature ?? ""}${WeatherService.units}`
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            visible: now.withDetails

            TextLabel {
                text: root.condition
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

    // One hour or day of a forecast row: name, icon and temperature; compact
    // puts the icon beside the temperature.
    component Slot: Column {
        id: slotItem

        property string label: ""
        property string icon: "unknown"
        property string value: ""
        property bool compact: false

        spacing: slotItem.compact ? 4 : ThemeService.spacingSm

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            size: "sm"
            tone: "muted"
            text: slotItem.label
        }

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !slotItem.compact
            name: slotItem.icon
            size: "md"
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: slotItem.compact
                name: slotItem.icon
                size: "sm"
            }

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                size: "sm"
                mono: true
                text: slotItem.value
            }
        }
    }

    // A forecast row spread across `width`: as many slots as fit.
    component ForecastRow: Item {
        id: forecastRow

        property bool daily: false
        property bool compact: false
        // Days show two temperatures: their slots are wider.
        readonly property int slot: Math.round(root.slot * (forecastRow.daily ? 1.35 : 1) * (forecastRow.compact ? 1.15 : 1))
        readonly property int count: Math.max(0, Math.min(forecastRow.daily ? root.days.length : root.hours.length,
            Math.floor((forecastRow.width + ThemeService.spacingSm) / (forecastRow.slot + ThemeService.spacingSm))))

        height: slots.implicitHeight

        Row {
            id: slots

            spacing: forecastRow.count > 1 ? (forecastRow.width - forecastRow.count * forecastRow.slot) / (forecastRow.count - 1) : 0

            Repeater {
                model: forecastRow.daily ? root.days.slice(0, forecastRow.count) : root.hours.slice(0, forecastRow.count)

                Slot {
                    required property var modelData

                    width: forecastRow.slot
                    compact: forecastRow.compact
                    label: forecastRow.daily ? root.dayName(modelData.date) : `${modelData.hour}h`
                    icon: modelData.icon ?? "unknown"
                    value: forecastRow.daily ? `${modelData.max}°/${modelData.min}°` : `${modelData.temperature}°`
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: root.forecast !== null
        sourceComponent: root.cells.width >= 4 ? wideRow
            : root.cells.width >= 2 && root.cells.height >= 2 ? large
            : root.cells.height >= 2 ? tall
            : root.cells.width >= 2 ? wide
            : small
    }

    // 1×1 --------------------------------------------------------------------
    Component {
        id: small

        Column {
            spacing: ThemeService.spacingSm

            Row {
                spacing: ThemeService.spacingSm

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.current?.icon ?? "unknown"
                    size: "lg"
                }

                TextLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: Math.round(ThemeService.textSizeXl * 1.1)
                    mono: true
                    text: `${root.current?.temperature ?? ""}${WeatherService.units}`
                }
            }

            TextLabel {
                width: root.width - ThemeService.spacingMd * 2
                elide: Text.ElideRight
                size: "sm"
                text: root.condition
            }
        }
    }

    // 2×1 --------------------------------------------------------------------
    Component {
        id: wide

        Item {
            Now {
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // 1×2: stacked, then the forecast as rows ----------------------------------
    Component {
        id: tall

        Column {
            id: tallColumn

            readonly property int rowHeight: Math.round(ThemeService.textSize * 1.9)
            readonly property var list: root.byDay ? root.days : root.hours

            spacing: ThemeService.spacingSm

            Row {
                spacing: ThemeService.spacingSm

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.current?.icon ?? "unknown"
                    size: "xl"
                }

                TextLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: Math.round(ThemeService.textSizeXl * 1.3)
                    mono: true
                    text: `${root.current?.temperature ?? ""}${WeatherService.units}`
                }
            }

            TextLabel {
                width: parent.width
                elide: Text.ElideRight
                text: root.condition
            }

            TextLabel {
                id: range

                visible: root.forecast?.today != null
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("weather.maxMin", { max: `${root.forecast?.today?.max}°`, min: `${root.forecast?.today?.min}°` })
            }

            Repeater {
                // As many rows as the height left allows.
                model: tallColumn.list.slice(0, Math.max(0, Math.floor((tallColumn.parent.height - range.y - range.height - ThemeService.spacingSm)
                    / (tallColumn.rowHeight + tallColumn.spacing))))

                Item {
                    id: line

                    required property var modelData

                    width: tallColumn.width
                    height: tallColumn.rowHeight

                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        size: "sm"
                        tone: "muted"
                        text: root.byDay ? root.dayName(line.modelData.date) : `${line.modelData.hour}h`
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: line.modelData.icon ?? "unknown"
                        size: "sm"
                    }

                    TextLabel {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        size: "sm"
                        mono: true
                        text: root.byDay ? `${line.modelData.max}°/${line.modelData.min}°` : `${line.modelData.temperature}°`
                    }
                }
            }
        }
    }

    // 2×2: now, details, hours and days --------------------------------------
    Component {
        id: large

        Item {
            id: largeArea

            readonly property var details: [
                { icon: "humidity", text: typeof root.current?.humidity === "number" ? `${root.current.humidity} %` : "" },
                { icon: "wind", text: typeof root.current?.windSpeed === "number" ? `${root.current.windSpeed} ${WeatherService.windUnit}` : "" },
                { icon: "temperature", text: typeof root.current?.feelsLike === "number"
                    ? TranslationService.tr("weather.feelsLike", { t: `${root.current.feelsLike}°` }) : "" }
            ].filter(d => d.text !== "")

            Column {
                id: nowBlock

                width: parent.width
                spacing: ThemeService.spacingMd

                Now {
                    large: true
                }

                Row {
                    spacing: ThemeService.spacingLg

                    Repeater {
                        model: largeArea.details

                        Row {
                            id: detail

                            required property var modelData

                            spacing: 4

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: detail.modelData.icon
                                size: "sm"
                                tone: "muted"
                            }

                            TextLabel {
                                anchors.verticalCenter: parent.verticalCenter
                                size: "sm"
                                text: detail.modelData.text
                            }
                        }
                    }
                }
            }

            // A full-height slot, only measured (hidden by opacity: a hidden
            // positioner measures nothing).
            Slot {
                id: fullHours

                opacity: 0
                label: "00h"
                value: "00°"
            }

            // The rest of the height, shared by the two forecast rows
            // (compact when both do not fit at full height).
            Column {
                id: rows

                readonly property bool compact: rows.height < 2 * fullHours.implicitHeight + 2 * ThemeService.spacingMd + 1

                anchors.top: nowBlock.bottom
                anchors.topMargin: ThemeService.spacingMd
                anchors.bottom: parent.bottom
                width: parent.width
                spacing: rows.compact ? ThemeService.spacingSm : ThemeService.spacingMd

                ForecastRow {
                    width: parent.width
                    compact: rows.compact
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: ThemeService.border
                    visible: daysRow.visible
                }

                ForecastRow {
                    id: daysRow

                    width: parent.width
                    daily: true
                    compact: rows.compact
                    // Only when it fits below the hours.
                    visible: parent.height >= 2 * height + 2 * parent.spacing + 1
                }
            }
        }
    }

    // 4×1: now beside the forecast ---------------------------------------------
    Component {
        id: wideRow

        Item {
            Now {
                id: wideNow

                anchors.verticalCenter: parent.verticalCenter
            }

            ForecastRow {
                anchors.left: wideNow.right
                anchors.leftMargin: ThemeService.spacingLg * 2
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                daily: root.byDay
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
