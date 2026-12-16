pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.layouts
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.tray
import qs.services.focus

// The menu of one tray item, drawn in the bar's panel instead of a native
// menu (COMPONENT_SPECS.md §23). Submenus open in place, with a back button.
// The last row hides the item from the bar, or shows it again.
//
// Properties: itemKey (TrayService key). Signal: done() - an entry was chosen.
// Keyboard: arrows and Enter (ScrollList); Left or Backspace go back a level.
Column {
    id: root

    property string itemKey: ""
    // Submenus opened, innermost last (Quickshell's QsMenuEntry objects).
    property var stack: []

    readonly property var item: TrayService.items.find(i => i.key === root.itemKey) ?? null
    readonly property var entries: TrayService.entries(opener)
    readonly property int rowHeight: Math.round(ThemeService.textSize * 2.4)
    readonly property int separatorHeight: ThemeService.spacing

    signal done()

    width: Math.round(280 * ThemeService.uiScale)
    spacing: ThemeService.spacingSm

    function back() {
        if (root.stack.length > 0)
            root.stack = root.stack.slice(0, -1);
    }

    // qmllint disable missing-property
    function choose(index: int) {
        const entry = opener.children.values[index] ?? null;
        if (entry === null || entry.isSeparator || !entry.enabled)
            return;
        if (entry.hasChildren) {
            root.stack = root.stack.concat([entry]);
            return;
        }
        entry.triggered();
        root.done();
    }
    // qmllint enable missing-property

    onItemKeyChanged: root.stack = []
    // The item went away while its menu was open.
    onItemChanged: {
        if (root.item === null)
            root.done();
    }

    QsMenuOpener {
        id: opener

        menu: root.stack.length > 0 ? root.stack[root.stack.length - 1] : TrayService.menu(root.itemKey)
    }

    Item {
        width: parent.width
        height: Math.max(backButton.height, title.implicitHeight)

        IconButton {
            id: backButton

            visible: root.stack.length > 0
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            icon: "chevron-left"
            iconSize: "normal"
            label: TranslationService.tr("tray.back")
            onClicked: root.back()
        }

        TextLabel {
            id: title

            anchors.left: backButton.visible ? backButton.right : parent.left
            anchors.leftMargin: backButton.visible ? ThemeService.spacingSm : ThemeService.spacing
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.item === null ? "" : (root.item.title || root.item.tooltipTitle || root.item.id)
            size: "xl"
            heading: true
            elide: Text.ElideRight
        }
    }

    TextLabel {
        visible: root.item !== null && !root.item.hasMenu
        width: parent.width
        leftPadding: ThemeService.spacing
        text: TranslationService.tr("tray.noMenu")
        tone: "muted"
        wrapMode: Text.Wrap
    }

    ScrollList {
        id: list

        visible: root.entries.length > 0
        width: parent.width
        implicitHeight: Math.min(root.entries.reduce((sum, e) => sum + (e.separator ? root.separatorHeight : root.rowHeight), 0), root.rowHeight * 12)
        focus: true
        showCurrent: list.activeFocus && FocusService.keyboard
        label: root.item?.title ?? ""
        // By index, so a check mark change does not rebuild the rows.
        model: root.entries.length
        onActivated: index => root.choose(index)
        Keys.onLeftPressed: root.back()
        Keys.onBackPressed: root.back()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Backspace && root.stack.length > 0) {
                root.back();
                event.accepted = true;
            }
        }

        delegate: Item {
            id: row

            required property int index
            readonly property var entry: root.entries[row.index] ?? null
            readonly property bool usable: row.entry !== null && !row.entry.separator && row.entry.enabled

            width: ListView.view?.width ?? 0
            height: row.entry?.separator ? root.separatorHeight : root.rowHeight

            Accessible.role: row.entry?.button === "checkbox" ? Accessible.CheckBox : row.entry?.button === "radio" ? Accessible.RadioButton : row.entry?.separator ? Accessible.Separator : Accessible.MenuItem
            Accessible.name: row.entry?.text ?? ""
            Accessible.checkable: (row.entry?.button ?? "none") !== "none"
            Accessible.checked: row.entry?.checked ?? false
            Accessible.onPressAction: root.choose(row.index)

            Rectangle {
                visible: row.entry?.separator ?? false
                anchors.centerIn: parent
                width: parent.width - 2 * ThemeService.spacing
                height: 1
                color: ThemeService.border
            }

            Item {
                visible: !(row.entry?.separator ?? true)
                anchors.fill: parent
                opacity: row.usable ? 1 : ThemeService.disabledOpacity

                Rectangle {
                    anchors.fill: parent
                    radius: ThemeService.radiusSm
                    color: ThemeService.surfaceHovered
                    visible: pointer.containsMouse && row.usable
                }

                // Check mark or radio dot, else the entry's icon.
                Item {
                    id: lead

                    anchors.left: parent.left
                    anchors.leftMargin: ThemeService.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(ThemeService.textSize * 1.4)
                    height: lead.width

                    Icon {
                        anchors.centerIn: parent
                        visible: row.entry?.checked ?? false
                        name: "check"
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        visible: row.entry?.button === "radio" && !row.entry.checked
                        width: Math.round(lead.width * 0.6)
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.width: 1
                        border.color: ThemeService.textMuted
                    }

                    Image {
                        anchors.fill: parent
                        visible: (row.entry?.button ?? "none") === "none" && (row.entry?.icon ?? "") !== "" && status === Image.Ready
                        source: row.entry?.icon ?? ""
                        sourceSize.width: lead.width
                        sourceSize.height: lead.height
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                }

                TextLabel {
                    anchors.left: lead.right
                    anchors.leftMargin: ThemeService.spacing
                    anchors.right: arrow.left
                    anchors.rightMargin: ThemeService.spacingSm
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.entry?.text ?? ""
                    elide: Text.ElideRight
                }

                Icon {
                    id: arrow

                    anchors.right: parent.right
                    anchors.rightMargin: ThemeService.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.entry?.hasChildren ?? false
                    name: "chevron-right"
                    size: "sm"
                    tone: "muted"
                }

                MouseArea {
                    id: pointer

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: row.usable
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.choose(row.index)
                }
            }
        }
    }

    Rectangle {
        visible: root.item !== null
        width: parent.width
        height: 1
        color: ThemeService.border
    }

    // Hides the item from the bar, or shows it again.
    Item {
        id: visibility

        readonly property bool hidden: root.item !== null && TrayService.hidden.includes(root.item.id)

        visible: root.item !== null
        width: parent.width
        height: root.rowHeight
        activeFocusOnTab: true

        Accessible.role: Accessible.Button
        Accessible.name: TranslationService.tr(visibility.hidden ? "tray.show" : "tray.hide")
        Accessible.onPressAction: visibility.toggle()

        function toggle() {
            if (root.item === null)
                return;
            TrayService.setHidden(root.item.id, !visibility.hidden);
            root.done();
        }

        Keys.onReturnPressed: visibility.toggle()
        Keys.onEnterPressed: visibility.toggle()
        Keys.onSpacePressed: visibility.toggle()

        Rectangle {
            anchors.fill: parent
            radius: ThemeService.radiusSm
            color: ThemeService.surfaceHovered
            visible: hidePointer.containsMouse || visibility.activeFocus && FocusService.keyboard
            border.width: visibility.activeFocus && FocusService.keyboard ? ThemeService.focusRingWidth : 0
            border.color: ThemeService.borderFocused
        }

        TextLabel {
            anchors.left: parent.left
            anchors.leftMargin: ThemeService.spacing + Math.round(ThemeService.textSize * 1.4) + ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            text: TranslationService.tr(visibility.hidden ? "tray.show" : "tray.hide")
            tone: "muted"
        }

        MouseArea {
            id: hidePointer

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: visibility.toggle()
        }
    }
}
