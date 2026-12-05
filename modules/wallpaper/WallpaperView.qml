pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.inputs
import qs.components.panels
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.wallpaper

// The selector's content (COMPONENT_SPECS.md §20.1): a near-fullscreen panel
// with the search, the image grid with file names and a larger preview of the
// image under the pointer (or, without one, the selected image). The search
// field keeps the focus: arrows and Page Up/Down move the selection, Enter
// applies it. A click applies an image to every monitor; hovering never does.
// The first cell is always "random": any of the images shown (every image, or
// those that match the search), other than the current one. The selection
// starts on it; typing a search moves it to the first match.
// The panel closes once awww shows the image (done); when applying fails it
// stays open with the error. Escape closes it.
FocusScope {
    id: root

    signal done

    readonly property var shown: WallpaperService.filter(field.text)
    readonly property var randomEntry: ({ random: true, path: "", key: "", name: "", rel: "" })
    // The grid: "random" first, then the images.
    readonly property var entries: root.shown.length > 0 ? [root.randomEntry].concat(root.shown) : []
    readonly property int cellWidth: Math.max(160, Math.round(ThemeService.textSize * 13))
    readonly property int cellHeight: Math.round(root.cellWidth * 0.62) + ThemeService.textSize + 3 * ThemeService.spacingSm
    // The image under the pointer, else the selected one.
    property var hovered: null
    readonly property var previewed: root.hovered ?? root.entries[grid.currentIndex] ?? null
    readonly property bool previewRandom: root.previewed?.random === true
    property string error: ""
    // The image this panel asked for, until awww shows it.
    property string requested: ""

    function applyAt(index: int) {
        const entry = root.entries[index] ?? null;
        if (entry === null)
            return;
        grid.currentIndex = index;
        const path = entry.random ? WallpaperService.randomPath(field.text) : entry.path;
        const e = path === "" ? "wallpaper.error.notFound" : WallpaperService.apply(path);
        root.error = e === "" ? "" : TranslationService.tr(e);
        root.requested = e === "" ? path : "";
    }

    Connections {
        target: WallpaperService

        function onWallpaperSet(path: string) {
            if (path === root.requested) {
                root.requested = "";
                root.done();
            }
        }
    }

    function move(step: int) {
        if (grid.count > 0)
            grid.currentIndex = Math.max(0, Math.min(grid.count - 1, grid.currentIndex + step));
    }

    Keys.onPressed: event => {
        const columns = Math.max(1, Math.floor(grid.width / root.cellWidth));
        const page = columns * Math.max(1, Math.floor(grid.height / root.cellHeight));
        if (event.key === Qt.Key_Right)
            root.move(1);
        else if (event.key === Qt.Key_Left)
            root.move(-1);
        else if (event.key === Qt.Key_Down)
            root.move(columns);
        else if (event.key === Qt.Key_Up)
            root.move(-columns);
        else if (event.key === Qt.Key_PageDown)
            root.move(page);
        else if (event.key === Qt.Key_PageUp)
            root.move(-page);
        else
            return;
        root.hovered = null;
        event.accepted = true;
    }

    Surface {
        id: box

        anchors.centerIn: parent
        width: Math.round(parent.width * 0.88)
        height: Math.round(parent.height * 0.86)
        translucent: true
        bordered: true
        radius: ThemeService.radiusLg
        padding: ThemeService.spacingLg

        // Clicks on the panel do not close the selector.
        MouseArea {
            anchors.fill: parent
            anchors.margins: -box.padding
            acceptedButtons: Qt.AllButtons
        }

        Row {
            id: header

            width: parent.width
            spacing: ThemeService.spacingLg

            TextLabel {
                id: title

                anchors.verticalCenter: parent.verticalCenter
                size: "lg"
                font.bold: true
                text: TranslationService.tr("wallpaper.title")
            }

            TextField {
                id: field

                width: Math.min(box.width * 0.4, header.width - title.width - count.width - 2 * header.spacing)
                focus: true
                icon: "search"
                maximumLength: 128
                placeholder: TranslationService.tr("wallpaper.search")
                error: root.error
                onEdited: root.error = ""
                onTextChanged: grid.currentIndex = root.shown.length === 0 ? -1 : text.trim() === "" ? 0 : 1
                onAccepted: root.applyAt(grid.currentIndex)
            }

            TextLabel {
                id: count

                anchors.verticalCenter: parent.verticalCenter
                tone: "muted"
                size: "sm"
                text: TranslationService.tr("wallpaper.count", { shown: root.shown.length, total: WallpaperService.images.length })
                    + (WallpaperService.thumbsPending > 0 ? ` · ${TranslationService.tr("wallpaper.thumbsPending", { count: WallpaperService.thumbsPending })}` : "")
            }
        }

        Item {
            id: body

            anchors.top: header.bottom
            anchors.topMargin: ThemeService.spacingLg
            anchors.bottom: parent.bottom
            width: parent.width

            GridView {
                id: grid

                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.floor(body.width * 0.62 / root.cellWidth) * root.cellWidth
                cellWidth: root.cellWidth
                cellHeight: root.cellHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.entries
                currentIndex: root.entries.length > 0 ? 0 : -1
                highlightMoveDuration: ThemeService.durationFast
                cacheBuffer: root.cellHeight * 2
                keyNavigationEnabled: false

                Accessible.role: Accessible.List
                Accessible.name: TranslationService.tr("wallpaper.title")

                delegate: WallpaperCell {
                    width: root.cellWidth
                    height: root.cellHeight
                    current: GridView.isCurrentItem
                    onApplied: root.applyAt(index)
                    onHoveredChanged: {
                        if (hovered)
                            root.hovered = modelData;
                        else if (root.hovered === modelData)
                            root.hovered = null;
                    }
                }
            }

            TextLabel {
                anchors.centerIn: grid
                width: grid.width * 0.8
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: grid.count === 0
                tone: "muted"
                text: TranslationService.tr(WallpaperService.scanStatus === "ready"
                    ? (WallpaperService.images.length === 0 ? "wallpaper.empty" : "wallpaper.none")
                    : `wallpaper.scan.${WallpaperService.scanStatus}`, { folder: WallpaperService.folder })
            }

            // The larger preview (§20.4): never applies anything.
            Column {
                anchors.left: grid.right
                anchors.leftMargin: ThemeService.spacingLg
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: ThemeService.spacingMd

                Rectangle {
                    width: parent.width
                    height: Math.min(Math.round(width * 0.62), body.height * 0.7)
                    radius: ThemeService.radius
                    color: ThemeService.surfaceElevated
                    clip: true

                    Image {
                        id: large

                        anchors.fill: parent
                        source: root.previewed === null || root.previewRandom ? "" : `file://${root.previewed.path}`
                        sourceSize: Qt.size(width * 2, height * 2)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                    }

                    // The thumbnail meanwhile, so the preview never flashes empty.
                    Image {
                        anchors.fill: parent
                        visible: large.status !== Image.Ready
                        source: root.previewed === null || root.previewRandom ? "" : WallpaperService.thumbUrl(root.previewed.key)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }

                    Icon {
                        anchors.centerIn: parent
                        visible: root.previewRandom
                        name: "shuffle"
                        size: "xl"
                        tone: "primary"
                    }
                }

                TextLabel {
                    width: parent.width
                    font.bold: true
                    elide: Text.ElideMiddle
                    text: root.previewRandom ? TranslationService.tr("wallpaper.random") : root.previewed?.name ?? ""
                }

                TextLabel {
                    width: parent.width
                    size: "sm"
                    tone: "muted"
                    elide: Text.ElideMiddle
                    text: root.previewRandom
                        ? TranslationService.tr(field.text.trim() === "" ? "wallpaper.randomAll" : "wallpaper.randomMatches", { count: root.shown.length })
                        : root.previewed?.rel ?? ""
                }

                TextLabel {
                    width: parent.width
                    size: "sm"
                    wrapMode: Text.Wrap
                    tone: WallpaperService.applyError !== "" ? "normal" : "muted"
                    color: WallpaperService.applyError !== "" ? ThemeService.error : ThemeService.textMuted
                    text: WallpaperService.applying ? TranslationService.tr("wallpaper.applying")
                        : WallpaperService.applyError !== "" ? TranslationService.tr(WallpaperService.applyError)
                        : WallpaperService.status === "unavailable" ? TranslationService.tr("wallpaper.error.unavailable")
                        : TranslationService.tr("wallpaper.keys")
                }
            }
        }
    }
}
