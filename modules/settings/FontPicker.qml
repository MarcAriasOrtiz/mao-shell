pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.inputs
import qs.components.layouts
import qs.components.panels
import qs.components.text
import qs.services.config
import qs.services.focus
import qs.services.theme
import "fontLogic.js" as Logic

// Chooses one installed font family (P5-015, settings field kind "font"): a
// drop-down box with the current family, drawn in itself, and a chevron. A
// click (or Enter, Return, Space, Down) opens the list floating over the
// window, below the box or above it when there is more room there: a search
// of the installed families, each name drawn in its own font, "System
// default" (value "") first. Escape, a click or a wheel outside, or a change
// of the window's size closes it. Only asks: the owner saves
// `requested(family)` and updates `value`.
FocusScope {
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

    // Where the list sits in the window, worked out when it opens.
    property real popupX: 0
    property real popupY: 0
    property bool above: false

    readonly property Item host: root.Window.contentItem
    readonly property int rowHeight: Math.round(ThemeService.textSize * 2.6)
    readonly property int maxRows: 8

    implicitWidth: Math.round(420 * ThemeService.uiScale)
    implicitHeight: box.height

    function choose(family: string) {
        root.close();
        if (family !== root.value)
            root.requested(family);
    }

    function nameOf(family: string): string {
        return family === "" ? TranslationService.tr("settings.font.default") : family;
    }

    function show() {
        if (root.host === null)
            return;
        if (root.families.length === 0)
            root.families = Array.from(Qt.fontFamilies());
        const p = box.mapToItem(root.host, 0, 0);
        const wanted = popup.fullHeight + ThemeService.spacingSm;
        const below = root.host.height - (p.y + box.height);
        root.above = below < wanted && p.y > below;
        root.popupX = Math.max(0, Math.min(p.x, root.host.width - box.width));
        root.popupY = root.above ? Math.max(0, p.y - wanted) : p.y + box.height + ThemeService.spacingSm;
        query.text = "";
        root.open = true;
        query.forceActiveFocus();
    }

    function close() {
        if (!root.open)
            return;
        root.open = false;
        box.forceActiveFocus();
    }

    function toggle() {
        if (root.open)
            root.close();
        else
            root.show();
    }

    // The box.
    Rectangle {
        id: box

        readonly property bool hovered: pointer.containsMouse

        width: Math.min(parent.width, Math.round(420 * ThemeService.uiScale))
        height: name.implicitHeight + 2 * ThemeService.spacing
        radius: ThemeService.radius
        color: ThemeService.surfaceElevated
        border.width: 1
        border.color: root.open ? ThemeService.primary : box.hovered ? ThemeService.textMuted : ThemeService.border
        focus: true
        activeFocusOnTab: true

        Accessible.role: Accessible.ComboBox
        Accessible.name: root.label
        Accessible.description: root.nameOf(root.value)
        Accessible.onPressAction: root.toggle()

        Keys.onReturnPressed: root.toggle()
        Keys.onEnterPressed: root.toggle()
        Keys.onSpacePressed: root.toggle()
        Keys.onDownPressed: root.show()

        TextLabel {
            id: name

            anchors.left: parent.left
            anchors.leftMargin: ThemeService.spacingMd
            anchors.right: chevron.left
            anchors.rightMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            font.family: root.value === "" ? root.fallback : root.value
            text: root.nameOf(root.value)
        }

        Icon {
            id: chevron

            anchors.right: parent.right
            anchors.rightMargin: ThemeService.spacingMd
            anchors.verticalCenter: parent.verticalCenter
            name: root.open && !root.above ? "chevron-up" : "chevron-down"
            size: "sm"
            tone: "muted"
        }

        FocusRing {
            shown: box.activeFocus
            radius: ThemeService.radius
        }

        MouseArea {
            id: pointer

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggle()
        }
    }

    // The size of the window changes where the box is: close rather than
    // float somewhere else.
    Connections {
        target: root.open ? root.host : null

        function onWidthChanged() {
            root.close();
        }

        function onHeightChanged() {
            root.close();
        }
    }

    // The list, floating over the whole window while open.
    FocusScope {
        id: layer

        parent: root.open && root.host !== null ? root.host : root
        visible: root.open
        width: parent?.width ?? 0
        height: parent?.height ?? 0
        z: 1000

        Keys.onEscapePressed: root.close()

        // A click or a wheel outside the list closes it; the page does not
        // scroll under it.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => {
                mouse.accepted = true;
                root.close();
            }
            onWheel: wheel => {
                wheel.accepted = true;
                root.close();
            }
        }

        Surface {
            id: popup

            readonly property real listHeight: Math.max(1, Math.min(root.maxRows, list.count)) * root.rowHeight
            // Its height with every row shown, for placing it before it opens.
            readonly property real fullHeight: query.height + root.maxRows * root.rowHeight + ThemeService.spacingSm + 2 * popup.padding

            x: root.popupX
            y: root.above ? root.popupY + popup.fullHeight - popup.height : root.popupY
            width: box.width
            height: query.height + ThemeService.spacingSm + popup.listHeight + 2 * popup.padding
            elevated: true
            bordered: true
            padding: ThemeService.spacingSm

            // Keeps clicks on the list's own background from closing it.
            MouseArea {
                width: popup.width - 2 * popup.padding
                height: popup.height - 2 * popup.padding
                acceptedButtons: Qt.AllButtons
                onWheel: wheel => wheel.accepted = true
            }

            Column {
                width: popup.width - 2 * popup.padding
                spacing: ThemeService.spacingSm

                TextField {
                    id: query

                    width: parent.width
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

                    width: parent.width
                    implicitHeight: popup.listHeight
                    label: root.label
                    emptyText: TranslationService.tr("settings.font.none")
                    model: root.rows
                    showCurrent: list.activeFocus && FocusService.keyboard
                    onActivated: index => root.choose(root.rows[index] ?? "")

                    delegate: Item {
                        id: row

                        required property string modelData

                        width: ListView.view?.width ?? 0
                        height: root.rowHeight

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
                            elide: Text.ElideRight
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
        }
    }
}
