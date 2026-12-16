pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.panels
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import "dashboardLogic.js" as Logic

// The General Dashboard's content as a bar panel (COMPONENT_SPECS.md §21,
// P5-024): it grows out of the bar from its button like a widget's panel
// (PanelHost draws the background). A fixed navigation sidebar at the left of
// the main view, and up to two subpanels beside it on the side away from the
// bar, inside the same panel.
//
// Its size never follows the content: the main view takes the saved size
// (`dashboard.width`, `dashboard.height`; 0 = the default), within what the
// monitor allows; open subpanels widen the panel.
//
// Properties:
//   views:     [{ name, icon, text, component, page? }], in sidebar order;
//              `page` is given to the view's `pageId` (P5-026).
//   subpanels: { <name>: { title, component } }.
//   edge:      the bar it hangs from (set by PanelHost).
// Views already visited stay loaded while the panel is open, so they keep
// their scroll and values; the last view is shown again the next time.
// Escape goes back (PanelHost): a confirmation, the newest subpanel, then the
// panel. Confirmations asked from it are drawn over it (ConfirmDialog).
Item {
    id: root

    property var views: []
    property var subpanels: ({})
    property string edge: "right"

    readonly property bool open: PanelService.activeName === "dashboard" && PanelService.mode === "pinned"
    // The view shown, also while the panel closes.
    property string currentView: ""

    readonly property var screen: Quickshell.screens.find(s => s.name === PanelService.activeScreen) ?? null
    // Room inside the bars, less the panel's padding and a margin.
    readonly property var room: ({
        width: (root.screen?.width ?? 1280) - 2 * ThemeService.barThickness - 4 * ThemeService.spacingLg,
        height: (root.screen?.height ?? 800) - ThemeService.barThicknessTop - ThemeService.barThickness - 4 * ThemeService.spacingLg
    })
    // The size being dragged to, or null: the saved one.
    property var dragSize: null
    readonly property var mainSize: Logic.mainSize(root.dragSize ?? ConfigService.values.dashboard ?? null, root.room)
    readonly property var shownSubpanels: root.open ? PanelService.subpanels.filter(n => root.subpanels[n] !== undefined) : []
    readonly property var geometry: Logic.panelLayout(root.mainSize.width, Logic.SUBPANEL_WIDTH, ThemeService.spacingMd,
        root.shownSubpanels.length, root.room.width, root.edge === "left" ? "right" : "left")

    // Every open subpanel is as tall as the tallest one's content, within the
    // main view's height.
    // Heights the open subpanels ask for, by name (each sets its own).
    property var wantedHeights: ({})
    readonly property real subHeight: Math.min(root.mainSize.height,
        Math.max(0, ...root.shownSubpanels.map(n => root.wantedHeights[n] ?? 0)))

    function setWantedHeight(name: string, height: real) {
        root.wantedHeights = Object.assign({}, root.wantedHeights, { [name]: height });
    }

    // The panel's shape for the bars (PanelHost.parts): the main view, and
    // the strip of open subpanels only as tall as they are, both in this
    // item's coordinates. Subpanels sit on the bar's side of a bottom bar.
    readonly property real subY: root.edge === "bottom" ? root.mainSize.height - root.shownSubHeight : 0
    readonly property var parts: root.shownWidth <= root.mainSize.width + 0.5 || root.shownSubHeight >= root.mainSize.height ? []
        : [Qt.rect(root.mainX, 0, root.mainSize.width, root.mainSize.height), Qt.rect(0, root.subY, root.shownWidth, root.shownSubHeight)]

    // Width and strip height move to their new values (timed like panels)
    // instead of jumping; the strip keeps its last height while it closes.
    // PanelHost leaves this content's size alone (animatesSize).
    readonly property bool animatesSize: true
    property real shownWidth: root.geometry.width
    property real subTarget: root.mainSize.height
    property real shownSubHeight: root.subTarget

    onSubHeightChanged: {
        if (root.subHeight > 0)
            root.subTarget = root.subHeight;
    }

    // Making room takes roomShare of the panel duration and the new card
    // the rest, so a subpanel opens in the same time as any panel.
    readonly property real roomShare: 0.6

    Behavior on shownWidth {
        enabled: ThemeService.moving && root.dragSize === null

        NumberAnimation {
            duration: ThemeService.panelDuration * root.roomShare
            easing.type: Easing.InOutCubic
        }
    }
    // The panel has reached the size it is moving to.
    readonly property bool sizeSettled: Math.abs(root.shownWidth - root.geometry.width) < 0.5
        && Math.abs(root.shownSubHeight - root.subTarget) < 0.5

    // A strip that opens takes its height at once and only widens.
    readonly property bool stripClosed: root.shownWidth <= root.mainSize.width + 0.5

    Behavior on shownSubHeight {
        enabled: ThemeService.moving && !root.stripClosed

        NumberAnimation {
            duration: ThemeService.panelDuration * root.roomShare
            easing.type: Easing.InOutCubic
        }
    }

    // The main view stays on the bar's side while the width moves; subpanels
    // keep their place counted from it.
    readonly property bool barOnLeft: root.edge === "left"
    readonly property real mainX: root.barOnLeft ? 0 : root.shownWidth - root.mainSize.width

    function subX(index: int): real {
        const x = root.geometry.subpanels[index] ?? 0;
        return root.barOnLeft ? x : root.shownWidth - (root.geometry.width - x);
    }

    implicitWidth: root.shownWidth
    implicitHeight: root.mainSize.height

    LoggingCategory {
        id: log
        name: "mao.modules.dashboard"
        defaultLogLevel: LoggingCategory.Info
    }

    function hasView(view: string): bool {
        return root.views.some(v => v.name === view);
    }

    function sync() {
        if (!root.open)
            return;
        if (root.hasView(PanelService.view)) {
            root.currentView = PanelService.view;
            return;
        }
        if (PanelService.view !== "")
            console.warn(log, `unknown view "${PanelService.view}"`);
        const fallback = root.hasView(root.currentView) ? root.currentView : (root.views[0]?.name ?? "");
        if (fallback !== "")
            PanelService.showView(fallback);
    }

    function dropUnknown() {
        if (!root.open)
            return;
        for (const sub of PanelService.subpanels) {
            if (root.subpanels[sub] !== undefined)
                continue;
            console.warn(log, `unknown subpanel "${sub}"`);
            PanelService.closeSubpanel(sub);
        }
    }

    onOpenChanged: Qt.callLater(root.sync)
    Component.onCompleted: Qt.callLater(root.sync)

    // The newest level takes the focus; a closed one gives it back to the
    // main view.
    onShownSubpanelsChanged: Qt.callLater(root.focusNewest)

    function focusNewest() {
        const newest = subRepeater.count > 0 ? subRepeater.itemAt(subRepeater.count - 1) as FocusScope : null;
        (newest ?? main).forceActiveFocus();
    }

    // Corrections run after the change that needs them has finished.
    Connections {
        target: PanelService

        function onViewChanged() {
            Qt.callLater(root.sync);
        }

        function onSubpanelsChanged() {
            Qt.callLater(root.dropUnknown);
        }
    }

    FocusScope {
        id: main

        x: root.mainX
        width: root.mainSize.width
        height: root.mainSize.height
        focus: true

        // A click on an empty part closes the subpanels.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: PanelService.closeSubpanels()
        }

        Column {
            id: sidebar

            width: Math.round(72 * ThemeService.uiScale)
            spacing: ThemeService.spacingSm

            Repeater {
                id: navigation

                // Matched by name: renaming a page or changing its icon
                // updates its button in place.
                model: ScriptModel {
                    values: root.views
                    objectProp: "name"
                }

                delegate: IconButton {
                    required property var modelData
                    required property int index

                    width: sidebar.width
                    icon: modelData.icon
                    text: modelData.text
                    selected: modelData.name === root.currentView
                    focus: index === 0
                    onClicked: PanelService.showView(modelData.name)
                    Keys.onUpPressed: (navigation.itemAt(index - 1) ?? this).forceActiveFocus()
                    Keys.onDownPressed: (navigation.itemAt(index + 1) ?? this).forceActiveFocus()
                }
            }
        }

        Rectangle {
            id: divider

            x: sidebar.width + ThemeService.spacingMd
            width: 1
            height: parent.height
            color: ThemeService.border
        }

        Repeater {
            // Matched by name, so a view (and what is being edited in it)
            // stays when its page is renamed or gets another icon.
            model: ScriptModel {
                values: root.views
                objectProp: "name"
            }

            delegate: Loader {
                id: view

                required property var modelData
                readonly property bool current: modelData.name === root.currentView
                readonly property bool shownNow: view.current && root.open
                property bool visited: false
                property real revealed: 1

                function reveal() {
                    if (!ThemeService.moving)
                        return;
                    view.revealed = 0;
                    revealing.restart();
                }

                NumberAnimation {
                    id: revealing

                    target: view
                    property: "revealed"
                    from: 0
                    to: 1
                    duration: ThemeService.panelDuration
                    easing.type: Easing.OutQuad
                }

                // Switching views: the new one appears from the top down. The
                // first opening is revealed by PanelHost from the bar.
                onCurrentChanged: {
                    if (view.current) {
                        view.visited = true;
                        if (root.open)
                            view.reveal();
                    }
                }
                Component.onCompleted: {
                    if (view.current)
                        view.visited = true;
                }

                transform: Translate {
                    y: (1 - view.revealed) * ThemeService.spacingLg
                }
                layer.enabled: view.revealed < 1
                layer.effect: ShaderEffect {
                    readonly property real progress: view.revealed
                    readonly property point direction: Qt.point(0, 1)
                    readonly property real softness: 0.3

                    fragmentShader: `file://${Quickshell.shellPath("assets/shaders/reveal.frag.qsb")}`
                }

                x: divider.x + ThemeService.spacingLg
                width: main.width - x
                height: main.height
                active: view.visited
                visible: view.current
                sourceComponent: view.modelData.component
                // A page of tiles (P5-026) learns which one it is.
                Binding {
                    target: view.item
                    property: "pageId"
                    value: view.modelData.page ?? ""
                    when: view.modelData.page !== undefined && view.status === Loader.Ready
                }
            }
        }
    }

    // Resizing (P5-024): a grip on the main view's corner away from the bar
    // (the lower one, or the upper one on a bottom bar). Dragging changes the
    // size live and saves it on release; keys save each step; a double click
    // or Home goes back to the default size.
    function saveSize(size) {
        const error = ConfigService.setAll([
            { path: "dashboard.width", value: size.width },
            { path: "dashboard.height", value: size.height }
        ]);
        if (error !== "")
            console.warn(log, `size not saved: ${error}`);
    }

    ResizeGrip {
        id: grip

        property var pressSize: null

        z: 50
        corner: (root.edge === "bottom" ? "top" : "bottom") + (root.barOnLeft || root.edge === "top" || root.edge === "bottom" ? "Right" : "Left")
        x: grip.corner.endsWith("Left") ? root.mainX : root.mainX + root.mainSize.width - grip.width
        y: grip.corner.startsWith("top") ? 0 : root.mainSize.height - grip.height
        label: TranslationService.tr("dashboard.resize")

        onStarted: grip.pressSize = root.mainSize
        onDragged: grow => {
            if (grip.pressSize !== null)
                root.dragSize = { width: grip.pressSize.width + grow.x, height: grip.pressSize.height + grow.y };
        }
        onFinished: {
            const size = root.mainSize;
            grip.pressSize = null;
            root.saveSize(size);
            root.dragSize = null;
        }
        onStepped: grow => {
            const s = Logic.mainSize({ width: root.mainSize.width + grow.x, height: root.mainSize.height + grow.y }, root.room);
            root.saveSize(s);
        }
        onReset: root.saveSize({ width: 0, height: 0 })
    }

    Repeater {
        id: subRepeater

        // A ScriptModel keeps the subpanels that stay open.
        model: ScriptModel {
            values: root.shownSubpanels
        }

        delegate: FocusScope {
            id: sub

            required property string modelData
            required property int index
            readonly property var spec: root.subpanels[modelData] ?? null
            // The height its content asks for (0 when the content scrolls by
            // itself and gives none).
            readonly property real contentHeight: (subContent.item as Item)?.implicitHeight ?? 0
            readonly property real wantedHeight: sub.contentHeight > 0 ? subContent.y + sub.contentHeight + ThemeService.spacingLg : root.mainSize.height

            onWantedHeightChanged: root.setWantedHeight(sub.modelData, sub.wantedHeight)
            Component.onCompleted: {
                root.setWantedHeight(sub.modelData, sub.wantedHeight);
                Qt.callLater(sub.showWhenReady);
            }

            x: root.subX(sub.index)
            y: root.subY
            z: sub.index + 1
            width: root.geometry.subWidth
            height: root.shownSubHeight

            // Subpanels fade in and slide out of the main view, timed like
            // panels (Settings → Animations).
            // It appears once the panel has made room for it (width and strip
            // height settled), fading in and sliding a little out of the
            // main view.
            property bool shown: false

            function showWhenReady() {
                if (!sub.shown && root.sizeSettled)
                    sub.shown = true;
            }

            Connections {
                target: root

                function onSizeSettledChanged() {
                    sub.showWhenReady();
                }
            }

            opacity: sub.shown ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: ThemeService.moving ? ThemeService.panelDuration * (1 - root.roomShare) : ThemeService.fadeDuration
                    easing.type: Easing.OutQuad
                }
            }

            transform: Translate {
                x: sub.shown || !ThemeService.moving ? 0 : (root.edge === "left" ? -1 : 1) * ThemeService.spacingLg

                Behavior on x {
                    NumberAnimation {
                        duration: ThemeService.panelDuration * (1 - root.roomShare)
                        easing.type: ThemeService.easingElastic
                        easing.overshoot: ThemeService.elasticOvershoot
                    }
                }
            }

            // Opaque: it may cover another subpanel or the main view.
            Surface {
                anchors.fill: parent
                bordered: true
                padding: 0
                radius: ThemeService.radiusLg

                MouseArea {
                    width: sub.width
                    height: sub.height
                    acceptedButtons: Qt.AllButtons
                }
            }

            IconButton {
                id: backButton

                x: ThemeService.spacingMd
                y: ThemeService.spacingMd
                icon: "chevron-left"
                iconSize: "normal"
                label: TranslationService.tr("panel.back")
                focus: true
                onClicked: PanelService.closeSubpanel(sub.modelData)
            }

            TextLabel {
                anchors.left: backButton.right
                anchors.leftMargin: ThemeService.spacingMd
                anchors.right: parent.right
                anchors.rightMargin: ThemeService.spacingLg
                anchors.verticalCenter: backButton.verticalCenter
                text: sub.spec?.title ?? ""
                size: "xl"
                heading: true
            }

            Loader {
                id: subContent

                x: ThemeService.spacingLg
                y: backButton.y + backButton.height + ThemeService.spacingMd
                width: parent.width - 2 * ThemeService.spacingLg
                height: parent.height - y - ThemeService.spacingLg
                sourceComponent: sub.spec?.component ?? null
            }
        }
    }

    // A confirmation asked from the panel, over it; the panel stays open.
    Loader {
        anchors.fill: parent
        z: 100
        active: root.open && PanelService.dialog !== null

        sourceComponent: ConfirmDialog {
            dialog: PanelService.dialog
        }
    }
}
