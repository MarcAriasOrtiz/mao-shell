pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.weather

// Weather in a bar of its own (P5-007, COMPONENT_SPECS.md §16): the current
// conditions icon and, optionally, the temperature, from WeatherService only.
// Hovering opens the weather card; a click pins it. Old data is dimmed;
// without data the icon is the unknown one, dimmed, and the card says why.
// The clock can show the same card in its panel (its `weather` setting).
//
// Settings:
//   temperature - true (default): the temperature next to the icon, in the
//                 units of the weather settings.
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        WeatherCard {}
    }

    readonly property var current: WeatherService.weather?.current ?? null
    readonly property bool dim: root.current === null || WeatherService.stale
    readonly property string condition: TranslationService.tr(`weather.condition.${root.current?.condition ?? "unknown"}`)
    readonly property string temperature: typeof root.current?.temperature === "number" ? `${root.current.temperature}°` : ""

    width: grid.implicitWidth
    height: grid.implicitHeight

    Accessible.role: Accessible.Button
    Accessible.name: root.current === null ? TranslationService.tr("settings.widget.weather")
        : `${root.condition}${root.temperature === "" ? "" : `, ${root.temperature}`}`

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Icon {
            name: root.current?.icon ?? "unknown"
            tone: root.dim ? "muted" : "normal"
            size: "md"
        }

        TextLabel {
            visible: root.settings?.temperature !== false && root.temperature !== ""
            mono: true
            tone: root.dim ? "muted" : "normal"
            text: root.temperature
        }
    }
}
