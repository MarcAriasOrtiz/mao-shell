pragma ComponentBehavior: Bound

import QtQuick
import qs.services.assistant
import qs.services.config
import qs.services.panels
import qs.services.theme
import "../../services/assistant/conversationLogic.js" as Conversations

// The kept conversations (P6-002): a click opens one; each can be deleted, and
// all of them, after a confirmation.
//
// Signals: chosen() - one was opened.
ListView {
    id: root

    required property var colours
    // { id, conversation } of the pending confirmation; conversation "" for all.
    property var asking: null

    signal chosen()

    function ask(conversation: string, name: string) {
        const id = PanelService.confirm({
            title: TranslationService.tr(conversation === "" ? "assistant.history.clear.title" : "assistant.history.delete.title"),
            message: conversation === "" ? TranslationService.tr("assistant.history.clear.message", { n: root.count }) : name,
            confirmText: TranslationService.tr("assistant.history.delete.accept"),
            icon: "trash",
            destructive: true
        });
        if (id !== 0)
            root.asking = { id: id, conversation: conversation };
    }

    function when(updated: real): string {
        const age = Conversations.age(updated, Date.now());
        return age.kind === "date" ? new Date(updated).toLocaleDateString(TranslationService.locale, Locale.ShortFormat)
            : TranslationService.tr(`assistant.history.${age.kind}`, { n: age.n });
    }

    model: AssistantService.conversations
    spacing: ThemeService.spacingSm
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    activeFocusOnTab: true
    keyNavigationEnabled: true
    highlightMoveDuration: 0

    Accessible.role: Accessible.List
    Accessible.name: TranslationService.tr("assistant.history")

    Connections {
        target: PanelService

        function onAnswered(id: int, accepted: bool) {
            if (id !== root.asking?.id)
                return;
            const conversation = root.asking.conversation;
            root.asking = null;
            if (!accepted)
                return;
            if (conversation === "")
                AssistantService.removeConversations();
            else
                AssistantService.removeConversation(conversation);
        }
    }

    delegate: Item {
        id: row

        required property var modelData
        required property int index
        readonly property bool lit: pointer.containsMouse || (root.activeFocus && row.ListView.isCurrentItem)

        function open() {
            AssistantService.openConversation(row.modelData.id);
            root.chosen();
        }

        width: root.width
        height: Math.max(name.implicitHeight + age.implicitHeight, remove.height) + ThemeService.spacing

        Accessible.role: Accessible.Button
        Accessible.name: `${row.modelData.title}. ${age.text}`
        Accessible.onPressAction: row.open()

        Rectangle {
            anchors.fill: parent
            radius: ThemeService.radiusSm
            color: Qt.alpha(root.colours.main, row.lit ? 0.22 : 0.08)
            border.width: row.modelData.id === AssistantService.current || (root.activeFocus && row.ListView.isCurrentItem) ? 1 : 0
            border.color: root.colours.main
        }

        MouseArea {
            id: pointer

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.open()
        }

        Column {
            anchors.left: parent.left
            anchors.right: remove.left
            anchors.margins: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter

            Text {
                id: name

                width: parent.width
                text: row.modelData.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: root.colours.light
                font.family: ThemeService.fontMono
                font.pixelSize: ThemeService.textSize
            }

            Text {
                id: age

                text: root.when(row.modelData.updated)
                textFormat: Text.PlainText
                color: root.colours.main
                font.family: ThemeService.fontMono
                font.pixelSize: ThemeService.textSizeSm
            }
        }

        ScreenButton {
            id: remove

            anchors.right: parent.right
            anchors.rightMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            colours: root.colours
            text: TranslationService.tr("assistant.history.delete")
            label: `${TranslationService.tr("assistant.history.delete")}: ${row.modelData.title}`
            onClicked: root.ask(row.modelData.id, row.modelData.title)
        }
    }

    Keys.onPressed: event => {
        const kept = AssistantService.conversations[root.currentIndex];
        if (kept === undefined || event.isAutoRepeat)
            return;
        if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
            event.accepted = true;
            AssistantService.openConversation(kept.id);
            root.chosen();
        } else if (event.key === Qt.Key_Delete) {
            event.accepted = true;
            root.ask(kept.id, kept.title);
        }
    }

    Text {
        anchors.centerIn: parent
        width: parent.width
        visible: root.count === 0
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: TranslationService.tr("assistant.history.empty")
        textFormat: Text.PlainText
        color: root.colours.light
        font.family: ThemeService.fontMono
        font.pixelSize: ThemeService.textSize
    }
}
