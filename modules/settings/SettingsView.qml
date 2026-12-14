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
    readonly property real sidebarWidth: Math.round(ThemeService.textSize * 15)

    function show(section: string, path: string) {
        search.text = "";
        SettingsService.openSection(section, path);
        Qt.callLater(root.focusField);
    }

    function focusField() {
        const path = SettingsService.focusPath;
        if (path === "")
            return;
        for (let i = 0; i < fields.count; i++) {
            const item = fields.itemAt(i) as SettingField;
            if (item && item.path === path) {
                item.focusControl();
                page.contentY = Math.max(0, Math.min(item.y, page.contentHeight - page.height));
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

                            width: parent.width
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

            x: ThemeService.spacingXl
            y: ThemeService.spacingXl
            width: Math.min(page.width - 2 * ThemeService.spacingXl, 720)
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
                spacing: 0

                Row {
                    spacing: ThemeService.spacingMd

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: root.current.icon
                        size: "lg"
                    }

                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        size: "lg"
                        font.bold: true
                        text: TranslationService.tr(`settings.section.${root.current.id}`)
                    }
                }

                TextLabel {
                    width: parent.width
                    topPadding: ThemeService.spacingSm
                    bottomPadding: ThemeService.spacingMd
                    wrapMode: Text.Wrap
                    tone: "muted"
                    text: TranslationService.tr(`settings.section.${root.current.id}.description`)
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

                Repeater {
                    id: fields

                    model: root.current.fields

                    SettingField {
                        required property var modelData

                        field: modelData
                    }
                }
            }
        }
    }

    // A row of the section list or of the search results.
    component NavRow: Item {
        id: row

        property string icon: ""
        property string text: ""
        property string detail: ""
        property bool selected: false

        signal clicked()

        implicitHeight: Math.max(rowIcon.height, labels.height) + 2 * ThemeService.spacingSm
        height: implicitHeight
        activeFocusOnTab: true

        Accessible.role: Accessible.Button
        Accessible.name: row.text
        Accessible.description: row.detail
        Accessible.onPressAction: row.clicked()

        Keys.onReturnPressed: row.clicked()
        Keys.onEnterPressed: row.clicked()
        Keys.onSpacePressed: row.clicked()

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
