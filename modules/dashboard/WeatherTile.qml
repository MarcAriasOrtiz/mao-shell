pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.weather

// Dashboard tile (P5-024): the current weather; large adds the next hours.
// A click opens the weather card as a subpanel.
DashboardBlock {
    id: root

    readonly property var forecast: WeatherService.weather

    icon: "weather-partly"
    title: TranslationService.tr("weather.title")
    onClicked: PanelService.openSubpanel("weather")

    Column {
        width: parent.width
        spacing: ThemeService.spacingMd
        visible: root.forecast !== null

        Row {
            spacing: ThemeService.spacingMd

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.forecast?.current.icon ?? "unknown"
                size: root.size === "small" ? "lg" : "xl"
            }

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Math.round(ThemeService.textSizeXl * (root.size === "small" ? 1.1 : 1.4))
                mono: true
                text: `${root.forecast?.current.temperature ?? ""}${WeatherService.units}`
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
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

        // The next hours.
        Row {
            visible: root.size === "large"
            spacing: ThemeService.spacingMd

            Repeater {
                model: (root.forecast?.hourly ?? []).slice(0, 5)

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
