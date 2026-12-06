pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.weather
import "clockLogic.js" as Logic

// Weather card of the clock panel (COMPONENT_SPECS.md §16.5, §16.6): now, the
// next hours and five days from WeatherService. Opening it never asks for
// data. Without data it says why (loading, no location, offline...); with old
// or failed data it says so under the place's name.
Column {
    id: root

    readonly property var forecast: WeatherService.weather
    readonly property string unit: "°"
    readonly property int slot: Math.round(ThemeService.textSize * 3.2)

    // Details of now and today, without the missing ones (COMPONENT_SPECS.md §16.5).
    readonly property var details: {
        const c = root.forecast?.current ?? {};
        const t = root.forecast?.today ?? {};
        const tr = (key, args) => TranslationService.tr(key, args);
        const wind = WeatherService.windUnit;
        const all = [
            { icon: "humidity", value: c.humidity, text: `${c.humidity} %`, label: tr("weather.humidity") },
            { icon: "wind", value: c.windSpeed, text: `${c.windSpeed} ${wind}`, label: [c.windDirection ? tr(`weather.direction.${c.windDirection}`) : tr("weather.wind"), typeof c.windGusts === "number" ? tr("weather.gusts", { n: c.windGusts }) : ""].filter(t => t !== "").join(" · ") },
            { icon: "gauge", value: c.pressure, text: `${c.pressure} hPa`, label: tr("weather.pressure") },
            { icon: "weather-clear", value: c.uv, text: `${c.uv}`, label: c.uvLevel ? tr("weather.uvLevel", { level: tr(`weather.uv.${c.uvLevel}`) }) : tr("weather.uv") },
            { icon: "visibility", value: c.visibility, text: `${String(c.visibility).replace(".", TranslationService.locale.decimalPoint)} km`, label: tr("weather.visibility") },
            { icon: "weather-cloudy", value: c.cloudCover, text: `${c.cloudCover} %`, label: tr("weather.clouds") },
            { icon: "weather-rain", value: t.precipitationSum, text: `${String(t.precipitationSum).replace(".", TranslationService.locale.decimalPoint)} mm`, label: tr("weather.precipitationToday") },
            { icon: "sunrise", value: t.sunrise, text: `${t.sunrise}`, label: tr("weather.sunrise") },
            { icon: "sunset", value: t.sunset, text: `${t.sunset}`, label: tr("weather.sunset") }
        ];
        return all.filter(d => d.value !== null && d.value !== undefined);
    }

    width: root.slot * 8
    spacing: ThemeService.spacing

    // Why there is no data.
    TextLabel {
        visible: root.forecast === null
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: {
            const s = WeatherService.status;
            if (s === "ready" || s === "loading")
                return TranslationService.tr("weather.loading");
            return TranslationService.tr(`weather.${["noLocation", "unavailable", "disabled", "offline"].includes(s) ? s : "error"}`);
        }
    }

    // Now.
    Row {
        visible: root.forecast !== null
        spacing: ThemeService.spacingMd

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.forecast?.current.icon ?? "unknown"
            size: "xl"
            label: TranslationService.tr(`weather.condition.${root.forecast?.current.condition ?? "unknown"}`)
        }

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: `${root.forecast?.current.temperature ?? ""}${WeatherService.units}`
            font.pixelSize: Math.round(ThemeService.textSizeXl * 1.6)
            mono: true
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter

            TextLabel {
                text: TranslationService.tr(`weather.condition.${root.forecast?.current.condition ?? "unknown"}`)
                font.bold: true
            }

            TextLabel {
                visible: typeof root.forecast?.current.feelsLike === "number"
                text: TranslationService.tr("weather.feelsLike", { t: `${root.forecast?.current.feelsLike}${root.unit}` })
                size: "sm"
                tone: "muted"
            }

            TextLabel {
                visible: root.forecast?.today != null
                text: TranslationService.tr("weather.maxMin", { max: `${root.forecast?.today?.max}${root.unit}`, min: `${root.forecast?.today?.min}${root.unit}` })
                size: "sm"
                tone: "muted"
            }

            TextLabel {
                visible: typeof root.forecast?.today?.precipitation === "number"
                text: TranslationService.tr("weather.precipitation", { p: root.forecast?.today?.precipitation })
                size: "sm"
                tone: "muted"
            }
        }
    }

    // Details: three per row, icon, value and what it is.
    Grid {
        visible: root.details.length > 0
        columns: 3
        rowSpacing: ThemeService.spacing
        columnSpacing: 0

        Repeater {
            model: root.details

            Row {
                id: tile

                required property var modelData

                width: root.width / 3
                spacing: ThemeService.spacingSm

                Accessible.role: Accessible.StaticText
                Accessible.name: `${tile.modelData.label}: ${tile.modelData.text}`

                Icon {
                    anchors.top: parent.top
                    anchors.topMargin: 2
                    name: tile.modelData.icon
                    size: "sm"
                    tone: "muted"
                }

                Column {
                    width: tile.width - ThemeService.spacingSm - Math.round(ThemeService.textSize * 1.15) - ThemeService.spacingSm

                    TextLabel {
                        width: parent.width
                        text: tile.modelData.text
                        font.bold: true
                        mono: true
                        elide: Text.ElideRight
                    }

                    TextLabel {
                        width: parent.width
                        text: tile.modelData.label
                        size: "sm"
                        tone: "muted"
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Place, age and refresh.
    Item {
        visible: root.forecast !== null || WeatherService.status !== "disabled"
        width: parent.width
        height: Math.max(refresh.height, place.implicitHeight)

        Column {
            id: place

            anchors.left: parent.left
            anchors.right: refresh.left
            anchors.verticalCenter: parent.verticalCenter

            TextLabel {
                width: parent.width
                visible: WeatherService.location !== null
                text: WeatherService.location?.source === "coordinates" ? TranslationService.tr("weather.coordinates") : (WeatherService.location?.name ?? "")
                size: "sm"
            }

            TextLabel {
                width: parent.width
                size: "sm"
                color: WeatherService.stale || (root.forecast !== null && WeatherService.status !== "ready") ? ThemeService.warning : ThemeService.textMuted
                text: {
                    if (root.forecast === null)
                        return "";
                    const problem = WeatherService.status === "offline" ? TranslationService.tr("weather.offline")
                        : WeatherService.status === "error" ? TranslationService.tr("weather.error") : "";
                    if (WeatherService.stale) {
                        const a = Logic.age(WeatherService.fetchedAt, Date.now());
                        return [problem, TranslationService.tr("weather.stale", { age: `${a.value} ${a.unit}` })].filter(t => t !== "").join(" · ");
                    }
                    const updated = TranslationService.tr("weather.updated", { time: new Date(WeatherService.fetchedAt).toLocaleTimeString(TranslationService.locale, "HH:mm") });
                    return [problem, updated].filter(t => t !== "").join(" · ");
                }
            }
        }

        IconButton {
            id: refresh

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            icon: "refresh"
            iconSize: "normal"
            label: TranslationService.tr("weather.refresh")
            enabled: !WeatherService.updating && WeatherService.status !== "disabled"
            opacity: WeatherService.updating ? ThemeService.disabledOpacity : 1
            onClicked: WeatherService.refresh()
        }
    }

    Rectangle {
        visible: (root.forecast?.hourly.length ?? 0) > 0
        width: parent.width
        height: 1
        color: ThemeService.border
    }

    // The next hours.
    Row {
        visible: (root.forecast?.hourly.length ?? 0) > 0

        Repeater {
            model: root.forecast?.hourly ?? []

            Column {
                id: hour

                required property var modelData

                width: root.slot
                spacing: ThemeService.spacingSm / 2

                Accessible.role: Accessible.StaticText
                Accessible.name: `${hour.modelData.hour}:00, ${hour.modelData.temperature}${WeatherService.units}, ${TranslationService.tr(`weather.condition.${hour.modelData.condition}`)}`

                TextLabel {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: `${hour.modelData.hour}h`
                    size: "sm"
                    tone: "muted"
                    mono: true
                }

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: hour.modelData.icon
                    size: "md"
                }

                TextLabel {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: `${hour.modelData.temperature}${root.unit}`
                    mono: true
                }

                TextLabel {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: typeof hour.modelData.precipitation === "number" && hour.modelData.precipitation > 0 ? `${hour.modelData.precipitation} %` : " "
                    size: "sm"
                    tone: "muted"
                    mono: true
                }
            }
        }
    }

    Rectangle {
        visible: (root.forecast?.daily.length ?? 0) > 0
        width: parent.width
        height: 1
        color: ThemeService.border
    }

    // Five days.
    Row {
        visible: (root.forecast?.daily.length ?? 0) > 0

        Repeater {
            model: root.forecast?.daily ?? []

            Column {
                id: day

                required property var modelData
                readonly property string weekday: Logic.parseDate(day.modelData.date)?.toLocaleString(TranslationService.locale, "ddd") ?? ""

                width: root.width / Math.max(1, root.forecast?.daily.length ?? 1)
                spacing: ThemeService.spacingSm / 2

                Accessible.role: Accessible.StaticText
                Accessible.name: `${day.weekday}, ${TranslationService.tr(`weather.condition.${day.modelData.condition}`)}, ${TranslationService.tr("weather.maxMin", { max: day.modelData.max, min: day.modelData.min })}`

                TextLabel {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: day.weekday
                    size: "sm"
                    tone: "muted"
                }

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: day.modelData.icon
                    size: "md"
                }

                TextLabel {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: `${day.modelData.max}${root.unit} / ${day.modelData.min}${root.unit}`
                    size: "sm"
                    mono: true
                }
            }
        }
    }
}
