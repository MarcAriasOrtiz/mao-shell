pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.config
import qs.services.theme
import "clockLogic.js" as Logic

// A month calendar (COMPONENT_SPECS.md §16.2): six weeks starting on the
// locale's first weekday, today filled, days of other months muted. The arrows
// change the month; a click on the month's name returns to today's.
Column {
    id: root

    readonly property int cell: Math.round(ThemeService.textSize * 2.3)
    readonly property int firstDay: TranslationService.locale.firstDayOfWeek

    SystemClock {
        id: clock

        precision: SystemClock.Hours
    }

    readonly property var today: ({ year: clock.date.getFullYear(), month: clock.date.getMonth(), day: clock.date.getDate() })
    // Months away from today's.
    property int offset: 0
    readonly property var shown: Logic.addMonths(root.today.year, root.today.month, root.offset)
    readonly property var weeks: Logic.monthGrid(root.shown.year, root.shown.month, root.firstDay, root.today)

    width: root.cell * 7
    spacing: ThemeService.spacingSm

    Item {
        width: parent.width
        height: previous.height

        IconButton {
            id: previous

            anchors.left: parent.left
            icon: "chevron-left"
            iconSize: "normal"
            label: TranslationService.tr("calendar.previous")
            onClicked: root.offset--
        }

        TextLabel {
            id: monthName

            anchors.centerIn: parent
            text: {
                const name = new Date(root.shown.year, root.shown.month, 1).toLocaleString(TranslationService.locale, "MMMM yyyy");
                return name.charAt(0).toLocaleUpperCase() + name.slice(1);
            }
            font.bold: root.offset === 0

            Accessible.role: Accessible.Button
            Accessible.name: `${monthName.text}. ${TranslationService.tr("calendar.today")}`
            Accessible.onPressAction: root.offset = 0

            MouseArea {
                anchors.fill: parent
                enabled: root.offset !== 0
                cursorShape: root.offset !== 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.offset = 0
            }
        }

        IconButton {
            anchors.right: parent.right
            icon: "chevron-right"
            iconSize: "normal"
            label: TranslationService.tr("calendar.next")
            onClicked: root.offset++
        }
    }

    Grid {
        columns: 7

        Repeater {
            model: Logic.weekdays(root.firstDay)

            TextLabel {
                id: weekdayLabel

                required property int modelData

                width: root.cell
                horizontalAlignment: Text.AlignHCenter
                size: "sm"
                tone: "muted"
                // Sunday 2026-12-06 plus the weekday index.
                text: new Date(2026, 11, 6 + weekdayLabel.modelData).toLocaleString(TranslationService.locale, "ddd").slice(0, 2)
            }
        }

        Repeater {
            model: 42

            Item {
                id: day

                required property int index
                readonly property var entry: root.weeks[Math.floor(day.index / 7)][day.index % 7]

                width: root.cell
                height: root.cell

                Accessible.role: Accessible.StaticText
                Accessible.name: new Date(day.entry.year, day.entry.month, day.entry.day).toLocaleDateString(TranslationService.locale, Locale.LongFormat)

                Rectangle {
                    anchors.centerIn: parent
                    width: root.cell - 4
                    height: width
                    radius: width / 2
                    visible: day.entry.today
                    color: ThemeService.primary
                }

                TextLabel {
                    anchors.centerIn: parent
                    mono: true
                    text: day.entry.day
                    // On the filled circle, the surface colour (as Icon's "surface" tone).
                    color: day.entry.today ? ThemeService.surface : day.entry.inMonth ? ThemeService.text : ThemeService.textDisabled
                    font.bold: day.entry.today
                }
            }
        }
    }
}
