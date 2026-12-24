pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.theme
import "dashboardLogic.js" as Logic
import "../../components/icons/iconLogic.js" as Icons

// The page editor of the dashboard (P5-026), shown above the tiles while a
// page is edited: its name (empty for the built-in name), its icon chosen
// from a grid of mao-shell's icons, moving it up or down the sidebar, a new
// page, and deleting it (only the user's own pages; a second click within a
// few seconds confirms). Every change is asked of the owner through
// `changed(pages, show)`: the new page list, and the page to show after it
// ("" to stay).
//
// Properties: pages (normalized), page (the one edited).
Column {
    id: root

    property var pages: []
    property var page: null

    readonly property int index: root.pages.findIndex(p => p.id === root.page?.id)
    readonly property bool builtIn: Logic.isBuiltInPage(root.page?.id ?? "")
    readonly property string currentIcon: Logic.pageIcon(root.page)
    property bool confirmingDelete: false

    signal changed(var pages, string show)

    spacing: ThemeService.spacingSm

    onPageChanged: {
        root.confirmingDelete = false;
        if (!nameField.activeFocus)
            nameField.text = root.page?.name ?? "";
    }

    // Typing is saved after a short pause, not on every key.
    Timer {
        id: nameSaver

        interval: 600
        onTriggered: root.changed(Logic.updatePage(root.pages, root.page?.id ?? "", { name: nameField.text }), "")
    }

    Timer {
        id: deleteTimeout

        interval: 4000
        onTriggered: root.confirmingDelete = false
    }

    TextLabel {
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("dashboard.page.name")
    }

    TextField {
        id: nameField

        width: Math.min(root.width, Math.round(ThemeService.textSize * 22))
        maximumLength: 40
        label: TranslationService.tr("dashboard.page.name")
        placeholder: {
            const title = Logic.pageTitle({ id: root.page?.id ?? "" });
            return title.key === "" ? title.text : TranslationService.tr(title.key);
        }
        onEdited: nameSaver.restart()
        onAccepted: {
            nameSaver.stop();
            nameSaver.triggered();
        }
        Component.onCompleted: nameField.text = root.page?.name ?? ""
    }

    TextLabel {
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("dashboard.page.icon")
    }

    Flow {
        width: root.width
        spacing: 2

        Repeater {
            model: Icons.NAMES.filter(n => n !== "unknown")

            IconButton {
                required property string modelData

                icon: modelData
                iconSize: "normal"
                label: modelData
                selected: modelData === root.currentIcon
                onClicked: root.changed(Logic.updatePage(root.pages, root.page?.id ?? "", { icon: modelData }), "")
            }
        }
    }

    Flow {
        width: root.width
        spacing: ThemeService.spacingSm

        ActionButton {
            enabled: root.index > 0
            text: TranslationService.tr("dashboard.page.up")
            onClicked: root.changed(Logic.movePage(root.pages, root.index, root.index - 1), "")
        }

        ActionButton {
            enabled: root.index >= 0 && root.index < root.pages.length - 1
            text: TranslationService.tr("dashboard.page.down")
            onClicked: root.changed(Logic.movePage(root.pages, root.index, root.index + 1), "")
        }

        ActionButton {
            enabled: root.pages.length < Logic.PAGES_MAX
            text: TranslationService.tr("dashboard.page.add")
            onClicked: {
                const result = Logic.addPage(root.pages, "", "");
                if (result.id !== "")
                    root.changed(result.pages, result.id);
            }
        }

        ActionButton {
            visible: !root.builtIn
            destructive: true
            text: TranslationService.tr(root.confirmingDelete ? "dashboard.page.deleteConfirm" : "dashboard.page.delete")
            onClicked: {
                if (!root.confirmingDelete) {
                    root.confirmingDelete = true;
                    deleteTimeout.restart();
                    return;
                }
                deleteTimeout.stop();
                root.confirmingDelete = false;
                const next = root.pages[root.index - 1]?.id ?? "general";
                root.changed(Logic.removePage(root.pages, root.page?.id ?? ""), next);
            }
        }
    }
}
