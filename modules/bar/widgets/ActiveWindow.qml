import QtQuick
import qs.components.text
import qs.services.config
import qs.services.hyprland

// Active window title (COMPONENT_SPECS.md §9.5): the title of the window last
// focused on this bar's monitor, from HyprlandService. Horizontal bars only.
//
// It elides to fit, and hides (width 0) when there is no window or when the
// bar has less than `minWidth` left for it. `room` is the length the bar can give this
// widget, set by WidgetHost from the free space in its section.
//
// Settings:
//   maxWidth - longest the title may grow, in pixels (default 360);
//   minWidth - below this much room the title hides (default 80).
TextLabel {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null
    property real room: Infinity

    readonly property string title: HyprlandService.windowTitle(root.screenScope?.name ?? "")
    readonly property real maxWidth: Math.max(40, root.settings?.maxWidth ?? 360)
    readonly property real minWidth: Math.max(0, root.settings?.minWidth ?? 80)
    readonly property real allowed: Math.min(root.maxWidth, root.room)
    readonly property bool shown: root.title !== "" && root.allowed >= root.minWidth

    text: root.title
    tone: "muted"
    width: root.shown ? Math.min(root.implicitWidth, root.allowed) : 0
    visible: root.shown
    // TextLabel elides on the right; middle elision keeps the application name
    // at the end of most titles visible.
    elide: Text.ElideMiddle
    Accessible.name: root.title === "" ? "" : TranslationService.tr("window.active", { title: root.title })
}
