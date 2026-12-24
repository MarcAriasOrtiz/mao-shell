pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import qs.components.controls
import qs.components.motion
import qs.services.panels
import qs.services.theme

// Full-screen layer surface shared by overlays, lateral panels and dialogs, so
// they all close the same way: Escape goes back one level, a click outside
// the content closes it, and a click on another monitor clears the focus grab
// (dismissed). It takes the keyboard while open; when it goes, Hyprland
// returns the focus to the window that had it. While closing it takes no input.
//
// The content fills the window and must accept clicks on what it draws. A
// pending confirmation (PanelService.dialog) is drawn above it; the content
// keeps its focus and gets it back afterwards.
//
// Motion (P5-004): it fades in while the content grows from slightly smaller
// with an elastic settle, and closes quicker (Openness). Content whose
// `closeStill` is true when it closes goes at once, without the fade and
// shrink (the wallpaper selector, whose preview is then the same image as
// the desktop below, P5-005).
// Quickshell creates PanelWindow at runtime; the linter wrongly reports it as uncreatable.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    // The SurfaceLoader that owns this window, set right after loading.
    property var host: null

    readonly property bool open: root.host?.open ?? false
    readonly property bool scrim: root.host?.scrim ?? false

    function dismissed() {
        root.host?.dismissed();
    }

    function finishClose() {
        if (root.host !== null)
            root.host.shown = false;
    }

    screen: root.host?.shownScreen ?? null
    visible: root.host !== null

    property bool ready: false
    readonly property real openness: opening.value

    // Kept while the dialog fades with the window.
    property var shownDialog: null
    readonly property bool dialogOpen: root.open && PanelService.dialog !== null

    Openness {
        id: opening

        open: root.open && root.ready
    }

    function updateDialog() {
        if (root.dialogOpen)
            root.shownDialog = PanelService.dialog;
        else if (root.open)
            root.shownDialog = null;
        if (root.open && !root.dialogOpen)
            page.forceActiveFocus();
    }

    onOpennessChanged: {
        if (root.openness === 0 && !root.open)
            root.finishClose();
    }
    // The content asks to go at once when it closes.
    readonly property var loadedContent: content.item
    readonly property bool closeStill: root.loadedContent?.closeStill === true

    onOpenChanged: {
        if (!root.open && (root.openness === 0 || root.closeStill))
            root.finishClose();
        root.updateDialog();
        root.updateGrab();
    }
    onDialogOpenChanged: root.updateDialog()
    Component.onCompleted: {
        root.ready = true;
        root.updateDialog();
        root.updateGrab();
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {
        width: root.open ? root.width : 0
        height: root.open ? root.height : 0
    }

    WlrLayershell.namespace: root.host?.layerNamespace ?? "mao-shell-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Delayed for the same reason as in BarFrame.
    function updateGrab() {
        grabDelay.ready = false;
        if (root.open)
            grabDelay.restart();
        else
            grabDelay.stop();
    }

    HyprlandFocusGrab {
        active: root.open && grabDelay.ready
        windows: [root]
        onCleared: {
            if (root.open)
                root.dismissed();
        }
    }

    Timer {
        id: grabDelay

        property bool ready: false

        interval: 50
        onTriggered: grabDelay.ready = true
    }

    FocusScope {
        id: keys

        anchors.fill: parent
        focus: true
        opacity: Math.min(1, root.openness)
        Keys.onEscapePressed: event => {
            if (root.open && !event.isAutoRepeat)
                PanelService.back();
        }

        Rectangle {
            anchors.fill: parent
            visible: root.scrim
            color: (root.host?.dim ?? -1) < 0 ? ThemeService.overlay : Qt.alpha(ThemeService.overlay, Math.min(1, root.host.dim))
        }

        FocusScope {
            id: page

            anchors.fill: parent
            focus: true
            scale: 0.96 + 0.04 * root.openness

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onClicked: root.dismissed()
            }

            Loader {
                id: content

                anchors.fill: parent
                focus: true
                sourceComponent: root.host?.content ?? null
                // The content is the focused item, so its own focus applies.
                onLoaded: (item as Item).focus = true
            }
        }

        Loader {
            anchors.fill: parent
            active: root.shownDialog !== null

            sourceComponent: ConfirmDialog {
                dialog: root.shownDialog
                scrim: !root.scrim || (root.host?.content ?? null) !== null
            }
        }
    }

    FocusWatch {}
}
