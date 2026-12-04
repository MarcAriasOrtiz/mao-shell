pragma ComponentBehavior: Bound

import QtQuick
import qs.components.inputs
import qs.components.layouts
import qs.components.panels
import qs.services.applications
import qs.services.config
import qs.services.panels
import qs.services.theme
import "launcherLogic.js" as Logic

// The launcher's content. The search field keeps the focus: arrows and Page
// Up/Down move the selection and Enter launches it. The field stays in place
// while the list grows and shrinks. Matching settings (COMPONENT_SPECS.md
// §19.7) come after the first three applications and open the settings window
// on them.
FocusScope {
    id: root

    readonly property int rowHeight: ThemeService.textSize + ThemeService.textSizeSm + 2 * ThemeService.spacingMd + ThemeService.spacingSm
    readonly property real topSpace: Math.round(root.height * 0.2)
    readonly property var apps: ApplicationService.search(field.text)
    readonly property var settings: SettingsService.search(field.text, 3).map(s => ({
        kind: "setting", id: `setting:${s.section}:${s.path}`, section: s.section, path: s.path,
        name: s.label, description: s.path === "" ? TranslationService.tr("launcher.settingsSection") : s.sectionTitle, icon: s.icon
    }))
    readonly property var results: root.apps.slice(0, 3).concat(root.settings, root.apps.slice(3))

    function launch(index: int) {
        const app = root.results[index] ?? null;
        if (app === null)
            return;
        if (app.kind === "setting") {
            SettingsService.openSection(app.section, app.path);
            PanelService.close("launcher");
            return;
        }
        const error = ApplicationService.launch(app.id);
        if (error === "")
            PanelService.close("launcher");
        else
            field.error = TranslationService.tr(error);
    }

    function move(step: int) {
        if (list.count > 0)
            list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + step));
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Down)
            root.move(1);
        else if (event.key === Qt.Key_Up)
            root.move(-1);
        else if (event.key === Qt.Key_PageDown)
            root.move(list.rows);
        else if (event.key === Qt.Key_PageUp)
            root.move(-list.rows);
        else
            return;
        event.accepted = true;
    }

    LoggingCategory {
        id: log
        name: "mao.modules.launcher"
        defaultLogLevel: LoggingCategory.Info
    }

    // Opening time, for validation: the first frame with the list.
    Connections {
        id: firstFrame

        target: root.Window.window
        ignoreUnknownSignals: true

        function onFrameSwapped() {
            firstFrame.enabled = false;
            console.debug(log, `first frame, ${list.count} applications`);
        }
    }

    Surface {
        id: box

        anchors.horizontalCenter: parent.horizontalCenter
        y: root.topSpace
        width: Logic.width(root.width - 2 * ThemeService.spacingXl, ConfigService.values.launcher?.widthPercent)
        height: field.height + list.height + ThemeService.spacingMd + 2 * box.padding
        translucent: true
        bordered: true
        radius: ThemeService.radiusLg
        padding: ThemeService.spacingLg

        Behavior on height {
            NumberAnimation {
                duration: ThemeService.durationFast
                easing.type: ThemeService.easing
            }
        }

        // Clicks on the box do not close the launcher.
        MouseArea {
            anchors.fill: parent
            anchors.margins: -box.padding
            acceptedButtons: Qt.AllButtons
        }

        TextField {
            id: field

            width: parent.width
            focus: true
            icon: "search"
            maximumLength: 256
            placeholder: TranslationService.tr("launcher.placeholder")
            onEdited: field.error = ""
            onAccepted: root.launch(list.currentIndex)
        }

        ScrollList {
            id: list

            readonly property int rows: Logic.rows(root.results.length, root.rowHeight, root.height - root.topSpace - field.height - 2 * box.padding - 3 * ThemeService.spacingXl)

            anchors.top: field.bottom
            anchors.topMargin: ThemeService.spacingMd
            width: parent.width
            height: list.rows * root.rowHeight
            model: root.results
            label: TranslationService.tr("launcher.results")
            emptyText: TranslationService.tr("launcher.empty")
            onActivated: index => root.launch(index)
            // A new result list starts at its best match.
            onCountChanged: list.select()
            onModelChanged: list.select()
            Component.onCompleted: list.select()

            function select() {
                list.currentIndex = list.count > 0 ? 0 : -1;
            }

            delegate: LauncherRow {
                height: root.rowHeight
                onLaunched: root.launch(index)
                onPointed: list.currentIndex = index
            }
        }
    }
}
