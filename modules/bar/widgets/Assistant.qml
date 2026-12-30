import qs.services.assistant
import qs.services.config
import qs.services.panels

// Assistant button (COMPONENT_SPECS.md §27.3, P6-002): the chosen character.
// Hovering opens the conversation (the module panel "assistant"), and a click
// keeps it open. Its colour changes while an answer is being written.
//
// Settings: none.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null

    // Hover and press feedback, and the panel that grows out of it (WidgetHost).
    readonly property bool clickable: true
    readonly property string panelName: "assistant"
    readonly property bool panelOnHover: true
    readonly property string character: ConfigService.values.assistant?.character ?? "oni"

    icon: ["oni", "robot", "droide"].includes(root.character) ? `assistant-${root.character}` : "assistant"
    tone: AssistantService.busy ? "accent" : PanelService.activeName === "assistant" && PanelService.activeScreen === (root.screenScope?.name ?? "") ? "primary" : "bar"
    label: TranslationService.tr("settings.widget.assistant")

    onClicked: PanelService.toggle("assistant", root.screenScope?.name ?? "")
}
