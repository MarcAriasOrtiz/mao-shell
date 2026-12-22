pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.layout
import qs.services.theme

// The settings window's content (COMPONENT_SPECS.md §34.2): a search field and
// the section list on the left, the section's settings on the right. With a
// query, the right side lists the matching settings instead; choosing one
// opens its section on it.
//
// Keyboard: Tab moves through the controls; Up/Down in the list change the
// section; Ctrl+F goes to the search field; Escape clears the search.
FocusScope {
    id: root

    readonly property var current: SettingsService.sections.find(s => s.id === SettingsService.section) ?? SettingsService.sections[0]
    readonly property var results: search.text.trim() === "" ? [] : SettingsService.search(search.text, 20)
    readonly property real sidebarWidth: Math.round(ThemeService.textSize * 17)

    function show(section: string, path: string) {
        search.text = "";
        SettingsService.openSection(section, path);
        Qt.callLater(root.focusField);
    }

    function focusField() {
        const path = SettingsService.focusPath;
        if (path === "")
            return;
        for (let i = 0; i < blocks.count; i++) {
            const item = (blocks.itemAt(i) as FieldBlock)?.field(path) ?? null;
            if (item) {
                item.focusControl();
                const y = item.mapToItem(content, 0, 0).y;
                page.contentY = Math.max(0, Math.min(y, page.contentHeight - page.height));
                return;
            }
        }
    }

    function move(step: int) {
        const ids = SettingsService.sections.map(s => s.id);
        const i = Math.max(0, Math.min(ids.length - 1, ids.indexOf(root.current.id) + step));
        SettingsService.openSection(ids[i], "");
        nav.itemAt(i)?.forceActiveFocus();
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
            search.forceActiveFocus();
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape && search.text !== "") {
            search.text = "";
            event.accepted = true;
        }
    }

    Connections {
        target: SettingsService

        function onFocusPathChanged() {
            Qt.callLater(root.focusField);
        }

        function onSectionChanged() {
            page.contentY = 0;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: ThemeService.surface
    }

    // Sidebar.
    Rectangle {
        id: sidebar

        width: root.sidebarWidth
        height: parent.height
        color: ThemeService.surfaceElevated

        // Scrolls when the sections do not fit (mouse wheel or drag).
        Flickable {
            id: side

            anchors.fill: parent
            contentWidth: width
            contentHeight: sideContent.height + 2 * ThemeService.spacingLg
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            // Keeps a row reached with the keyboard in view.
            function reveal(item) {
                const y = item.mapToItem(sideContent, 0, 0).y + sideContent.y;
                if (y < side.contentY)
                    side.contentY = Math.max(0, y - ThemeService.spacingSm);
                else if (y + item.height > side.contentY + side.height)
                    side.contentY = Math.min(side.contentHeight - side.height, y + item.height - side.height + ThemeService.spacingSm);
            }

            Column {
                id: sideContent

                x: ThemeService.spacingMd
                y: ThemeService.spacingLg
                width: parent.width - 2 * ThemeService.spacingMd
                spacing: ThemeService.spacingMd

                TextLabel {
                    size: "lg"
                    font.bold: true
                    text: TranslationService.tr("settings.title")
                }

                TextField {
                    id: search

                    width: parent.width
                    icon: "search"
                    placeholder: TranslationService.tr("settings.search")
                    focus: true
                    Keys.onDownPressed: (results.count > 0 ? results.itemAt(0) : nav.itemAt(0))?.forceActiveFocus()
                    onAccepted: {
                        const first = root.results[0];
                        if (first)
                            root.show(first.section, first.path);
                    }
                }

                Column {
                    width: parent.width
                    spacing: ThemeService.spacingSm

                    Repeater {
                        id: nav

                        model: SettingsService.sections

                        NavRow {
                            id: navRow

                            required property var modelData
                            required property int index

                            width: parent.width
                            // The first section of each group carries its title.
                            heading: navRow.index === 0 || SettingsService.sections[navRow.index - 1].group !== navRow.modelData.group
                                ? TranslationService.tr(`settings.group.${navRow.modelData.group}`) : ""
                            icon: navRow.modelData.icon
                            text: TranslationService.tr(`settings.section.${navRow.modelData.id}`)
                            selected: search.text.trim() === "" && root.current.id === navRow.modelData.id
                            onClicked: root.show(navRow.modelData.id, "")
                            Keys.onUpPressed: root.move(-1)
                            Keys.onDownPressed: root.move(1)
                            onActiveFocusChanged: {
                                if (navRow.activeFocus)
                                    side.reveal(navRow);
                            }
                        }
                    }
                }
            }
        }
    }

    // Page.
    Flickable {
        id: page

        anchors.left: sidebar.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        contentWidth: width
        contentHeight: content.height + 2 * ThemeService.spacingXl
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: content

            x: Math.max(ThemeService.spacingXl, Math.round((page.width - content.width) / 2))
            y: ThemeService.spacingXl
            width: Math.min(page.width - 2 * ThemeService.spacingXl, Math.round(ThemeService.textSize * 64))
            spacing: ThemeService.spacingSm

            // Search results.
            Column {
                visible: search.text.trim() !== ""
                width: parent.width
                spacing: ThemeService.spacingSm

                TextLabel {
                    size: "lg"
                    font.bold: true
                    text: TranslationService.tr("settings.results")
                }

                TextLabel {
                    visible: root.results.length === 0
                    tone: "muted"
                    text: TranslationService.tr("settings.noResults")
                }

                Repeater {
                    id: results

                    model: root.results

                    NavRow {
                        id: result

                        required property var modelData

                        width: parent.width
                        icon: result.modelData.icon
                        text: result.modelData.label
                        detail: result.modelData.path === "" ? result.modelData.description : result.modelData.sectionTitle
                        onClicked: root.show(result.modelData.section, result.modelData.path)
                    }
                }
            }

            // The section.
            Column {
                visible: search.text.trim() === ""
                width: parent.width
                spacing: ThemeService.spacingSm

                // Header: the section's icon in a bubble of the accent, its
                // group, name and description.
                Item {
                    width: parent.width
                    height: Math.max(bubble.height, headerTexts.height) + ThemeService.spacingLg

                    Rectangle {
                        id: bubble

                        width: Math.round(ThemeService.textSize * 3.6)
                        height: width
                        radius: width / 2
                        color: Qt.alpha(ThemeService.primary, 0.16)
                        border.width: 1
                        border.color: Qt.alpha(ThemeService.primary, 0.45)

                        Icon {
                            anchors.centerIn: parent
                            name: root.current.icon
                            size: "xl"
                            tone: "primary"
                        }
                    }

                    Column {
                        id: headerTexts

                        anchors.left: bubble.right
                        anchors.leftMargin: ThemeService.spacingLg
                        anchors.right: parent.right
                        // Centred on the bubble, but never above the top: a
                        // long description makes it taller than the bubble.
                        y: Math.max(0, Math.round((bubble.height - headerTexts.height) / 2))

                        TextLabel {
                            size: "sm"
                            tone: "muted"
                            font.bold: true
                            font.capitalization: Font.AllUppercase
                            font.letterSpacing: 1
                            text: TranslationService.tr(`settings.group.${root.current.group}`)
                        }

                        TextLabel {
                            size: "display"
                            heading: true
                            text: TranslationService.tr(`settings.section.${root.current.id}`)
                        }

                        TextLabel {
                            width: parent.width
                            wrapMode: Text.Wrap
                            tone: "muted"
                            text: TranslationService.tr(`settings.section.${root.current.id}.description`)
                        }
                    }
                }

                // Bars: edit them on the desktop instead (P4-020).
                ActionButton {
                    visible: root.current.id === "bars"
                    emphasized: true
                    text: TranslationService.tr("edit.start")
                    onClicked: {
                        SettingsService.close();
                        EditModeService.enter();
                    }
                }

                // The fields, in blocks (settingsLogic.blocks).
                Repeater {
                    id: blocks

                    model: SettingsService.blocks(root.current.id)

                    FieldBlock {
                        required property var modelData

                        width: parent.width
                        block: modelData
                    }
                }
            }
        }
    }

    // A block of the section: its title and one card with its fields,
    // separated by thin lines.
    component FieldBlock: Column {
        id: blockView

        property var block: null

        // The SettingField of `path` in this block, or null.
        function field(path: string): SettingField {
            for (let i = 0; i < rows.count; i++) {
                const row = rows.itemAt(i) as FieldRow;
                if (row && row.item.path === path)
                    return row.item;
            }
            return null;
        }

        topPadding: blockView.block?.id !== "" ? ThemeService.spacingMd : 0
        spacing: ThemeService.spacingSm

        TextLabel {
            visible: blockView.block?.id !== ""
            leftPadding: ThemeService.spacingSm
            size: "sm"
            tone: "muted"
            font.bold: true
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 1
            text: visible ? TranslationService.tr(`settings.block.${root.current.id}.${blockView.block.id}`) : ""
        }

        Rectangle {
            width: blockView.width
            height: rowsColumn.height
            radius: ThemeService.radiusLg
            color: ThemeService.surfaceElevated
            border.width: 1
            border.color: ThemeService.border

            Column {
                id: rowsColumn

                width: parent.width

                Repeater {
                    id: rows

                    model: blockView.block?.fields ?? []

                    FieldRow {
                        required property var modelData
                        required property int index

                        width: rowsColumn.width
                        first: index === 0
                        fieldData: modelData
                    }
                }
            }
        }
    }

    // A field of a block's card, under a line unless it is the first.
    component FieldRow: Column {
        id: fieldRow

        property bool first: true
        property var fieldData: null
        readonly property alias item: settingField

        Rectangle {
            visible: !fieldRow.first
            x: ThemeService.spacingLg
            width: fieldRow.width - 2 * ThemeService.spacingLg
            height: 1
            color: ThemeService.border
        }

        SettingField {
            id: settingField

            field: fieldRow.fieldData
        }
    }

    // A row of the section list or of the search results.
    component NavRow: Item {
        id: row

        property string heading: ""
        property string icon: ""
        property string text: ""
        property string detail: ""
        property bool selected: false

        signal clicked()

        implicitHeight: body.height + (row.heading === "" ? 0 : groupTitle.height)
        height: implicitHeight
        activeFocusOnTab: true

        Accessible.role: Accessible.Button
        Accessible.name: row.text
        Accessible.description: row.detail
        Accessible.onPressAction: row.clicked()

        Keys.onReturnPressed: row.clicked()
        Keys.onEnterPressed: row.clicked()
        Keys.onSpacePressed: row.clicked()

        // A group's title above its first section.
        TextLabel {
            id: groupTitle

            visible: row.heading !== ""
            x: ThemeService.spacingSm
            width: parent.width - x
            topPadding: ThemeService.spacingMd
            bottomPadding: ThemeService.spacingSm
            size: "sm"
            tone: "muted"
            font.bold: true
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 1
            text: row.heading
        }

        Item {
            id: body

            y: row.heading === "" ? 0 : groupTitle.height
            width: parent.width
            height: Math.max(rowIcon.height, labels.height) + 2 * ThemeService.spacingSm

            Rectangle {
                id: background

                anchors.fill: parent
                radius: ThemeService.radius
                color: row.selected ? ThemeService.surfaceHovered : pointer.containsMouse ? ThemeService.surfaceHovered : "transparent"
            }

            // Edge mark: the selection is not shown by colour alone.
            Rectangle {
                visible: row.selected
                width: 3
                height: parent.height - 2 * ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                radius: 1.5
                color: ThemeService.primary
            }

            FocusRing {
                shown: row.activeFocus
                radius: background.radius
            }

            Icon {
                id: rowIcon

                x: ThemeService.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                name: row.icon
                size: "normal"
                tone: row.selected ? "normal" : "muted"
            }

            Column {
                id: labels

                anchors.left: rowIcon.right
                anchors.leftMargin: ThemeService.spacingMd
                anchors.right: parent.right
                anchors.rightMargin: ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    font.bold: row.selected
                    text: row.text
                }

                TextLabel {
                    visible: row.detail !== ""
                    width: parent.width
                    elide: Text.ElideRight
                    size: "sm"
                    tone: "muted"
                    text: row.detail
                }
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.clicked()
            }
        }
    }
}
