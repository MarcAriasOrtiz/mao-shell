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
// is handed to LockService.
//
// With a capture of the monitor taken just before locking (`capture`, the
// lock module), the screen starts as that capture, sharp, and blurs and
// darkens into the lock screen (`veil` 0 -> 1: a blurred copy, made once,
// fades in over it) while the clock and field
// fade in and rise a little; after the right password they fade out and the
// capture comes back into focus before the session is unlocked
// (`leaving`). Without one, the blurred wallpaper fades in and out.
WlSessionLockSurface {
    id: root

    // Set by the lock module once PAM accepted: fade out, then unlock.
    property bool leaving: false
    // File URL of this monitor's capture, or "".
    property string capture: ""
    property bool shown: false
    readonly property bool captured: root.capture !== ""
    readonly property string wallpaper: WallpaperService.current
    // How far the background is blurred and darkened: 0 sharp, 1 locked.
    property real veil: root.shown && !root.leaving ? 1 : 0

    Behavior on veil {
        NumberAnimation {
            duration: ThemeService.moving ? 750 : 0
            easing.type: Easing.InOutCubic
        }
    }
    // Longer than a panel's fade: the whole screen changes.
    readonly property int fade: ThemeService.fadeDuration === 0 ? 0 : Math.max(ThemeService.fadeDuration, ThemeService.durationSlow * 1.5)

    color: ThemeService.surface

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Item {
        id: stage

        anchors.fill: parent
        focus: true
        // With a capture the screen never fades: it blurs.
        opacity: root.captured || root.shown && !root.leaving ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: root.fade
                easing.type: Easing.InOutQuad
            }
        }

        // The capture (or the wallpaper), blurred and darkened by `veil`.
        Image {
            id: picture

            anchors.fill: parent
            visible: false
            source: root.captured ? root.capture : root.wallpaper === "" ? "" : `file://${root.wallpaper}`
            // Blurred: a smaller picture costs less and looks the same.
            sourceSize.width: 960
            fillMode: Image.PreserveAspectCrop
            // The capture must be there at once: it is what the screen showed.
            asynchronous: !root.captured
            cache: false
        }

        // The capture as it was, sharp, under the blurred one.
        Image {
            anchors.fill: parent
            visible: root.captured
            source: root.captured ? root.capture : ""
            sourceSize.width: 1920
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            cache: false
        }

        // Blurred once (the source does not change); the way in and out
        // only fades it over the sharp capture, which keeps it smooth: a
        // blur radius changing every frame would blur the whole screen
        // again each time.
        MultiEffect {
            anchors.fill: parent
            opacity: picture.status !== Image.Ready ? 0 : root.captured ? root.veil : 1

            Behavior on opacity {
                enabled: !root.captured

                NumberAnimation {
                    duration: root.fade
                    easing.type: Easing.InOutQuad
                }
            }
            source: picture
            blurEnabled: true
            blur: 1
            blurMax: 64
            brightness: -0.18
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(ThemeService.surface, 0.35 * (root.captured ? root.veil : 1))
        }

        Column {
            id: middle

            opacity: root.captured ? root.veil : 1
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.shown && !root.leaving || !ThemeService.moving ? 0 : Math.round(ThemeService.textSize * 1.5)

            Behavior on anchors.verticalCenterOffset {
                NumberAnimation {
                    duration: root.fade
                    easing.type: Easing.OutCubic
                }
            }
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

    Component.onCompleted: {
        root.shown = true;
        password.forceActiveFocus();
    }
}
