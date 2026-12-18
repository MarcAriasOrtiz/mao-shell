pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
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
// lock module), the screen starts as that capture, sharp (with the power
// menu, its blurred backdrop), and blurs and darkens slowly into the lock
// screen (`veil` 0 -> 1: LockBackdrop, blurred once, fades in over it)
// while the clock and field come in. After the right password the clock and
// field fade out (`leaving`); the lock module then unlocks under a curtain
// with the same picture, which fades away over the desktop. Without a
// capture the blurred wallpaper fades in.
WlSessionLockSurface {
    id: root

    // Set by the lock module once PAM accepted: the clock and field go.
    property bool leaving: false
    // File URL of this monitor's capture, or "".
    property string capture: ""
    // Captures were taken (set from the start: the surface learns its
    // monitor, and so its capture, a moment after it is made). The screen
    // then starts as the capture and only blurs; a monitor whose capture
    // failed starts from the palette's surface.
    property bool expected: false
    property bool shown: false
    // A capture that could be read (a monitor that did not draw in time has
    // none).
    readonly property bool captured: root.capture !== "" && sharp.status === Image.Ready
    readonly property string wallpaper: WallpaperService.current
    // How far the background is blurred and darkened: 0 as captured, 1
    // locked.
    property real veil: root.shown ? 1 : 0
    // Set by the lock module when the blur carries on from a motion already
    // under way (the power menu's buttons leaving): it starts at speed.
    property bool quickStart: false

    Behavior on veil {
        NumberAnimation {
            duration: ThemeService.moving ? 2000 : 0
            easing.type: root.quickStart ? Easing.OutCubic : Easing.InOutCubic
        }
    }
    // The clock and field: 1 shown, 0 gone (on the way out).
    property real content: root.leaving ? 0 : 1

    Behavior on content {
        NumberAnimation {
            duration: ThemeService.moving ? 450 : ThemeService.fadeDuration
            easing.type: Easing.InOutQuad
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
        // With captures the screen is there at once: it only blurs.
        opacity: root.expected || root.shown ? 1 : 0

        Behavior on opacity {
            enabled: !root.expected

            NumberAnimation {
                duration: root.fade
                easing.type: Easing.InOutQuad
            }
        }

        // The capture as it was.
        Image {
            id: sharp

            anchors.fill: parent
            visible: root.captured
            source: root.capture
            sourceSize.width: 1920
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            cache: false
        }

        LockBackdrop {
            id: backdrop

            anchors.fill: parent
            source: root.captured ? root.capture : root.wallpaper === "" ? "" : `file://${root.wallpaper}`
            fallback: root.wallpaper === "" ? "" : `file://${root.wallpaper}`
            sync: root.expected
            opacity: root.expected ? root.veil : backdrop.ready ? 1 : 0

            Behavior on opacity {
                enabled: !root.expected

                NumberAnimation {
                    duration: root.fade
                    easing.type: Easing.InOutQuad
                }
            }
        }

        Column {
            id: middle

            opacity: root.content * (root.expected ? root.veil : 1)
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
