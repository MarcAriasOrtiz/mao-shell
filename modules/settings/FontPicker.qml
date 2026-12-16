pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.inputs
import qs.components.layouts
import qs.components.text
import qs.services.config
import qs.services.focus
import qs.services.theme
import "fontLogic.js" as Logic

// Chooses one installed font family (P5-015, settings field kind "font"):
// the current one, drawn in itself, and a button that opens a search of the
// installed families, each name drawn in its own font; "System default"
// (value "") comes first. Only asks: the owner saves `requested(family)`
// and updates `value`.
Column {
    id: root

    // The chosen family, "" for the system's default.
    property string value: ""
    // The font the system's default stands for here (sans-serif, monospace).
    property string fallback: "sans-serif"
    property string label: ""
    property bool open: false

    signal requested(string family)

    // Read once, when the list is first opened.
    property var families: []
    readonly property var rows: root.open ? Logic.rows(root.families, query.text, root.value) : []

    function choose(family: string) {
        root.open = false;
        if (family !== root.value)
            root.requested(family);
    }

    function nameOf(family: string): string {
        return family === "" ? TranslationService.tr("settings.font.default") : family;
    }

    onOpenChanged: {
        if (!root.open)
            return;
        if (root.families.length === 0)
            root.families = Qt.fontFamilies();
        query.text = "";
        query.forceActiveFocus();
    }

    spacing: ThemeService.spacingSm

    Row {
        spacing: ThemeService.spacingSm

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Math.round(ThemeService.textSize * 18))
            size: "lg"
            font.family: root.value === "" ? root.fallback : root.value
            text: root.nameOf(root.value)
        }

        ActionButton {
            anchors.verticalCenter: parent.verticalCenter
            text: TranslationService.tr(root.open ? "settings.font.close" : "settings.font.choose")
            onClicked: root.open = !root.open
        }
    }

    TextField {
        id: query

        visible: root.open
        width: Math.min(parent.width, 420)
        icon: "search"
        placeholder: TranslationService.tr("settings.font.search")
        label: root.label
        maximumLength: 64
        onAccepted: {
            if (list.count > 0)
                root.choose(root.rows[Math.max(0, list.currentIndex)]);
        }
        Keys.onDownPressed: list.forceActiveFocus()
    }

    ScrollList {
        id: list

        readonly property int rowHeight: Math.round(ThemeService.textSize * 2.6)

        visible: root.open
        width: Math.min(parent.width, 420)
        implicitHeight: root.open ? Math.max(1, Math.min(8, list.count)) * list.rowHeight : 0
        label: root.label
        emptyText: TranslationService.tr("settings.font.none")
        model: root.rows
        showCurrent: list.activeFocus && FocusService.keyboard
        onActivated: index => root.choose(root.rows[index] ?? "")

        delegate: Item {
            id: row

            required property string modelData

            width: ListView.view?.width ?? 0
            height: list.rowHeight

            Accessible.role: Accessible.ListItem
            Accessible.name: root.nameOf(row.modelData)
            Accessible.onPressAction: root.choose(row.modelData)

            Rectangle {
                anchors.fill: parent
                radius: ThemeService.radiusSm
                color: ThemeService.surfaceHovered
                visible: rowPointer.containsMouse
            }

            Icon {
                id: mark

                anchors.left: parent.left
                anchors.leftMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                name: "check"
                opacity: row.modelData === root.value ? 1 : 0
            }

            TextLabel {
                anchors.left: mark.right
                anchors.leftMargin: ThemeService.spacing
                anchors.right: parent.right
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                font.family: row.modelData === "" ? root.fallback : row.modelData
                font.bold: row.modelData === root.value
                text: root.nameOf(row.modelData)
            }

            MouseArea {
                id: rowPointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.choose(row.modelData)
            }
        }
    }
}
