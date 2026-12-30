pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.config
import qs.services.session
import qs.services.theme

// The boot menu's look (P5-037, settings field kind "bootTheme"): how it will
// look, whether it is applied, and the two buttons, which open a terminal.
// Only asks: BootThemeService and scripts/boot-theme.sh do the rest.
Column {
    id: root

    property string error: ""
    readonly property string status: BootThemeService.status
    readonly property bool applied: root.status === "applied" || root.status === "outdated"

    spacing: ThemeService.spacingMd
    topPadding: ThemeService.spacingSm

    function open(action) {
        const key = action === "apply" ? BootThemeService.apply() : BootThemeService.revert();
        root.error = key === "" ? "" : TranslationService.tr(key);
    }

    Component.onCompleted: {
        BootThemeService.refresh();
        BootThemeService.preview();
    }

    // The wallpaper or the colours changed while this is open.
    Connections {
        target: BootThemeService

        function onLookChanged() {
            again.restart();
        }
    }

    Timer {
        id: again

        interval: 1500
        onTriggered: BootThemeService.preview()
    }

    Image {
        id: picture

        visible: BootThemeService.previewSource !== ""
        width: parent.width
        height: visible && implicitWidth > 0 ? Math.round(width * implicitHeight / implicitWidth) : 0
        source: BootThemeService.previewSource
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: false
        Accessible.role: Accessible.Graphic
        Accessible.name: TranslationService.tr("settings.boot.preview")
    }

    Note {
        text: BootThemeService.previewStatus === "making" ? TranslationService.tr("settings.boot.making")
            : BootThemeService.previewStatus === "failed" ? TranslationService.tr("settings.boot.previewFailed")
            : BootThemeService.previewStatus === "ready" ? TranslationService.tr("settings.boot.preview") : ""
    }

    TextLabel {
        width: parent.width
        wrapMode: Text.Wrap
        text: root.status === "initializing" ? "" : TranslationService.tr(`settings.boot.${root.status}`)
        visible: text !== ""
    }

    Row {
        visible: root.status !== "missing" && root.status !== "initializing"
        spacing: ThemeService.spacingSm

        ActionButton {
            emphasized: root.status !== "applied"
            text: TranslationService.tr("settings.boot.apply")
            onClicked: root.open("apply")
        }

        ActionButton {
            visible: root.applied
            text: TranslationService.tr("settings.boot.revert")
            onClicked: root.open("revert")
        }
    }

    Note {
        visible: root.error !== ""
        text: root.error
    }

    component Note: TextLabel {
        width: root.width
        visible: text !== ""
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
    }
}
