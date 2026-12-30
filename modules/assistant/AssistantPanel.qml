pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.motion
import qs.components.panels
import qs.services.assistant
import qs.services.config
import qs.services.panels
import qs.services.theme
import "assistantLook.js" as Look

// The assistant's panel (COMPONENT_SPECS.md §27.3, P6-002; look chosen by the
// user, 2026-12-30): the whole panel is a dark screen with the mascot, and the
// conversation is written over its lower part. The mascot leaves room as the
// conversation grows.
//
// Keys: Enter asks and Shift+Enter starts a line; Ctrl+N a new conversation;
// Ctrl+H the kept ones; Page Up and Page Down move through the conversation;
// Escape stops the answer, leaves the history or closes. Opened by hovering,
// the first press inside keeps it open.
FocusScope {
    id: root

    readonly property var screen: Quickshell.screens.find(s => s.name === PanelService.activeScreen) ?? null
    // Room inside the bars, less the panel's padding and a margin.
    readonly property real room: (root.screen?.height ?? 900) - ThemeService.barThicknessTop - ThemeService.barThickness - 4 * ThemeService.spacingLg
    readonly property var settings: ConfigService.values.assistant ?? ({})
    readonly property string character: ["oni", "robot", "droide", "none"].includes(root.settings.character) ? root.settings.character : "oni"
    readonly property var colours: Look.colours(root.settings.colors, { surface: ThemeService.surface, primary: ThemeService.primary, text: ThemeService.text, accent: ThemeService.accent }, ThemeService.highContrast)
    readonly property int pad: ThemeService.spacingMd

    property bool history: false
    // Nothing was done for a while.
    property bool quiet: false
    property string error: ""

    // The part of the height left to the mascot.
    readonly property real figurePart: root.character === "none" ? 0.06 : root.history ? 0.3
        : Look.figurePart(root.height, talk.contentHeight + entry.height + 2 * root.pad)
    property real shownPart: root.figurePart

    Behavior on shownPart {
        MoveAnimation {
            speed: "slow"
        }
    }

    implicitWidth: Math.round(ThemeService.textSize * 31)
    implicitHeight: Math.min(root.room, Math.round(ThemeService.textSize * 60))

    function send() {
        const key = AssistantService.ask(input.text);
        root.error = key === "assistant.error.nothing" ? "" : key;
        if (key === "")
            input.clear();
        root.wake();
    }

    function startNew() {
        AssistantService.clear();
        root.history = false;
        root.error = "";
        input.forceActiveFocus();
        root.wake();
    }

    function wake() {
        root.quiet = false;
        sleep.restart();
    }

    onHistoryChanged: {
        if (root.history)
            kept.forceActiveFocus();
        else
            input.forceActiveFocus();
    }
    Component.onCompleted: {
        input.forceActiveFocus();
        if (AssistantService.keyState === "unknown")
            AssistantService.refresh();
    }

    Timer {
        id: sleep

        interval: 90000
        running: true
        onTriggered: root.quiet = true
    }

    Connections {
        target: AssistantService

        function onPhaseChanged() {
            root.wake();
        }
    }

    Keys.onPressed: event => {
        const ctrl = event.modifiers === Qt.ControlModifier;
        if (event.key === Qt.Key_Escape && root.history) {
            root.history = false;
        } else if (event.key === Qt.Key_Escape && AssistantService.busy && !event.isAutoRepeat) {
            AssistantService.stop();
        } else if (ctrl && event.key === Qt.Key_N) {
            root.startNew();
        } else if (ctrl && event.key === Qt.Key_H) {
            root.history = !root.history;
        } else if (event.key === Qt.Key_PageUp) {
            talk.move(-talk.height * 0.8);
        } else if (event.key === Qt.Key_PageDown) {
            talk.move(talk.height * 0.8);
        } else {
            return;
        }
        event.accepted = true;
    }

    Item {
        id: display

        anchors.fill: parent
        anchors.margins: -Math.round(ThemeService.spacingLg / 2)

        Mascot {
            anchors.fill: parent
            radius: ThemeService.radiusLg
            character: root.character
            colours: root.colours
            figure: Look.figure(AssistantService.status, AssistantService.phase, root.quiet)
            figureHeight: height * root.shownPart
            look: pointer.hovered ? Math.max(-1, Math.min(1, pointer.point.position.x / width * 2 - 1)) : 0
        }

        HoverHandler {
            id: pointer
        }

        // The conversation reads over the falling code.
        Rectangle {
            anchors.fill: parent
            radius: ThemeService.radiusLg
            gradient: Gradient {
                GradientStop {
                    position: Math.max(0, root.shownPart - 0.04)
                    color: Qt.alpha(root.colours.back, 0)
                }
                GradientStop {
                    position: Math.min(1, root.shownPart + 0.06)
                    color: Qt.alpha(root.colours.back, ThemeService.highContrast ? 1 : 0.88)
                }
            }
            border.width: 1
            border.color: Qt.alpha(root.colours.main, 0.4)
        }
    }

    // Name and state, and what can be done.
    Item {
        id: header

        width: parent.width
        height: buttons.height
        z: 1

        Text {
            anchors.left: parent.left
            anchors.leftMargin: ThemeService.spacingSm
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, buttons.x - ThemeService.spacing)
            text: `mao · ${TranslationService.tr(`assistant.state.${Look.figure(AssistantService.status, AssistantService.phase, root.quiet)}`)}`
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: root.colours.main
            font.family: ThemeService.fontMono
            font.pixelSize: ThemeService.textSizeSm
        }

        Row {
            id: buttons

            anchors.right: parent.right

            ScreenButton {
                colours: root.colours
                text: TranslationService.tr("assistant.new")
                onClicked: root.startNew()
            }

            ScreenButton {
                colours: root.colours
                text: TranslationService.tr(root.history ? "assistant.back" : "assistant.history")
                onClicked: root.history = !root.history
            }

            ScreenButton {
                colours: root.colours
                text: "×"
                label: TranslationService.tr("assistant.close")
                onClicked: PanelService.close("assistant")
            }
        }
    }

    Flickable {
        id: talk

        // Follows what is written unless the user went up.
        property bool follow: true

        function move(by: real) {
            contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + by));
            follow = contentY >= contentHeight - height - 4;
        }

        function toEnd() {
            if (follow)
                contentY = Math.max(0, contentHeight - height);
        }

        x: ThemeService.spacingSm
        y: Math.max(header.height, root.height * root.shownPart)
        width: root.width - 2 * x
        height: Math.max(0, entry.y - root.pad - y)
        visible: !root.history
        contentWidth: width
        contentHeight: messages.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        onContentHeightChanged: Qt.callLater(talk.toEnd)
        onHeightChanged: Qt.callLater(talk.toEnd)
        onMovementEnded: talk.follow = talk.contentY >= talk.contentHeight - talk.height - 4

        Column {
            id: messages

            width: talk.width
            spacing: root.pad

            Text {
                width: parent.width
                visible: AssistantService.messages.length === 0 && !AssistantService.busy && AssistantService.error === "" && root.error === ""
                text: TranslationService.tr(AssistantService.status === "ready" ? "assistant.hello" : `assistant.error.${AssistantService.status}`)
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: root.colours.light
                font.family: ThemeService.fontMono
                font.pixelSize: ThemeService.textSize
            }

            Repeater {
                // The same messages keep their items while others arrive.
                model: ScriptModel {
                    values: AssistantService.messages.slice(-80)
                }

                AssistantMessage {
                    required property var modelData

                    width: messages.width
                    colours: root.colours
                    role: modelData.role
                    text: modelData.text
                }
            }

            AssistantMessage {
                visible: AssistantService.busy
                width: messages.width
                colours: root.colours
                text: AssistantService.answer === "" ? TranslationService.tr("assistant.thinking") : `${AssistantService.answer} ▌`
            }

            Text {
                readonly property string key: root.error || AssistantService.error

                width: parent.width
                visible: key !== ""
                text: key === "" ? "" : `! ${TranslationService.tr(key)}${AssistantService.errorDetail === "" ? "" : `\n${AssistantService.errorDetail}`}`
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: root.colours.accent
                font.family: ThemeService.fontMono
                font.pixelSize: ThemeService.textSizeSm
                Accessible.role: Accessible.AlertMessage
                Accessible.name: text
            }
        }
    }

    AssistantHistory {
        id: kept

        x: talk.x
        y: talk.y
        width: talk.width
        height: Math.max(0, clearAll.y - root.pad - y)
        visible: root.history
        colours: root.colours
        onChosen: root.history = false
    }

    ScreenButton {
        id: clearAll

        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: root.history
        enabled: kept.count > 0
        colours: root.colours
        text: TranslationService.tr("assistant.history.clear")
        onClicked: kept.ask("", "")
    }

    Rectangle {
        id: entry

        anchors.bottom: parent.bottom
        width: parent.width
        height: Math.min(field.contentHeight, field.lineHeight * 6) + 2 * ThemeService.spacing
        visible: !root.history
        radius: ThemeService.radius
        color: root.colours.back
        border.width: input.activeFocus ? ThemeService.focusRingWidth : 1
        border.color: input.activeFocus ? root.colours.main : Qt.alpha(root.colours.main, 0.45)

        Flickable {
            id: field

            readonly property real lineHeight: metrics.height

            anchors.left: parent.left
            anchors.right: action.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: ThemeService.spacing
            contentWidth: width
            contentHeight: input.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            FontMetrics {
                id: metrics

                font: input.font
            }

            TextEdit {
                id: input

                width: field.width
                focus: true
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                selectByMouse: true
                color: root.colours.light
                selectionColor: root.colours.main
                selectedTextColor: root.colours.back
                font.family: ThemeService.fontMono
                font.pixelSize: ThemeService.textSize

                Accessible.role: Accessible.EditableText
                Accessible.name: TranslationService.tr("assistant.write")

                onTextChanged: {
                    root.error = "";
                    root.wake();
                }
                onCursorRectangleChanged: {
                    const c = cursorRectangle;
                    if (c.y < field.contentY)
                        field.contentY = c.y;
                    else if (c.y + c.height > field.contentY + field.height)
                        field.contentY = c.y + c.height - field.height;
                }
                Keys.onPressed: event => {
                    if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                        event.accepted = true;
                        if (!event.isAutoRepeat)
                            root.send();
                    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                        event.accepted = true;
                        nextItemInFocusChain(event.key === Qt.Key_Tab)?.forceActiveFocus(Qt.TabFocusReason);
                    }
                }
            }

            Text {
                visible: input.text === "" && input.preeditText === ""
                text: TranslationService.tr("assistant.write")
                textFormat: Text.PlainText
                color: Qt.alpha(root.colours.light, 0.6)
                font: input.font
            }
        }

        ScreenButton {
            id: action

            anchors.right: parent.right
            anchors.rightMargin: ThemeService.spacing
            anchors.bottom: parent.bottom
            anchors.bottomMargin: ThemeService.spacing - ThemeService.spacingSm / 2
            colours: root.colours
            filled: true
            enabled: AssistantService.busy || input.text.trim() !== ""
            text: TranslationService.tr(AssistantService.busy ? "assistant.stop" : "assistant.send")
            onClicked: {
                if (AssistantService.busy)
                    AssistantService.stop();
                else
                    root.send();
            }
        }
    }

    // Above the content, so it sees every press; it never takes one.
    Item {
        anchors.fill: parent
        z: 10

        PointHandler {
            onActiveChanged: {
                if (active && PanelService.activeName === "assistant" && PanelService.mode === "hover")
                    PanelService.open("assistant", PanelService.activeScreen, "pinned");
            }
        }
    }

    Loader {
        anchors.fill: parent
        anchors.margins: -ThemeService.spacingLg
        z: 100
        active: PanelService.activeName === "assistant" && PanelService.dialog !== null
        onActiveChanged: {
            if (!active)
                (root.history ? kept : input).forceActiveFocus();
        }

        sourceComponent: ConfirmDialog {
            dialog: PanelService.dialog
        }
    }
}
