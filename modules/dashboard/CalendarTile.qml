pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.text
import "../bar/widgets"
import qs.services.config
import qs.services.theme
import "../bar/widgets/clockLogic.js" as Clock

// Dashboard tile (P5-024): large is the month calendar; wide is this week,
// with the month's name.
DashboardBlock {
    id: root


    clickable: false
    showHeader: false

    SystemClock {
        id: clock

        precision: SystemClock.Hours
    }

    readonly property int firstDay: TranslationService.locale.firstDayOfWeek
    readonly property var today: ({ year: clock.date.getFullYear(), month: clock.date.getMonth(), day: clock.date.getDate() })
    readonly property var week: Clock.monthGrid(root.today.year, root.today.month, root.firstDay, root.today).find(w => w.some(d => d.today)) ?? []

    CalendarView {
        visible: root.size === "large"
        anchors.horizontalCenter: parent.horizontalCenter
    }

    // The week (2×1), centred in the tile.
    Column {
        visible: root.size !== "large"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: ThemeService.spacingSm

        TextLabel {
            size: "sm"
            tone: "muted"
            text: {
                const t = clock.date.toLocaleString(TranslationService.locale, "MMMM yyyy");
                return t.charAt(0).toLocaleUpperCase() + t.slice(1);
            }
        }

        Row {
            id: days

            readonly property real cell: Math.floor(parent.width / 7)

            Repeater {
                model: root.week

                Column {
                    id: day

                    required property var modelData
                    required property int index

                    width: days.cell
                    spacing: 2

                    Accessible.role: Accessible.StaticText
                    Accessible.name: new Date(day.modelData.year, day.modelData.month, day.modelData.day).toLocaleDateString(TranslationService.locale, Locale.LongFormat)

                    TextLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        size: "sm"
                        tone: "muted"
                        text: new Date(day.modelData.year, day.modelData.month, day.modelData.day).toLocaleString(TranslationService.locale, "ddd").slice(0, 2)
                    }

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(days.cell, Math.round(ThemeService.textSize * 2.3))
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: width / 2
                            visible: day.modelData.today
                            color: ThemeService.primary
                        }

                        TextLabel {
                            anchors.centerIn: parent
                            mono: true
                            text: day.modelData.day
                            color: day.modelData.today ? ThemeService.surface : day.modelData.inMonth ? ThemeService.text : ThemeService.textDisabled
                            font.bold: day.modelData.today
                        }
                    }
                }
            }
        }
    }
}
