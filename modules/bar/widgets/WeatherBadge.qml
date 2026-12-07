pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.weather

// The weather in a bar (P5-007): the current conditions icon and, when
// `temperature`, the temperature, from WeatherService only. Old data is
// dimmed; without data the icon is the unknown one, dimmed. Used by the
// weather widget and by the clock joined to the weather.
Grid {
    id: root

    property bool vertical: false
    property bool temperature: true

    readonly property var current: WeatherService.weather?.current ?? null
    readonly property bool dim: root.current === null || WeatherService.stale
    readonly property string degrees: typeof root.current?.temperature === "number" ? `${root.current.temperature}°` : ""

    rows: root.vertical ? -1 : 1
    columns: root.vertical ? 1 : -1
    spacing: ThemeService.spacingSm
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    Accessible.role: Accessible.StaticText
    Accessible.name: root.current === null ? TranslationService.tr("settings.widget.weather")
        : `${TranslationService.tr(`weather.condition.${root.current?.condition ?? "unknown"}`)}${root.degrees === "" ? "" : `, ${root.degrees}`}`

    Icon {
        name: root.current?.icon ?? "unknown"
        tone: root.dim ? "muted" : "normal"
        size: "md"
    }

    TextLabel {
        visible: root.temperature && root.degrees !== ""
        mono: true
        tone: root.dim ? "muted" : "normal"
        text: root.degrees
    }
}
