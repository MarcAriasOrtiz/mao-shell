pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.text
import qs.services.config
import qs.services.theme

// Dashboard tile (P5-024): the time and the date, digital or with hands
// (option `view`), with or without seconds (option `seconds`).
// Digital: 1×1 time and a short date; 2×1 time, weekday and date; 1×2 hours
// over minutes, then the date; 2×2 a large time, weekday and date.
// Analog: the face alone in 1×1, the date beside it in 2×1, below it in 1×2
// and 2×2.
DashboardBlock {
    id: root

    clickable: false
    showHeader: false

    readonly property bool analog: root.options.view === "analog"
    readonly property bool seconds: root.options.seconds === "on"

    SystemClock {
        id: clock

        // Each second only when seconds are shown (or the second hand).
        precision: root.seconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    readonly property string weekday: {
        const t = clock.date.toLocaleString(TranslationService.locale, "dddd");
        return t.charAt(0).toLocaleUpperCase() + t.slice(1);
    }

    // Centred in the tile; the time as large as the height allows.
    Column {
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.analog && root.size !== "tall"

        TextLabel {
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Math.round(Math.min(parent.parent.height * 0.48,
                ThemeService.textSizeXl * (root.size === "large" ? 4.4 : root.size === "wide" ? 2.5 : 1.8)))
            font.bold: true
            mono: true
            text: clock.date.toLocaleString(TranslationService.locale, root.seconds ? "HH:mm:ss" : "HH:mm")
            fontSizeMode: Text.HorizontalFit
            width: parent.width
            minimumPixelSize: ThemeService.textSize
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            size: root.size === "large" ? "lg" : "normal"
            text: root.weekday
        }

        TextLabel {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            tone: "muted"
            size: root.size === "large" ? "normal" : "sm"
            text: clock.date.toLocaleString(TranslationService.locale, root.size === "small" ? "d MMM" : TranslationService.dateFormat)
        }
    }

    // Tall: hours over minutes (and seconds), centred.
    Column {
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.analog && root.size === "tall"

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Math.round(ThemeService.textSizeXl * 3)
            font.bold: true
            mono: true
            text: clock.date.toLocaleString(TranslationService.locale, "HH")
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Math.round(ThemeService.textSizeXl * 3)
            font.bold: true
            mono: true
            tone: "muted"
            text: clock.date.toLocaleString(TranslationService.locale, "mm")
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.seconds
            mono: true
            tone: "muted"
            text: clock.date.toLocaleString(TranslationService.locale, "ss")
        }

        Item {
            width: 1
            height: ThemeService.spacingMd
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.weekday
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            size: "sm"
            tone: "muted"
            text: clock.date.toLocaleString(TranslationService.locale, "d MMM")
        }
    }

    // Analog: a face with hands, the date beside or below when there is room.
    Grid {
        id: analogView

        readonly property bool beside: root.size === "wide"
        readonly property real side: Math.min(parent.height - (beside || root.size === "small" ? 0 : dateColumn.implicitHeight + spacing),
            beside ? parent.height : parent.width)

        visible: root.analog
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        columns: beside ? 2 : 1
        spacing: ThemeService.spacingMd
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Item {
            id: face

            width: Math.max(0, analogView.side)
            height: width

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: Math.max(1, face.width * 0.02)
                border.color: ThemeService.border
            }

            // Twelve marks, the quarters longer.
            Repeater {
                model: 12

                Rectangle {
                    id: mark

                    required property int index

                    x: face.width / 2 - width / 2
                    y: face.width * 0.06
                    width: Math.max(1, face.width * (mark.index % 3 === 0 ? 0.025 : 0.015))
                    height: face.width * (mark.index % 3 === 0 ? 0.09 : 0.05)
                    radius: width / 2
                    color: mark.index % 3 === 0 ? ThemeService.text : ThemeService.textMuted
                    transform: Rotation {
                        origin.x: mark.width / 2
                        origin.y: face.width / 2 - face.width * 0.06
                        angle: mark.index * 30
                    }
                }
            }

            Hand {
                faceWidth: face.width
                length: 0.26
                thickness: 0.05
                color: ThemeService.text
                angle: (clock.date.getHours() % 12 + clock.date.getMinutes() / 60) * 30
            }

            Hand {
                faceWidth: face.width
                length: 0.38
                thickness: 0.035
                color: ThemeService.text
                angle: (clock.date.getMinutes() + (root.seconds ? clock.date.getSeconds() / 60 : 0)) * 6
            }

            Hand {
                faceWidth: face.width
                visible: root.seconds
                length: 0.42
                thickness: 0.015
                color: ThemeService.accent
                angle: clock.date.getSeconds() * 6
            }

            Rectangle {
                anchors.centerIn: parent
                width: face.width * 0.06
                height: width
                radius: width / 2
                color: ThemeService.accent
            }
        }

        Column {
            id: dateColumn

            visible: root.size !== "small"
            width: analogView.beside ? Math.max(0, root.width - 2 * ThemeService.spacingMd - face.width - analogView.spacing) : Math.max(weekdayBelow.implicitWidth, dateBelow.implicitWidth)

            // Beside the face: as wide as the room left, wrapped.
            TextLabel {
                visible: analogView.beside
                width: parent.width
                elide: Text.ElideRight
                text: root.weekday
            }

            TextLabel {
                visible: analogView.beside
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                size: "sm"
                tone: "muted"
                text: clock.date.toLocaleString(TranslationService.locale, TranslationService.dateFormat)
            }

            // Below it: centred, short.
            TextLabel {
                id: weekdayBelow

                visible: !analogView.beside
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.weekday
            }

            TextLabel {
                id: dateBelow

                visible: !analogView.beside
                anchors.horizontalCenter: parent.horizontalCenter
                size: "sm"
                tone: "muted"
                text: clock.date.toLocaleString(TranslationService.locale, "d MMM")
            }
        }
    }

    // A clock hand from the face's centre (`faceWidth`): length and
    // thickness as parts of the face's width, angle in degrees from 12.
    component Hand: Rectangle {
        id: hand

        property real length: 0.3
        property real thickness: 0.04
        property real angle: 0
        property real faceWidth: 0

        x: hand.faceWidth / 2 - width / 2
        y: hand.faceWidth / 2 - height
        width: Math.max(1.5, hand.faceWidth * hand.thickness)
        height: hand.faceWidth * hand.length
        radius: width / 2
        antialiasing: true
        transform: Rotation {
            origin.x: hand.width / 2
            origin.y: hand.height
            angle: hand.angle
        }
    }
}
