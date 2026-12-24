import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme

// The question of DisplayPrompt. "Go back" has the focus, so a key pressed by
// accident never keeps a mode; Escape goes back too.
// Quickshell creates PanelWindow at runtime; the linter wrongly reports it as uncreatable.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    readonly property var trial: MonitorService.trial
    readonly property int seconds: root.trial?.secondsLeft ?? 0

    // The monitor that changed, or any that is there. Its name is kept, so
    // the window does not move while the trial ends.
    property string screenName: ""

    Component.onCompleted: root.screenName = MonitorService.monitors.find(m => m.key === root.trial?.key)?.name ?? ""
    screen: Quickshell.screens.find(s => s.name === root.screenName) ?? Quickshell.screens[0] ?? null

    // No anchors: the compositor centres it.
    implicitWidth: card.implicitWidth
    implicitHeight: card.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "mao-shell-display-prompt"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Rectangle {
        id: card

        anchors.fill: parent
        implicitWidth: Math.round(ThemeService.textSize * 30)
        implicitHeight: column.height + 2 * ThemeService.spacingLg
        radius: ThemeService.radiusLg
        color: ThemeService.surface
        border.width: 1
        border.color: ThemeService.border

        Accessible.role: Accessible.AlertMessage
        Accessible.name: title.text
        Accessible.description: countdown.text

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: MonitorService.goBack()

            Column {
                id: column

                x: ThemeService.spacingLg
                y: ThemeService.spacingLg
                width: parent.width - 2 * ThemeService.spacingLg
                spacing: ThemeService.spacingMd

                TextLabel {
                    id: title

                    width: parent.width
                    wrapMode: Text.Wrap
                    heading: true
                    size: "lg"
                    text: TranslationService.tr("displays.keep.title")
                }

                TextLabel {
                    id: countdown

                    width: parent.width
                    wrapMode: Text.Wrap
                    tone: "muted"
                    text: TranslationService.tr("displays.keep.countdown", { seconds: root.seconds })
                }

                // The time left, without motion of its own.
                Rectangle {
                    width: parent.width
                    height: 4
                    radius: 2
                    color: ThemeService.surfaceHovered

                    Rectangle {
                        width: parent.width * Math.min(1, root.seconds / Math.max(1, MonitorService.trialSeconds))
                        height: parent.height
                        radius: parent.radius
                        color: ThemeService.primary
                    }
                }

                Flow {
                    width: parent.width
                    spacing: ThemeService.spacingSm

                    ActionButton {
                        focus: true
                        text: TranslationService.tr("displays.keep.back")
                        onClicked: MonitorService.goBack()
                    }

                    ActionButton {
                        emphasized: true
                        enabled: root.trial?.phase === "waiting"
                        text: TranslationService.tr("displays.keep.keep")
                        onClicked: MonitorService.keep()
                    }
                }
            }
        }
    }
}
