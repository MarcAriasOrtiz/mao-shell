import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.motion
import qs.components.text
import qs.services.config
import qs.services.layout
import qs.services.notifications
import qs.services.panels
import qs.services.screenshot
import qs.services.session
import qs.services.theme

// One quick action of the General Dashboard (COMPONENT_SPECS.md §21.4). Only
// actions whose integration exists are created (dashboardLogic.quickActions).
// A toggle (Do Not Disturb) shows its state with a fill and a check mark, not
// only colour, and changes only when the service reports it.
//
// Properties: name, icon, compact (icon only, on a tile: its name is the
// accessible name). Keyboard: Tab, then Space, Enter or Return.
Item {
    id: root

    property string name: ""
    property string icon: ""
    property bool compact: false

    readonly property bool on: root.name === "doNotDisturb" && DoNotDisturbService.active
    readonly property string text: TranslationService.tr(`dashboard.action.${root.name}`)

    function trigger() {
        if (root.name === "lock") {
            PanelService.close("dashboard");
            LockService.lock();
        } else if (root.name === "settings") {
            SettingsService.openSection("", "");
            PanelService.close("dashboard");
        } else if (root.name === "screenshot") {
            // The dashboard closes first, so it is not in the screenshot.
            PanelService.close("dashboard");
            ScreenshotService.take("region", 400);
        } else if (root.name === "editBars") {
            // Entering edit mode closes the dashboard.
            EditModeService.enter();
        } else if (root.name === "screenshotFolder") {
            PanelService.close("dashboard");
            ScreenshotService.openFolder();
        } else if (root.name === "doNotDisturb") {
            if (DoNotDisturbService.active)
                DoNotDisturbService.turnOff();
            else
                DoNotDisturbService.turnOn();
        }
    }

    width: root.compact ? Math.round(ThemeService.textSize * 3) : Math.round(ThemeService.textSize * 7.5)
    height: root.compact ? root.width : Math.round(ThemeService.textSize * 5)
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: root.text
    Accessible.checkable: root.name === "doNotDisturb"
    Accessible.checked: root.on
    Accessible.onPressAction: root.trigger()

    Keys.onReturnPressed: root.trigger()
    Keys.onEnterPressed: root.trigger()
    Keys.onSpacePressed: root.trigger()

    Rectangle {
        id: background

        anchors.fill: parent
        radius: ThemeService.radius
        color: root.on ? ThemeService.primary : pointer.containsMouse ? ThemeService.surfaceHovered : root.compact ? ThemeService.surface : ThemeService.surfaceElevated

        Behavior on color {
            ColorFade {}
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: background.radius
    }

    Icon {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: ThemeService.spacingSm
        visible: root.on && !root.compact
        name: "check"
        size: "sm"
        tone: "surface"
    }

    Column {
        anchors.centerIn: parent
        spacing: ThemeService.spacingSm

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: root.icon
            size: "md"
            tone: root.on ? "surface" : "normal"
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !root.compact
            size: "sm"
            text: root.text
            color: root.on ? ThemeService.surface : ThemeService.text
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.trigger()
    }
}
