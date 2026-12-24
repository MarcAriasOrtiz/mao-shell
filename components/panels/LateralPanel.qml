pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.buttons
import qs.components.motion
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import "lateralLogic.js" as Layout

// Floating lateral panel with a fixed navigation sidebar and up to two
// subpanels at its left (COMPONENT_SPECS.md §7.5, §21.2, §21.3). It registers
// `name` as a surface and is opened through PanelService. Its size depends on
// the monitor only (lateralLogic.js), never on the content.
//
// Properties:
//   views:     [{ name, icon, text, component }], in sidebar order.
//   subpanels: { <name>: { title, component } }.
// Escape closes the subpanel under the pointer, or the newest one. A click on
// an empty part of the main panel closes the subpanels; its controls work as
// usual, so they can open a second subpanel.
// Content fills its Loader and scrolls by itself when needed. Views already
// visited stay loaded while the panel is open, so they keep their scroll and
// values; the last view is shown again the next time.
//
// Motion (P5-004): a view appears from the top down (assets/shaders/reveal.frag)
// with a short rise, when the panel opens and when switching views; it takes
// input at once.
Scope {
    id: root

    required property string name
    property var views: []
    property var subpanels: ({})

    readonly property bool open: PanelService.activeName === root.name && PanelService.mode === "pinned"
    // The view shown, also while the panel closes.
    property string currentView: ""

    LoggingCategory {
        id: log
        name: "mao.components.panels"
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
            console.warn(log, `${root.name}: unknown view "${PanelService.view}"`);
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
            console.warn(log, `${root.name}: unknown subpanel "${sub}"`);
            PanelService.closeSubpanel(sub);
        }
    }

    onOpenChanged: Qt.callLater(root.sync)
    Component.onCompleted: {
        PanelService.registerSurface(root.name);
        Qt.callLater(root.sync);
    }
    Component.onDestruction: PanelService.unregisterSurface(root.name)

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

    SurfaceLoader {
        open: root.open
        screenName: root.open ? PanelService.activeScreen : ""
        layerNamespace: "mao-shell-panel"
        onDismissed: PanelService.close(root.name)

        content: FocusScope {
            id: page

            readonly property real margin: ThemeService.spacingLg
            readonly property var shownSubpanels: root.open ? PanelService.subpanels.filter(n => root.subpanels[n] !== undefined) : []
            readonly property var geometry: Layout.layout({
                x: ThemeService.barThickness + page.margin,
                y: ThemeService.barThicknessTop + page.margin,
                width: page.width - 2 * (ThemeService.barThickness + page.margin),
                height: page.height - ThemeService.barThicknessTop - ThemeService.barThickness - 2 * page.margin
            }, ThemeService.spacingMd, page.shownSubpanels.length)

            // The newest level takes the focus; a closed one gives it back to
            // the item that had it in the level below.
            Keys.onEscapePressed: event => {
                const hovered = page.hoveredSubpanel();
                event.accepted = hovered !== "";
                if (event.accepted && !event.isAutoRepeat)
                    PanelService.closeSubpanel(hovered);
            }

            // The subpanel under the pointer, or "".
            property string pointed: ""

            function hoveredSubpanel(): string {
                return page.shownSubpanels.includes(page.pointed) ? page.pointed : "";
            }

            onShownSubpanelsChanged: Qt.callLater(page.focusNewest)

            function focusNewest() {
                const newest = subRepeater.count > 0 ? subRepeater.itemAt(subRepeater.count - 1) as FocusScope : null;
                (newest ?? main).forceActiveFocus();
            }

            FocusScope {
                id: main

                x: page.geometry.main.x
                y: page.geometry.main.y
                width: page.geometry.main.width
                height: page.geometry.main.height
                focus: true

                Surface {
                    anchors.fill: parent
                    translucent: true
                    bordered: true
                    padding: 0
                    radius: ThemeService.radiusLg

                    MouseArea {
                        width: main.width
                        height: main.height
                        acceptedButtons: Qt.AllButtons
                        onClicked: PanelService.closeSubpanels()
                    }
                }

                Column {
                    id: sidebar

                    x: ThemeService.spacingMd
                    y: ThemeService.spacingLg
                    width: Math.round(72 * ThemeService.uiScale)
                    spacing: ThemeService.spacingSm

                    Repeater {
                        id: navigation

                        model: root.views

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

                    x: sidebar.x + sidebar.width + ThemeService.spacingMd
                    y: ThemeService.spacingLg
                    width: 1
                    height: parent.height - 2 * y
                    color: ThemeService.border
                }

                Repeater {
                    model: root.views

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

                        onShownNowChanged: {
                            if (view.shownNow)
                                view.reveal();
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
                        y: ThemeService.spacingLg
                        width: main.width - x - ThemeService.spacingLg
                        height: main.height - 2 * ThemeService.spacingLg
                        active: view.visited
                        visible: view.current
                        sourceComponent: view.modelData.component
                        onCurrentChanged: {
                            if (view.current)
                                view.visited = true;
                        }
                        Component.onCompleted: {
                            if (view.current)
                                view.visited = true;
                        }
                    }
                }
            }

            Repeater {
                id: subRepeater

                // A ScriptModel keeps the subpanels that stay open.
                model: ScriptModel {
                    values: page.shownSubpanels
                }

                delegate: FocusScope {
                    id: sub

                    required property string modelData
                    required property int index
                    readonly property var spec: root.subpanels[modelData] ?? null
                    readonly property var rect: page.geometry.subpanels[index] ?? null

                    x: sub.rect?.x ?? 0
                    y: sub.rect?.y ?? 0
                    z: sub.index + 1
                    width: sub.rect?.width ?? 0
                    height: sub.rect?.height ?? 0

                    HoverHandler {
                        onHoveredChanged: {
                            if (hovered)
                                page.pointed = sub.modelData;
                            else if (page.pointed === sub.modelData)
                                page.pointed = "";
                        }
                    }

                    // Subpanels slide in from the panel and fade in, timed like
                    // panels (Settings → Animations).
                    Behavior on x {
                        enabled: sub.opacity === 1

                        NumberAnimation {
                            duration: ThemeService.panelDuration
                            easing.type: Easing.OutCubic
                        }
                    }

                    NumberAnimation on opacity {
                        from: 0
                        to: 1
                        duration: ThemeService.moving ? ThemeService.panelDuration : ThemeService.fadeDuration
                        easing.type: Easing.OutQuad
                    }

                    transform: Translate {
                        id: slideIn

                        NumberAnimation on x {
                            from: ThemeService.spacingLg * 3
                            to: 0
                            duration: ThemeService.panelDuration
                            easing.type: ThemeService.easingElastic
                            easing.overshoot: ThemeService.elasticOvershoot
                        }
                    }

                    // Opaque: it may cover another panel.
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
                        icon: "back"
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
                        x: ThemeService.spacingLg
                        y: backButton.y + backButton.height + ThemeService.spacingMd
                        width: parent.width - 2 * ThemeService.spacingLg
                        height: parent.height - y - ThemeService.spacingLg
                        sourceComponent: sub.spec?.component ?? null
                    }
                }
            }
        }
    }
}
