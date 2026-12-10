pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.buttons
import qs.components.motion
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.panels
import qs.services.theme
import "dashboardLogic.js" as Logic

// The General Dashboard's main view (COMPONENT_SPECS.md §21.4, P5-024): a grid
// of tiles from `dashboard.tiles` (dashboardLogic.normalizeTiles), packed in
// as many columns as its width allows (dashboardLogic.pack) and scrolled when
// they do not fit. Each tile is small (1×1 cells), wide (2×1) or large (2×2)
// and draws itself for its size; a click on one opens its detail as a
// subpanel. Tiles whose integration is missing (workspaces without Hyprland)
// are left out.
//
// Editing (pencil button): tiles are outlined and their content stops taking
// input; dragging one moves it (the others make room as it goes), its
// buttons make it bigger, smaller or remove it, and "Add" lists the tiles not
// shown. Keyboard, on a focused tile: arrows move it, + and − change its
// size, Delete removes it. Done or Escape leaves. Every change is saved at
// once (ConfigService).
Flickable {
    id: root

    readonly property string screen: PanelService.activeScreen
    readonly property real gap: ThemeService.spacingMd
    readonly property int columns: Logic.columnsFor(root.width, Math.round(ThemeService.textSize * 10), root.gap)
    readonly property real cellWidth: (root.width - (root.columns - 1) * root.gap) / root.columns
    readonly property real rowHeight: Math.round(ThemeService.textSize * 9)
    // The saved layout, and the one shown (what is available).
    readonly property var saved: Logic.normalizeTiles(ConfigService.values.dashboard?.tiles)
    readonly property var tiles: root.saved.filter(t => t.type !== "workspaces" || HyprlandService.available)

    property bool editing: false
    property bool adding: false
    // While a tile is dragged: its index and where it would go.
    property int dragFrom: -1
    property int dragTo: -1
    readonly property var preview: root.dragFrom >= 0 ? Logic.moveTile(root.tiles, root.dragFrom, root.dragTo) : root.tiles
    readonly property var packed: Logic.pack(root.preview, root.columns)
    readonly property var missing: Logic.missingTypes(root.saved).filter(t => t !== "workspaces" || HyprlandService.available)

    contentWidth: root.width
    contentHeight: grid.y + Math.max(0, root.packed.rows * (root.rowHeight + root.gap) - root.gap)
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: root.dragFrom < 0

    LoggingCategory {
        id: log
        name: "mao.modules.dashboard"
        defaultLogLevel: LoggingCategory.Info
    }

    // Saves a new list of the shown tiles, keeping hidden ones (workspaces
    // without Hyprland) at the end.
    function save(list) {
        const hidden = root.saved.filter(t => !root.tiles.some(s => s.type === t.type));
        const error = ConfigService.set("dashboard.tiles", list.concat(hidden));
        if (error !== "")
            console.warn(log, `layout not saved: ${error}`);
    }

    function indexOf(type: string): int {
        return root.tiles.findIndex(t => t.type === type);
    }

    function move(type: string, step: int) {
        const i = root.indexOf(type);
        if (i >= 0 && i + step >= 0 && i + step < root.tiles.length)
            root.save(Logic.moveTile(root.tiles, i, i + step));
    }

    function resize(type: string, step: int) {
        const i = root.indexOf(type);
        if (i >= 0)
            root.save(Logic.resizeTile(root.tiles, i, step));
    }

    function remove(type: string) {
        const i = root.indexOf(type);
        if (i < 0)
            return;
        const next = root.tiles[i + 1]?.type ?? root.tiles[i - 1]?.type ?? "";
        root.save(Logic.removeTile(root.tiles, i));
        Qt.callLater(() => root.focusTile(next));
    }

    function add(type: string) {
        root.save(Logic.addTile(root.tiles, type));
        if (root.missing.length <= 1)
            root.adding = false;
        Qt.callLater(() => root.focusTile(type));
    }

    function focusTile(type: string) {
        for (let i = 0; i < tileRepeater.count; i++) {
            const item = tileRepeater.itemAt(i);
            if (item !== null && item.objectName === type) {
                item.forceActiveFocus();
                return;
            }
        }
        editButton.forceActiveFocus();
    }

    function leaveEditing() {
        root.editing = false;
        root.adding = false;
        root.dragFrom = -1;
        root.dragTo = -1;
    }

    Keys.onEscapePressed: event => {
        event.accepted = root.editing;
        if (root.editing)
            root.leaveEditing();
    }

    readonly property var components: ({
        clock: clockTile,
        weather: weatherTile,
        calendar: calendarTile,
        performance: performanceTile,
        network: networkTile,
        devices: devicesTile,
        actions: actionsTile,
        files: filesTile,
        workspaces: workspacesTile
    })

    // Editing controls, above the grid.
    Item {
        id: toolbar

        width: root.width
        height: Math.max(editButton.height, doneButton.height)

        TextLabel {
            anchors.left: parent.left
            anchors.right: buttons.left
            anchors.rightMargin: ThemeService.spacingMd
            anchors.verticalCenter: parent.verticalCenter
            visible: root.editing
            elide: Text.ElideRight
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("dashboard.edit.hint")
        }

        Row {
            id: buttons

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: ThemeService.spacingSm

            ActionButton {
                visible: root.editing
                text: TranslationService.tr("dashboard.edit.add")
                onClicked: root.adding = !root.adding
            }

            ActionButton {
                id: doneButton

                visible: root.editing
                emphasized: true
                text: TranslationService.tr("dashboard.edit.done")
                onClicked: root.leaveEditing()
            }

            IconButton {
                id: editButton

                visible: !root.editing
                icon: "edit"
                iconSize: "md"
                label: TranslationService.tr("dashboard.edit")
                onClicked: {
                    root.editing = true;
                    Qt.callLater(() => root.focusTile(root.tiles[0]?.type ?? ""));
                }
            }
        }
    }

    // The tiles that can be added.
    Flow {
        id: chooser

        y: toolbar.height + ThemeService.spacingMd
        width: root.width
        height: root.adding ? implicitHeight : 0
        visible: root.adding
        spacing: ThemeService.spacingSm

        TextLabel {
            visible: root.missing.length === 0
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("dashboard.edit.none")
        }

        Repeater {
            model: root.missing

            ActionButton {
                required property string modelData

                text: `+ ${TranslationService.tr(`dashboard.tile.${modelData}`)}`
                onClicked: root.add(modelData)
            }
        }
    }

    Item {
        id: grid

        y: toolbar.height + ThemeService.spacingMd + (root.adding ? chooser.height + ThemeService.spacingMd : 0)
        width: root.width
        height: Math.max(0, root.packed.rows * (root.rowHeight + root.gap) - root.gap)

        Repeater {
            id: tileRepeater

            // Matched by type, so a tile keeps its item (and its focus) when
            // the layout changes.
            model: ScriptModel {
                values: root.tiles
                objectProp: "type"
            }

            delegate: FocusScope {
                id: host

                required property var modelData
                readonly property string type: host.modelData.type

                objectName: host.type
                readonly property var tile: root.tiles.find(t => t.type === host.type) ?? host.modelData
                readonly property var place: root.packed.tiles.find(t => t.type === host.type) ?? null
                readonly property bool dragged: root.dragFrom >= 0 && root.tiles[root.dragFrom]?.type === host.type
                readonly property real homeX: (host.place?.col ?? 0) * (root.cellWidth + root.gap)
                readonly property real homeY: (host.place?.row ?? 0) * (root.rowHeight + root.gap)
                property point dragOffset: Qt.point(0, 0)

                x: host.dragged ? host.homeX + host.dragOffset.x : host.homeX
                y: host.dragged ? host.homeY + host.dragOffset.y : host.homeY
                z: host.dragged ? 10 : 0
                width: (host.place?.w ?? 1) * root.cellWidth + ((host.place?.w ?? 1) - 1) * root.gap
                height: (host.place?.h ?? 1) * root.rowHeight + ((host.place?.h ?? 1) - 1) * root.gap
                activeFocusOnTab: root.editing

                Accessible.role: root.editing ? Accessible.Button : Accessible.NoRole
                Accessible.name: TranslationService.tr(`dashboard.tile.${host.type}`)

                Behavior on x {
                    enabled: ThemeService.moving && !host.dragged

                    NumberAnimation {
                        duration: ThemeService.durationNormal
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on y {
                    enabled: ThemeService.moving && !host.dragged

                    NumberAnimation {
                        duration: ThemeService.durationNormal
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on width {
                    enabled: ThemeService.moving

                    NumberAnimation {
                        duration: ThemeService.durationNormal
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on height {
                    enabled: ThemeService.moving

                    NumberAnimation {
                        duration: ThemeService.durationNormal
                        easing.type: Easing.OutCubic
                    }
                }

                Keys.onPressed: event => {
                    if (!root.editing)
                        return;
                    if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                        root.move(host.type, -1);
                    else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down)
                        root.move(host.type, 1);
                    else if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal)
                        root.resize(host.type, 1);
                    else if (event.key === Qt.Key_Minus)
                        root.resize(host.type, -1);
                    else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace)
                        root.remove(host.type);
                    else
                        return;
                    event.accepted = true;
                }

                Loader {
                    id: content

                    anchors.fill: parent
                    enabled: !root.editing
                    opacity: root.editing ? 0.75 : 1
                    sourceComponent: root.components[host.type] ?? null

                    Behavior on opacity {
                        FadeAnimation {}
                    }
                }

                Binding {
                    target: content.item as DashboardBlock
                    property: "size"
                    value: host.tile.size
                    when: content.item !== null
                }

                Binding {
                    target: content.item as DashboardBlock
                    property: "screen"
                    value: root.screen
                    when: content.item !== null
                }

                // Edit layer: outline, drag and the tile's buttons.
                Item {
                    anchors.fill: parent
                    visible: root.editing

                    Rectangle {
                        anchors.fill: parent
                        radius: ThemeService.radius
                        color: "transparent"
                        border.width: host.activeFocus || host.dragged ? 2 : 1
                        border.color: host.activeFocus || host.dragged ? ThemeService.borderFocused : ThemeService.border
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        cursorShape: host.dragged ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: host.forceActiveFocus()
                    }

                    DragHandler {
                        id: drag

                        target: null
                        onActiveChanged: {
                            if (drag.active) {
                                host.forceActiveFocus();
                                host.dragOffset = Qt.point(0, 0);
                                root.dragFrom = root.indexOf(host.type);
                                root.dragTo = root.dragFrom;
                                return;
                            }
                            const from = root.dragFrom, to = root.dragTo;
                            root.dragFrom = -1;
                            root.dragTo = -1;
                            if (from >= 0 && to !== from)
                                root.save(Logic.moveTile(root.tiles, from, to));
                        }
                        onTranslationChanged: {
                            if (!drag.active)
                                return;
                            host.dragOffset = Qt.point(drag.translation.x, drag.translation.y);
                            // The tile under the pointer, inside its middle half,
                            // gives its place to the dragged one.
                            const p = Qt.point(host.homeX + drag.centroid.pressPosition.x + drag.translation.x,
                                host.homeY + drag.centroid.pressPosition.y + drag.translation.y);
                            const order = root.preview;
                            for (const place of root.packed.tiles) {
                                if (place.type === host.type)
                                    continue;
                                const x0 = place.col * (root.cellWidth + root.gap), y0 = place.row * (root.rowHeight + root.gap);
                                const w = place.w * root.cellWidth + (place.w - 1) * root.gap;
                                const h = place.h * root.rowHeight + (place.h - 1) * root.gap;
                                if (p.x > x0 + w / 4 && p.x < x0 + 3 * w / 4 && p.y > y0 + h / 4 && p.y < y0 + 3 * h / 4) {
                                    root.dragTo = order.findIndex(t => t.type === place.type);
                                    break;
                                }
                            }
                        }
                    }

                    Row {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: ThemeService.spacingSm
                        spacing: 2

                        IconButton {
                            icon: "minus"
                            iconSize: "md"
                            activeFocusOnTab: false
                            enabled: Logic.canResize(host.tile, -1)
                            label: TranslationService.tr("dashboard.edit.smaller")
                            onClicked: root.resize(host.type, -1)
                        }

                        IconButton {
                            icon: "plus"
                            iconSize: "md"
                            activeFocusOnTab: false
                            enabled: Logic.canResize(host.tile, 1)
                            label: TranslationService.tr("dashboard.edit.bigger")
                            onClicked: root.resize(host.type, 1)
                        }

                        IconButton {
                            icon: "close"
                            iconSize: "md"
                            activeFocusOnTab: false
                            label: TranslationService.tr("dashboard.edit.remove")
                            onClicked: root.remove(host.type)
                        }
                    }

                    TextLabel {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: ThemeService.spacingMd
                        size: "sm"
                        text: TranslationService.tr(`dashboard.tile.${host.type}`)
                    }
                }
            }
        }
    }

    Component {
        id: clockTile

        ClockTile {}
    }

    Component {
        id: weatherTile

        WeatherTile {}
    }

    Component {
        id: calendarTile

        CalendarTile {}
    }

    Component {
        id: performanceTile

        PerformanceTile {}
    }

    Component {
        id: networkTile

        NetworkTile {}
    }

    Component {
        id: devicesTile

        DevicesTile {}
    }

    Component {
        id: actionsTile

        ActionsTile {}
    }

    Component {
        id: filesTile

        FilesTile {}
    }

    Component {
        id: workspacesTile

        WorkspacesTile {}
    }
}
