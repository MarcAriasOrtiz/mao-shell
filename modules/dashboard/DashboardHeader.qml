pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Effects
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.wallpaper
import qs.services.weather
import "dashboardLogic.js" as Logic

// The General Dashboard's header (COMPONENT_SPECS.md §21.4, P5-024 step 5): a
// blurred crop of the current wallpaper (WallpaperService.current) with a
// greeting, a large clock and the date on one side and the weather on the
// other. Without a known wallpaper it is the palette's colours instead.
//
// A new wallpaper comes in with the colours: at the full motion level it is
// wiped in from the left while the bars sweep their new colours in
// (ThemeService.reveal "sweeping"), or at once when there is no sweep; with
// less motion it is swapped at once.
Item {
    id: root

    // The picture is decoded this wide: it is blurred, so more is wasted.
    readonly property int decodeWidth: 640
    readonly property string wallpaper: WallpaperService.current

    // What is drawn, and the new wallpaper on its way in.
    property string shownPath: root.wallpaper
    property string incomingPath: ""
    property real wipe: 0

    // Never less than its text needs, whatever the font and the scales.
    implicitHeight: Math.max(Math.round(ThemeService.textSize * 8.5), Math.ceil(Math.max(time.implicitHeight, weather.implicitHeight)) + 2 * ThemeService.spacingMd)

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    onWallpaperChanged: {
        if (root.wallpaper === root.shownPath)
            return;
        wipeAnimation.stop();
        if (!ThemeService.moving || root.shownPath === "" || root.wallpaper === "") {
            root.incomingPath = "";
            root.shownPath = root.wallpaper;
            return;
        }
        root.wipe = 0;
        root.incomingPath = root.wallpaper;
    }

    // Starts the wipe once the new picture is ready and the bars are sweeping
    // (or no sweep is on its way).
    function startWipe() {
        if (root.incomingPath === "" || incoming.status !== Image.Ready || wipeAnimation.running)
            return;
        if (ThemeService.reveal !== "" && ThemeService.reveal !== "sweeping")
            return;
        wipeAnimation.start();
    }

    function finishWipe() {
        root.shownPath = root.incomingPath;
        Qt.callLater(root.settle);
    }

    // Drops the incoming picture once the one below shows the same.
    function settle() {
        if (root.incomingPath !== "" && root.shownPath === root.incomingPath && shown.status !== Image.Loading) {
            root.incomingPath = "";
            root.wipe = 0;
        }
    }

    Connections {
        target: ThemeService

        function onRevealChanged() {
            root.startWipe();
        }
    }

    NumberAnimation {
        id: wipeAnimation

        target: root
        property: "wipe"
        from: 0
        to: 1
        duration: ThemeService.paletteDuration
        easing.type: Easing.InOutCubic
        onFinished: root.finishWipe()
    }

    // The pictures, drawn once into a layer that the blur reads.
    Item {
        id: picture

        anchors.fill: parent
        visible: false
        layer.enabled: true

        // The palette, when there is no wallpaper to show.
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal

                GradientStop {
                    position: 0
                    color: ThemeService.primary
                }
                GradientStop {
                    position: 1
                    color: ThemeService.accent
                }
            }
        }

        Image {
            id: shown

            anchors.fill: parent
            source: root.shownPath === "" ? "" : `file://${root.shownPath}`
            sourceSize.width: root.decodeWidth
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            // Kept until the picture that replaces it below is ready.
            onStatusChanged: root.settle()
        }

        Item {
            width: parent.width * root.wipe
            height: parent.height
            clip: true
            visible: root.incomingPath !== ""

            Image {
                id: incoming

                width: picture.width
                height: picture.height
                source: root.incomingPath === "" ? "" : `file://${root.incomingPath}`
                sourceSize.width: root.decodeWidth
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                onStatusChanged: {
                    if (incoming.status === Image.Ready)
                        root.startWipe();
                    else if (incoming.status === Image.Error)
                        root.incomingPath = "";
                }
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: picture
        blurEnabled: true
        blur: 0.7
        blurMax: 40
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    Rectangle {
        id: mask

        anchors.fill: parent
        radius: ThemeService.radius
        visible: false
        layer.enabled: true
    }

    // Keeps the text readable over any picture: the panel's colour, stronger
    // behind the text.
    Rectangle {
        anchors.fill: parent
        radius: ThemeService.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal

            GradientStop {
                position: 0
                color: Qt.alpha(ThemeService.surface, 0.7)
            }
            GradientStop {
                position: 0.55
                color: Qt.alpha(ThemeService.surface, 0.3)
            }
            GradientStop {
                position: 1
                color: Qt.alpha(ThemeService.surface, 0.6)
            }
        }
    }

    Column {
        id: time

        anchors.left: parent.left
        anchors.leftMargin: ThemeService.spacingLg
        anchors.verticalCenter: parent.verticalCenter

        TextLabel {
            size: "display"
            heading: true
            text: TranslationService.tr(`dashboard.greeting.${Logic.greetingPeriod(clock.date.getHours())}`)
        }

        TextLabel {
            font.pixelSize: Math.round(ThemeService.textSizeXl * 2.6)
            font.bold: true
            mono: true
            text: clock.date.toLocaleString(TranslationService.locale, "HH:mm")
        }

        TextLabel {
            width: Math.min(implicitWidth, root.width - weather.width - 3 * ThemeService.spacingLg)
            elide: Text.ElideRight
            tone: "muted"
            text: {
                const t = clock.date.toLocaleString(TranslationService.locale, "dddd");
                return `${t.charAt(0).toLocaleUpperCase()}${t.slice(1)}, ${clock.date.toLocaleString(TranslationService.locale, TranslationService.dateFormat)}`;
            }
        }
    }

    Row {
        id: weather

        readonly property var current: WeatherService.weather?.current ?? null

        anchors.right: parent.right
        anchors.rightMargin: ThemeService.spacingLg
        anchors.verticalCenter: parent.verticalCenter
        visible: WeatherService.enabled && weather.current !== null
        width: visible ? implicitWidth : 0
        spacing: ThemeService.spacingMd

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: weather.current?.icon ?? "unknown"
            size: "xl"
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter

            TextLabel {
                font.pixelSize: Math.round(ThemeService.textSizeXl * 1.4)
                mono: true
                text: `${weather.current?.temperature ?? ""}${WeatherService.units}`
            }

            TextLabel {
                tone: "muted"
                text: TranslationService.tr(`weather.condition.${weather.current?.condition ?? "unknown"}`)
            }

            TextLabel {
                size: "sm"
                tone: "muted"
                text: WeatherService.location?.name ?? ""
                visible: text !== ""
            }
        }
    }
}
