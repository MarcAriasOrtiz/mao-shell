pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.services.config
import qs.services.theme
import "../../services/assistant/answerLogic.js" as Answers

// One message of the conversation (P6-002): what the user wrote after a ">",
// or the assistant's answer with its Markdown and its code in boxes that can
// be copied. The text can be selected.
//
// The model's words are not trusted (answerLogic.js): no HTML, no pictures, and
// only web links open, when they are clicked.
Column {
    id: root

    property string role: "assistant"
    property string text: ""
    required property var colours

    spacing: ThemeService.spacingSm

    component Words: TextEdit {
        readOnly: true
        selectByMouse: true
        activeFocusOnPress: true
        wrapMode: TextEdit.Wrap
        color: root.colours.light
        selectionColor: root.colours.main
        selectedTextColor: root.colours.back
        font.family: ThemeService.fontMono
        font.pixelSize: ThemeService.textSize
    }

    TextEdit {
        id: reader

        visible: false
        // Not the one Qt gives to code, to tell them apart.
        font.family: "Sans Serif"
        font.pixelSize: ThemeService.textSize
    }

    Row {
        visible: root.role === "user"
        width: root.width

        Text {
            id: mark

            text: "> "
            textFormat: Text.PlainText
            color: root.colours.main
            font.family: ThemeService.fontMono
            font.pixelSize: ThemeService.textSize
            font.bold: true
        }

        Words {
            width: root.width - mark.width
            text: root.role === "user" ? root.text : ""
            textFormat: TextEdit.PlainText
            font.bold: true
            Accessible.name: root.role === "user" ? root.text : ""
        }
    }

    Repeater {
        model: root.role === "user" ? [] : Answers.blocks(root.text)

        Loader {
            id: block

            required property var modelData

            width: root.width
            sourceComponent: block.modelData.kind === "code" ? code : words

            Component {
                id: words

                Words {
                    id: paragraph

                    readonly property string source: Answers.safeMarkdown(block.modelData.text)
                    property bool ready: false
                    readonly property string mark: String(root.colours.main)

                    // Read as Markdown, then shown as the HTML Qt makes of it.
                    function convert() {
                        if (!paragraph.ready)
                            return;
                        reader.textFormat = TextEdit.MarkdownText;
                        reader.text = paragraph.source;
                        reader.textFormat = TextEdit.RichText;
                        paragraph.text = Answers.recoloured(reader.getFormattedText(0, reader.length), paragraph.mark);
                    }

                    textFormat: TextEdit.RichText
                    Component.onCompleted: {
                        paragraph.ready = true;
                        // `reader` takes text only once everything here is made.
                        Qt.callLater(paragraph.convert);
                    }
                    onSourceChanged: paragraph.convert()
                    onMarkChanged: paragraph.convert()
                    onFontChanged: paragraph.convert()
                    Accessible.name: block.modelData.text
                    onLinkActivated: link => {
                        if (Answers.isWebLink(link))
                            Quickshell.execDetached(["xdg-open", link]);
                    }

                    HoverHandler {
                        cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor
                    }
                }
            }

            Component {
                id: code

                Rectangle {
                    implicitHeight: strip.height + listing.height + ThemeService.spacing
                    radius: ThemeService.radiusSm
                    color: Qt.alpha(root.colours.back, 0.85)
                    border.width: 1
                    border.color: Qt.alpha(root.colours.main, 0.45)

                    Item {
                        id: strip

                        x: ThemeService.spacing
                        width: parent.width - 2 * x
                        height: copy.height + ThemeService.spacingSm

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: block.modelData.lang
                            textFormat: Text.PlainText
                            color: root.colours.main
                            font.family: ThemeService.fontMono
                            font.pixelSize: ThemeService.textSizeSm
                        }

                        ScreenButton {
                            id: copy

                            property bool done: false

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            colours: root.colours
                            text: TranslationService.tr(copy.done ? "assistant.copied" : "assistant.copy")
                            onClicked: {
                                Quickshell.clipboardText = block.modelData.text;
                                copy.done = true;
                                back.restart();
                            }

                            Timer {
                                id: back

                                interval: 1500
                                onTriggered: copy.done = false
                            }
                        }
                    }

                    Flickable {
                        id: listing

                        x: ThemeService.spacing
                        y: strip.height
                        width: parent.width - 2 * x
                        height: lines.implicitHeight
                        contentWidth: lines.implicitWidth
                        contentHeight: height
                        flickableDirection: Flickable.HorizontalFlick
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true

                        Words {
                            id: lines

                            text: block.modelData.text
                            textFormat: TextEdit.PlainText
                            wrapMode: TextEdit.NoWrap
                            font.pixelSize: ThemeService.textSizeSm
                            Accessible.name: block.modelData.text
                        }
                    }
                }
            }
        }
    }
}
