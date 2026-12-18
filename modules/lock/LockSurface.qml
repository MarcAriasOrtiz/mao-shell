pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import qs.components.icons
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.session
import qs.services.system
import qs.services.theme
import qs.services.wallpaper
import qs.services.weather

// The lock screen of one monitor (P5-017, §30.2): the current wallpaper
// blurred (the palette's surface without one), a large clock, the date, the
// weather, the battery when there is one, and the password field (focused;
// Enter tries it, Escape clears it). The typed text is cleared as soon as it
// is handed to LockService. Nothing moves.
WlSessionLockSurface {
    id: root

    readonly property string wallpaper: WallpaperService.current

    color: ThemeService.surface

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Item {
        id: stage

        anchors.fill: parent
        focus: true

        // The wallpaper, blurred and darkened.
        Image {
            id: picture

            anchors.fill: parent
            visible: false
            source: root.wallpaper === "" ? "" : `file://${root.wallpaper}`
            sourceSize.width: 1280
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }

        MultiEffect {
            anchors.fill: parent
            visible: picture.status === Image.Ready
            source: picture
            blurEnabled: true
            blur: 1
            blurMax: 64
            brightness: -0.18
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(ThemeService.surface, 0.35)
        }

        Column {
            id: middle

            anchors.centerIn: parent
            width: Math.min(parent.width - 2 * ThemeService.spacingXl, Math.round(ThemeService.textSize * 30))
            spacing: ThemeService.spacingLg

            TextLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                heading: true
                mono: true
                font.pixelSize: Math.round(ThemeService.textSizeXl * 5)
                text: clock.date.toLocaleTimeString(TranslationService.locale, "HH:mm")
            }

            TextLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                font.pixelSize: Math.round(ThemeService.textSizeXl * 1.2)
                text: {
                    const t = clock.date.toLocaleString(TranslationService.locale, "dddd");
                    return `${t.charAt(0).toLocaleUpperCase()}${t.slice(1)}, ${clock.date.toLocaleString(TranslationService.locale, TranslationService.dateFormat)}`;
                }
            }

            // Weather and battery, discreet.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: ThemeService.spacingXl

                Row {
                    readonly property var current: WeatherService.weather?.current ?? null

                    visible: WeatherService.enabled && current !== null
                    spacing: ThemeService.spacingSm

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: parent.current?.icon ?? "unknown"
                    }

                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        mono: true
                        text: `${parent.current?.temperature ?? ""}${WeatherService.units}`
                    }
                }

                Row {
                    visible: PowerService.battery !== null
                    spacing: ThemeService.spacingSm

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: PowerService.battery?.charging ? "battery-charging" : "battery"
                    }

                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        mono: true
                        text: `${PowerService.battery?.percent ?? ""} %`
                    }
                }
            }

            Item {
                width: 1
                height: ThemeService.spacingXl
            }

            TextField {
                id: password

                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, Math.round(ThemeService.textSize * 22))
                secret: true
                focus: true
                icon: "lock"
                enabled: !LockService.busy
                label: TranslationService.tr("lock.password")
                placeholder: TranslationService.tr(LockService.busy ? "lock.checking" : "lock.password")
                onAccepted: {
                    const typed = password.text;
                    password.clear();
                    LockService.submit(typed);
                }
                Keys.onEscapePressed: password.clear()
            }

            TextLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: text !== ""
                color: ThemeService.error
                text: LockService.message === "" ? ""
                    : `${TranslationService.tr(LockService.message)}${LockService.failures > 1 ? ` (${LockService.failures})` : ""}`
            }

            TextLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: text !== ""
                size: "sm"
                tone: "muted"
                text: LockService.pamMessage
            }

            // The layout the password is typed with.
            TextLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: KeyboardLayoutService.multiple
                size: "sm"
                tone: "muted"
                mono: true
                text: KeyboardLayoutService.label
            }
        }
    }

    // The field gets the focus again after an attempt.
    Connections {
        target: LockService

        function onBusyChanged() {
            if (!LockService.busy)
                password.forceActiveFocus();
        }
    }

    Component.onCompleted: password.forceActiveFocus()
}
