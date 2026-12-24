pragma ComponentBehavior: Bound

import QtQuick

// Weather in a bar of its own (P5-007, COMPONENT_SPECS.md §16): WeatherBadge,
// the current conditions icon and, optionally, the temperature. Hovering
// opens the weather card; a click pins it. Without data the card says why.
// The clock can show the same joined to the hour (setting weather.withClock).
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

    width: badge.width
    height: badge.height

    WeatherBadge {
        id: badge

        vertical: root.vertical
        temperature: root.settings?.temperature !== false
    }
}
