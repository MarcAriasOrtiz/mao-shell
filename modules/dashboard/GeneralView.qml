pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.motion
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.panels
import qs.services.system
import qs.services.theme
import qs.services.focus
import "dashboardLogic.js" as Logic
import "../control-center"

// The General Dashboard's main view (COMPONENT_SPECS.md §21.4, P5-024): a grid
// of tiles from its page in `dashboard.pages` (dashboardLogic.normalizePages;
// every page of the dashboard is one of these, P5-026), packed in
// as many columns as its width allows (dashboardLogic.pack) and scrolled when
// they do not fit. Each tile is small (1×1 cells), wide (2×1) or large (2×2)
// and draws itself for its size; a click on one opens its detail as a
// subpanel. Tiles whose integration is missing (workspaces without Hyprland,
// brightness without a backlight, battery without one) are left out.
//
// Editing (pencil button): tiles are outlined and their content stops taking
// input; dragging one moves it (the others make room as it goes), its
// grip on its corner resizes it to the closest of its type's sizes, its gear
// (when it has options) shows them above the grid, its ✕ removes it, and "Add" lists the tiles not shown. Keyboard, on a
// focused tile: arrows move it, Shift + arrows resize it, Delete removes it. Done or Escape leaves. Every change is saved at
// once (ConfigService).
Flickable {
    id: root

    readonly property string screen: PanelService.activeScreen
    readonly property real gap: ThemeService.spacingMd
    readonly property int columns: Logic.columnsFor(root.width, Math.round(ThemeService.textSize * 10), root.gap)
    readonly property real cellWidth: (root.width - (root.columns - 1) * root.gap) / root.columns
    readonly property real rowHeight: Math.round(ThemeService.textSize * 9)
    // The saved layout, and the one shown (what is available).
    // The page shown (P5-026): set by the panel.
    property string pageId: "general"
    readonly property var pages: Logic.normalizePages(ConfigService.values.dashboard?.pages)
    readonly property var page: root.pages.find(p => p.id === root.pageId) ?? null
    readonly property var saved: root.page?.tiles ?? []
    readonly property var tiles: root.saved.filter(t => root.shown(t.type))

    property bool editing: false
    property bool adding: false
    // The page's own settings (name, icon, place, new page) above the grid.
    property bool pageEditing: false
    // The tile whose options are shown above the grid, or "".
    property string optionsType: ""
    readonly property var optionsTile: root.tiles.find(t => t.type === root.optionsType) ?? null
    // While a tile is dragged: its index and where it would go.
    property int dragFrom: -1
    property int dragTo: -1
    // While a tile is resized by its grip: { type, w, h }, or null.
    property var resizing: null
    readonly property var sized: root.resizing === null ? root.tiles
        : Logic.resizeTile(root.tiles, root.indexOf(root.resizing.type), root.resizing.w, root.resizing.h)
    readonly property var preview: root.dragFrom >= 0 ? Logic.moveTile(root.sized, root.dragFrom, root.dragTo) : root.sized
    readonly property var packed: Logic.pack(root.preview, root.columns)
    // Where tiles were when the drag started: the drop target is found here,
    // so it does not change under the pointer as the others move.
    readonly property var basePacked: Logic.pack(root.sized, root.columns)
    // The tiles' organic shapes move slowly while the view is shown at the
    // full motion level (P5-024 step 8); otherwise they keep their shape.
    readonly property bool shapesMoving: root.visible && ThemeService.moving
        && PanelService.activeName === "dashboard" && PanelService.mode === "pinned"
    property real shapePhase: 0

    // One turn in 24 s, in steps of 100 ms: the bends move less than a
    // tenth of a pixel a step, so it looks smooth without drawing the panel
    // at the full frame rate.
    Timer {
        interval: 100
        repeat: true
        running: root.shapesMoving
        onTriggered: root.shapePhase = (root.shapePhase + 2 * Math.PI * interval / 24000) % (2 * Math.PI)
    }

    readonly property bool headerShown: root.page?.header ?? false
    // Where the toolbar and the rest start: below the header when it is shown.
    // Out of editing the toolbar (the pencil alone) sits on the header.
    readonly property real headerBottom: root.headerShown ? header.height + ThemeService.spacingMd : 0
    readonly property bool toolbarOnHeader: root.headerShown && !root.editing
    readonly property real contentTop: root.toolbarOnHeader ? root.headerBottom : root.headerBottom + toolbar.height + ThemeService.spacingMd
    readonly property var missing: Logic.missingTypes(root.saved).filter(t => root.shown(t))

    // Tiles whose integration is missing are left out: workspaces without
    // Hyprland, brightness without a backlight, battery without a battery.
    function shown(type: string): bool {
        switch (type) {
        case "workspaces":
            return HyprlandService.available;
        case "brightness":
            return BrightnessService.available;
        case "battery":
            return PowerService.battery !== null;
        default:
            return true;
        }
    }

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
        root.savePage({ tiles: list.concat(hidden) }, "layout");
    }

    // Saves some fields of this page ({ tiles?, header? }).
    function savePage(changes: var, what: string) {
        const error = ConfigService.set("dashboard.pages", Logic.updatePage(root.pages, root.pageId, changes));
        if (error !== "")
            console.warn(log, `${what} not saved: ${error}`);
    }

    function indexOf(type: string): int {
        return root.tiles.findIndex(t => t.type === type);
    }

    function move(type: string, step: int) {
        const i = root.indexOf(type);
        if (i >= 0 && i + step >= 0 && i + step < root.tiles.length)
            root.save(Logic.moveTile(root.tiles, i, i + step));
    }

    // The next size of the tile's type in a direction (keyboard, grip keys).
    function resizeBy(type: string, dw: int, dh: int) {
        const i = root.indexOf(type);
        if (i < 0)
            return;
        const next = Logic.stepSize(type, root.tiles[i], dw, dh);
        root.save(Logic.resizeTile(root.tiles, i, next.w, next.h));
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

    function setOption(type: string, key: string, value: string) {
        const i = root.indexOf(type);
        if (i >= 0)
            root.save(Logic.setTileOption(root.tiles, i, key, value));
    }

    function leaveEditing() {
        root.editing = false;
        root.adding = false;
        root.pageEditing = false;
        root.optionsType = "";
        root.dragFrom = -1;
        root.dragTo = -1;
        root.resizing = null;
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
        workspaces: workspacesTile,
        audio: audioTile,
        media: mediaTile,
        bluetooth: bluetoothTile,
        notifications: notificationsTile,
        timer: timerTile,
        updates: updatesTile,
        clipboard: clipboardTile,
        favorites: favoritesTile,
        window: windowTile,
        launcher: launcherTile,
        dnd: dndTile,
        keepAwake: keepAwakeTile,
        keyboard: keyboardTile,
        screenshot: screenshotTile,
        power: powerTile,
        tray: trayTile,
        palettes: palettesTile,
        profile: profileTile,
        scale: scaleTile,
        accessibility: accessibilityTile,
        activity: activityTile,
        wellbeing: wellbeingTile,
        cleanup: cleanupTile,
        toggles: togglesTile,
        wifi: wifiTile,
        bluetoothPower: bluetoothPowerTile,
        micMute: micMuteTile,
        gameMode: gameModeTile,
        brightness: brightnessTile,
        battery: batteryTile,
        settings: settingsTile,
        settingsApps: settingsAppsTile
    })

    DashboardHeader {
        id: header

        width: root.width
        height: implicitHeight
        visible: root.headerShown
    }

    // Editing controls, above the grid.
    Item {
        id: toolbar

        x: root.toolbarOnHeader ? -ThemeService.spacingSm : 0
        y: root.toolbarOnHeader ? ThemeService.spacingSm : root.headerBottom
        z: 1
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
                text: TranslationService.tr(`dashboard.edit.header.${root.headerShown ? "on" : "off"}`)
                onClicked: root.savePage({ header: !root.headerShown }, "header")
            }

            // The tile cards, for every tile left on "auto": a detail of the
            // visual profile (P5-013), so changing it makes the profile Custom.
            ActionButton {
                readonly property string background: ThemeService.cards

                visible: root.editing
                text: TranslationService.tr(`dashboard.edit.background.${background}`)
                onClicked: {
                    const error = SettingsService.apply("appearance.cards", background === "filled" ? "transparent" : "filled");
                    if (error !== "")
                        console.warn(log, `cards not saved: ${error}`);
                }
            }

            ActionButton {
                visible: root.editing
                emphasized: root.pageEditing
                text: TranslationService.tr("dashboard.page.edit")
                onClicked: {
                    root.pageEditing = !root.pageEditing;
                    root.adding = false;
                    root.optionsType = "";
                }
            }

            ActionButton {
                visible: root.editing
                text: TranslationService.tr("dashboard.edit.add")
                onClicked: {
                    root.adding = !root.adding;
                    root.pageEditing = false;
                    root.optionsType = "";
                }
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

    // A tile's options (its gear), one row of choices per option.
    Column {
        id: optionsPanel

        y: root.contentTop
        width: root.width
        height: root.optionsTile !== null ? implicitHeight : 0
        visible: root.optionsTile !== null
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.optionsTile === null ? [] : Object.keys(Logic.optionsOf(root.optionsType))

            Column {
                id: option

                required property string modelData
                // Where its labels are: the type's, or the shared ones.
                readonly property string group: Logic.isCommonOption(option.modelData) ? "common" : root.optionsType

                width: optionsPanel.width
                spacing: ThemeService.spacingSm

                TextLabel {
                    size: "sm"
                    tone: "muted"
                    text: `${TranslationService.tr(`dashboard.tile.${root.optionsType}`)} · ${TranslationService.tr(`dashboard.option.${option.group}.${option.modelData}`)}`
                }

                Flow {
                    width: parent.width
                    spacing: ThemeService.spacingSm

                    Repeater {
                        model: Logic.optionsOf(root.optionsType)[option.modelData] ?? []

                        ActionButton {
                            required property string modelData

                            emphasized: Logic.optionValue(root.optionsTile, option.modelData) === modelData
                            text: TranslationService.tr(`dashboard.option.${option.group}.${option.modelData}.${modelData}`)
                            onClicked: root.setOption(root.optionsType, option.modelData, modelData)
                        }
                    }
                }
            }
        }
    }

    // The page itself (P5-026).
    PageEditor {
        id: pageEditor

        y: root.contentTop
        width: root.width
        height: root.pageEditing ? implicitHeight : 0
        visible: root.pageEditing
        pages: root.pages
        page: root.page
        onChanged: (pages, show) => {
            // A list passed through a `var` signal argument arrives as a list
            // object, not an array (nor are the tile lists inside it): copy it
            // back into plain JSON values.
            const error = ConfigService.set("dashboard.pages", JSON.parse(JSON.stringify(pages)));
            if (error !== "") {
                console.warn(log, `pages not saved: ${error}`);
                return;
            }
            if (show !== "" && show !== root.pageId) {
                root.leaveEditing();
                Qt.callLater(() => PanelService.showView(show));
            }
        }
    }

    // An empty page says how to fill it.
    TextLabel {
        y: root.contentTop
        width: root.width
        visible: !root.editing && root.tiles.length === 0
        wrapMode: Text.Wrap
        tone: "muted"
        text: TranslationService.tr("dashboard.page.empty")
    }

    // The tiles that can be added.
    Flow {
        id: chooser

        y: root.contentTop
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

        y: root.contentTop + (root.adding ? chooser.height + ThemeService.spacingMd : 0)
            + (root.optionsTile !== null ? optionsPanel.height + ThemeService.spacingMd : 0)
            + (root.pageEditing ? pageEditor.height + ThemeService.spacingMd : 0)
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
                // While dragged: where it was when picked up, and how far the
                // pointer has gone since.
                property point pickedAt: Qt.point(0, 0)
                property point dragOffset: Qt.point(0, 0)

                x: host.dragged ? host.pickedAt.x + host.dragOffset.x : host.homeX
                y: host.dragged ? host.pickedAt.y + host.dragOffset.y : host.homeY
                z: host.dragged ? 10 : 0
                scale: host.dragged ? 1.04 : 1
                opacity: host.dragged ? 0.92 : 1

                Behavior on scale {
                    enabled: ThemeService.moving

                    NumberAnimation {
                        duration: ThemeService.durationFast
                    }
                }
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
                    const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
                    if (shift && event.key === Qt.Key_Left)
                        root.resizeBy(host.type, -1, 0);
                    else if (shift && event.key === Qt.Key_Right)
                        root.resizeBy(host.type, 1, 0);
                    else if (shift && event.key === Qt.Key_Up)
                        root.resizeBy(host.type, 0, -1);
                    else if (shift && event.key === Qt.Key_Down)
                        root.resizeBy(host.type, 0, 1);
                    else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                        root.move(host.type, -1);
                    else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down)
                        root.move(host.type, 1);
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
                    value: Logic.sizeClass(host.place?.w ?? 1, host.place?.h ?? 1)
                    when: content.item !== null
                }

                Binding {
                    target: content.item as DashboardBlock
                    property: "options"
                    value: host.tile.options ?? ({})
                    when: content.item !== null
                }

                Binding {
                    target: content.item as DashboardBlock
                    property: "filled"
                    value: Logic.cardFilled(host.tile, ThemeService.cards)
                    when: content.item !== null
                }

                Binding {
                    target: content.item as DashboardBlock
                    property: "cells"
                    value: Qt.size(host.place?.w ?? 1, host.place?.h ?? 1)
                    when: content.item !== null
                }

                Binding {
                    target: content.item as DashboardBlock
                    property: "shapeSeed"
                    value: Logic.shapeSeed(host.type)
                    when: content.item !== null
                }

                Binding {
                    target: content.item as DashboardBlock
                    property: "shapePhase"
                    value: root.shapePhase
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
                        border.width: host.activeFocus && FocusService.keyboard || host.dragged ? 2 : 1
                        border.color: host.activeFocus && FocusService.keyboard || host.dragged ? ThemeService.borderFocused : ThemeService.border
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
                                host.pickedAt = Qt.point(host.homeX, host.homeY);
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
                            // The tile whose place (before the drag) is under
                            // the pointer gives its place to the dragged one.
                            const p = Qt.point(host.pickedAt.x + drag.centroid.pressPosition.x + drag.translation.x,
                                host.pickedAt.y + drag.centroid.pressPosition.y + drag.translation.y);
                            for (const place of root.basePacked.tiles) {
                                const x0 = place.col * (root.cellWidth + root.gap), y0 = place.row * (root.rowHeight + root.gap);
                                const w = place.w * root.cellWidth + (place.w - 1) * root.gap;
                                const h = place.h * root.rowHeight + (place.h - 1) * root.gap;
                                if (p.x >= x0 && p.x < x0 + w && p.y >= y0 && p.y < y0 + h) {
                                    root.dragTo = root.indexOf(place.type);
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
                            visible: Object.keys(Logic.optionsOf(host.type)).length > 0
                            icon: "settings"
                            iconSize: "md"
                            activeFocusOnTab: false
                            selected: root.optionsType === host.type
                            label: TranslationService.tr("dashboard.edit.options")
                            onClicked: {
                                root.optionsType = root.optionsType === host.type ? "" : host.type;
                                root.pageEditing = false;
                                root.adding = false;
                                root.contentY = 0;
                            }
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
                        anchors.right: sizeGrip.left
                        anchors.bottom: parent.bottom
                        anchors.margins: ThemeService.spacingMd
                        elide: Text.ElideRight
                        size: "sm"
                        text: `${TranslationService.tr(`dashboard.tile.${host.type}`)} · ${host.place?.w ?? 1}×${host.place?.h ?? 1}`
                    }

                    // Drag to resize, snapping to whole cells; the others make
                    // room as it grows. Saved on release.
                    ResizeGrip {
                        id: sizeGrip

                        property size pressSize: Qt.size(0, 0)

                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 2
                        corner: "bottomRight"
                        activeFocusOnTab: false
                        label: TranslationService.tr("dashboard.edit.resize")

                        onStarted: sizeGrip.pressSize = Qt.size(host.width, host.height)
                        onDragged: grow => {
                            root.resizing = {
                                type: host.type,
                                w: Logic.cellsFor(sizeGrip.pressSize.width + grow.x, root.cellWidth, root.gap),
                                h: Logic.cellsFor(sizeGrip.pressSize.height + grow.y, root.rowHeight, root.gap)
                            };
                        }
                        onFinished: {
                            const r = root.resizing;
                            root.resizing = null;
                            if (r !== null)
                                root.save(Logic.resizeTile(root.tiles, root.indexOf(r.type), r.w, r.h));
                            host.forceActiveFocus();
                        }
                        onStepped: grow => root.resizeBy(host.type, Math.sign(grow.x), Math.sign(grow.y))
                        onReset: {
                            const first = Logic.sizesOf(host.type)[0];
                            if (first)
                                root.save(Logic.resizeTile(root.tiles, root.indexOf(host.type), first.w, first.h));
                        }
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

    Component {
        id: audioTile

        AudioTile {}
    }

    Component {
        id: mediaTile

        MediaTile {}
    }

    Component {
        id: bluetoothTile

        BluetoothTile {}
    }

    Component {
        id: notificationsTile

        NotificationsTile {}
    }

    Component {
        id: timerTile

        TimerTile {}
    }

    Component {
        id: updatesTile

        UpdatesTile {}
    }

    Component {
        id: clipboardTile

        ClipboardTile {}
    }

    Component {
        id: favoritesTile

        FavoritesTile {}
    }

    Component {
        id: windowTile

        WindowTile {}
    }

    Component {
        id: launcherTile

        LauncherTile {}
    }

    Component {
        id: dndTile

        DoNotDisturbTile {}
    }

    Component {
        id: wellbeingTile

        WellbeingTile {}
    }

    Component {
        id: cleanupTile

        CleanupTile {}
    }

    Component {
        id: activityTile

        ActivityTile {}
    }

    Component {
        id: profileTile

        ProfileTile {}
    }

    Component {
        id: scaleTile

        ScaleTile {}
    }

    Component {
        id: accessibilityTile

        AccessibilityTile {}
    }

    Component {
        id: palettesTile

        PalettesTile {}
    }

    Component {
        id: keepAwakeTile

        KeepAwakeTile {}
    }

    Component {
        id: keyboardTile

        KeyboardTile {}
    }

    Component {
        id: screenshotTile

        ScreenshotTile {}
    }

    Component {
        id: powerTile

        PowerTile {}
    }

    Component {
        id: trayTile

        TrayTile {}
    }

    Component {
        id: togglesTile

        TogglesTile {}
    }

    Component {
        id: wifiTile

        SwitchTile {
            toggle: "wifi"
        }
    }

    Component {
        id: bluetoothPowerTile

        SwitchTile {
            toggle: "bluetooth"
        }
    }

    Component {
        id: micMuteTile

        SwitchTile {
            toggle: "mic"
        }
    }

    Component {
        id: gameModeTile

        SwitchTile {
            toggle: "game"
        }
    }

    Component {
        id: brightnessTile

        BrightnessTile {}
    }

    Component {
        id: batteryTile

        BatteryTile {}
    }

    Component {
        id: settingsTile

        SettingsTile {}
    }

    Component {
        id: settingsAppsTile

        SettingsAppsTile {}
    }
}
