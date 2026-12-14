pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.inputs
import qs.components.layouts
import qs.components.motion
import qs.components.panels
import qs.components.text
import qs.services.applications
import qs.services.audio
import qs.services.bluetooth
import qs.services.clipboard
import qs.services.config
import qs.services.files
import qs.services.network
import qs.services.notifications
import qs.services.panels
import qs.services.session
import qs.services.theme
import "launcherLogic.js" as Logic
import "calculatorLogic.js" as Calc
import "launcherActions.js" as Actions

// The launcher's content. The search field keeps the focus: arrows and Page
// Up/Down move the selection and Enter launches it. The field stays in place
// while the list grows and shrinks. Matching settings (COMPONENT_SPECS.md
// §19.7) come after the first three applications and open the settings window
// on them.
//
// Modes by prefix (§19.3, §19.4): "c " turns the launcher into a calculator
// (the expression and its result; Enter keeps the result in the field and in
// a short history, nothing is copied); "f " searches files in the home
// directory (FileService) and opens the chosen one with its default
// application; "!" runs an allow-listed command (CommandModeService) and
// shows its output, with Up/Down for the commands run before; "v " lists and
// searches the clipboard history (ClipboardService, §26) with a preview of
// the chosen item: Enter copies it again, Shift+Delete removes it.
//
// Quick actions and shell features (§19.6, §19.8; launcherActions.js) are
// searched with the applications and settings: session actions, Do Not
// Disturb, Bluetooth, Wi-Fi, audio devices, paired devices and the panels.
// Each runs through its service; log out, reboot and shutdown ask for
// confirmation in SessionService. No web results.
//
// Motion (P5-005): when the launcher opens or changes mode, the rows enter in
// a short stagger; while typing, new rows only brighten quickly, so nothing
// slows the typing. The calculator and command views fade in.
FocusScope {
    id: root

    // Rows created now enter fully (opened or new mode), else only brighten.
    property bool fresh: true

    onModeChanged: {
        root.fresh = true;
        freshTimer.restart();
    }
    Component.onCompleted: freshTimer.restart()

    Timer {
        id: freshTimer

        interval: Math.max(1, ThemeService.durationNormal + 8 * ThemeService.staggerDelay)
        onTriggered: root.fresh = false
    }

    // Sizes of the results' text and icons (Settings → Launcher, percent).
    readonly property real textScaling: Math.max(0.5, Math.min(3, (ConfigService.values.launcher?.textScale ?? 100) / 100))
    readonly property real iconScaling: Math.max(0.5, Math.min(3, (ConfigService.values.launcher?.iconScale ?? 100) / 100))
    readonly property int rowHeight: Math.round(Math.max((ThemeService.textSize + ThemeService.textSizeSm) * root.textScaling,
        ThemeService.textSize * 2 * root.iconScaling) + 2 * ThemeService.spacingMd + ThemeService.spacingSm)
    // As a bar panel (launcher.position bottom or left, P5-025): sized by its
    // box from the monitor's size, without its own background (the bar frame
    // draws it). Otherwise it fills the monitor and places the box.
    property bool inPanel: false
    readonly property real areaWidth: root.inPanel ? (root.Window.window?.width ?? 1280) : root.width
    readonly property real areaHeight: root.inPanel ? Math.round((root.Window.window?.height ?? 800) * 0.8) : root.height
    readonly property real topSpace: root.inPanel ? 0 : Math.round(root.height * 0.2)

    implicitWidth: root.inPanel ? box.width : 0
    implicitHeight: root.inPanel ? box.height : 0
    readonly property real previewHeight: Math.round(ThemeService.textSize * 9)
    readonly property var expression: Calc.expression(field.text)
    readonly property var fileQuery: root.expression === null ? FileService.fileQuery(field.text) : null
    readonly property var commandLine: CommandModeService.lineOf(field.text)
    readonly property var clipQuery: ClipboardService.queryOf(field.text)
    readonly property string mode: root.commandLine !== null ? "cmd" : root.expression !== null ? "calc" : root.fileQuery !== null ? "files"
        : root.clipQuery !== null ? "clip" : Logic.windowQuery(field.text) !== null ? "windows" : "apps"
    // Clipboard mode was on at the last text change.
    property bool clipOpen: false
    // Position in CommandModeService.history while browsing it with Up/Down.
    property int historyIndex: -1
    readonly property var calc: root.expression === null ? null : Calc.evaluate(root.expression)
    readonly property string decimal: TranslationService.tr("launcher.calc.decimal")
    // Results kept with Enter in this opening of the launcher, newest first.
    property var history: []

    readonly property var apps: root.mode === "apps" ? ApplicationService.search(field.text) : []
    readonly property var settings: root.mode !== "apps" ? [] : SettingsService.search(field.text, 3).map(s => ({
        kind: "setting", id: `setting:${s.section}:${s.path}`, section: s.section, path: s.path,
        name: s.label, description: s.path === "" ? TranslationService.tr("launcher.settingsSection") : s.sectionTitle, icon: s.icon
    }))
    readonly property var files: root.mode !== "files" ? [] : FileService.results.map(f => ({
        kind: "file", id: f.path, path: f.path, name: f.name, description: f.dir, icon: f.kind === "d" ? "folder" : "file"
    }))
    readonly property var actions: root.mode !== "apps" ? [] : Actions.search(Actions.actions({
        session: SessionService.actions,
        dnd: { available: NotificationService.available, active: DoNotDisturbService.active },
        bluetooth: { available: BluetoothService.available, enabled: BluetoothService.adapter?.enabled ?? false, devices: BluetoothService.devices },
        wifi: { present: NetworkService.wifi !== null, enabled: NetworkService.wifi?.enabled ?? false },
        sinks: AudioService.sinks,
        sources: AudioService.sources,
        clipboard: { available: ClipboardService.available, recorder: ClipboardService.recorder }
    }).map(a => ({
        kind: "action", id: a.id, icon: a.icon,
        name: TranslationService.tr(`launcher.action.${a.key}`, a.params),
        keywords: TranslationService.tr(`launcher.action.${a.key}.keywords`),
        description: TranslationService.tr("launcher.action")
    })), field.text, 4)
    readonly property var clips: root.mode !== "clip" ? [] : ClipboardService.filter(root.clipQuery, [TranslationService.tr("launcher.clip.image")]).map(c => ({
        kind: "clip", id: c.id, icon: c.image ? "image" : "clipboard", image: c.image !== null,
        name: c.image ? TranslationService.tr("launcher.clip.imageName", { format: c.image.format.toUpperCase(), width: c.image.width, height: c.image.height })
            : c.text.replace(/\s+/g, " ").trim(),
        description: c.image ? c.image.size : ""
    }))
    // Windows mode (P5-025): the open windows, searched by title and application.
    readonly property var windowResults: root.mode !== "windows" ? [] : Logic.searchWindows(WindowService.windows, Logic.windowQuery(field.text)).map(w => ({
                kind: "window",
                id: `window:${w.id}`,
                windowId: w.id,
                name: w.title !== "" ? w.title : w.appId,
                description: ApplicationService.applicationName(w.appId) || w.appId,
                iconUrl: ApplicationService.applicationIcon(w.appId),
                icon: ""
            }))
    // Before typing: favourite applications, then the last launched ones.
    readonly property var quickApps: root.mode !== "apps" || field.text !== "" ? []
        : Logic.quickApps(ApplicationService.apps, ConfigService.values.favorites?.apps ?? [], ApplicationService.recent, 10)
    readonly property var results: root.mode === "windows" ? root.windowResults : root.mode === "clip" ? root.clips : root.mode === "files" ? root.files : root.mode === "calc" || root.mode === "cmd" ? []
        : root.apps.slice(0, 3).concat(root.actions, root.settings, root.apps.slice(3))
    readonly property string emptyText: root.mode === "clip" ? TranslationService.tr(ClipboardService.status === "unavailable" ? "launcher.clip.unavailable"
            : ClipboardService.items.length === 0 ? "launcher.clip.empty" : "launcher.clip.none")
        : root.mode !== "files" ? TranslationService.tr("launcher.empty")
        : TranslationService.tr(`launcher.files.${FileService.searchStatus === "ready" ? "none" : FileService.searchStatus}`)

    // Enter in the calculator: the result stays in the field and the history.
    function keepResult() {
        if (root.calc === null || root.calc.error !== "")
            return;
        const result = Calc.format(root.calc.value, root.decimal);
        root.history = [{ expression: root.expression.trim(), result: result }].concat(root.history).slice(0, 5);
        field.text = `c ${result}`;
    }

    // A quick action, through its service. Returns "" or a translation key.
    function runAction(id: string): string {
        const a = Actions.parse(id);
        if (id === "clipboard:open") {
            field.text = "v ";
            return "";
        }
        PanelService.close("launcher");
        if (a.kind === "clipboard")
            return a.target === "clear" ? ClipboardService.requestClear() : SettingsService.apply("clipboard.recording", a.target === "resume");
        if (a.kind === "session")
            return SessionService.request(a.target) ? "" : "launcher.action.failed";
        if (a.kind === "dnd") {
            if (a.target === "on")
                DoNotDisturbService.turnOn();
            else
                DoNotDisturbService.turnOff();
            return "";
        }
        if (a.kind === "bluetooth")
            return BluetoothService.setEnabled(a.target === "on") ? "" : "launcher.action.failed";
        if (a.kind === "bt-connect")
            return BluetoothService.connectDevice(a.target) ? "" : "launcher.action.failed";
        if (a.kind === "bt-disconnect")
            return BluetoothService.disconnectDevice(a.target) ? "" : "launcher.action.failed";
        if (a.kind === "wifi")
            return NetworkService.setWifiEnabled(a.target === "on");
        if (a.kind === "sink" || a.kind === "source")
            return AudioService.setDefault(a.kind, a.target) ? "" : "launcher.action.failed";
        if (a.target === "settings") {
            SettingsService.openSection("", "");
        } else if (a.target === "control") {
            PanelService.open("dashboard", "", "pinned");
            PanelService.showView("control");
        } else if (a.kind === "open") {
            PanelService.open(a.target, "", "pinned");
        }
        return "";
    }

    // Up/Down in command mode: the commands run before.
    function browseHistory(step: int) {
        const list = CommandModeService.history;
        if (list.length === 0)
            return;
        const start = root.historyIndex < 0 ? list.length : root.historyIndex;
        const next = Math.max(0, Math.min(list.length, start + step));
        root.historyIndex = next >= list.length ? -1 : next;
        field.text = `!${next >= list.length ? "" : list[next]}`;
    }

    function launchApp(id: string) {
        const error = ApplicationService.launch(id);
        if (error === "")
            PanelService.close("launcher");
        else
            field.error = TranslationService.tr(error);
    }

    // Switches mode, keeping what was typed (mode buttons, Ctrl+Tab).
    function switchMode(mode: string) {
        field.text = Logic.switchText(field.text, mode);
        field.forceActiveFocus();
    }

    function launch(index: int) {
        if (root.mode === "calc") {
            root.keepResult();
            return;
        }
        if (root.mode === "cmd") {
            const error = CommandModeService.run(root.commandLine);
            root.historyIndex = -1;
            if (error === "" || error.startsWith("launcher.cmd.refused"))
                field.text = "!";
            else
                field.error = TranslationService.tr(error);
            return;
        }
        const app = root.results[index] ?? null;
        if (app === null)
            return;
        if (app.kind === "window") {
            if (WindowService.activate(app.windowId))
                PanelService.close("launcher");
            else
                field.error = TranslationService.tr("launcher.window.missing");
            return;
        }
        if (app.kind === "clip") {
            const error = ClipboardService.copy(app.id);
            if (error === "")
                PanelService.close("launcher");
            else
                field.error = TranslationService.tr(error);
            return;
        }
        if (app.kind === "action") {
            const error = root.runAction(app.id);
            if (error !== "")
                console.warn(log, `quick action ${Actions.parse(app.id).kind} failed: ${error}`);
            return;
        }
        if (app.kind === "file") {
            const error = FileService.open(app.path);
            if (error === "")
                PanelService.close("launcher");
            else
                field.error = TranslationService.tr(error);
            return;
        }
        if (app.kind === "setting") {
            SettingsService.openSection(app.section, app.path);
            PanelService.close("launcher");
            return;
        }
        const error = ApplicationService.launch(app.id);
        if (error === "")
            PanelService.close("launcher");
        else
            field.error = TranslationService.tr(error);
    }

    // Starts with some text already typed (IPC `launcher open <text>`).
    function setText(text: string) {
        field.text = text;
    }

    function move(step: int) {
        if (list.count > 0)
            list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + step));
    }

    Keys.onPressed: event => {
        // Ctrl+Tab and Ctrl+Shift+Tab: the next or previous mode.
        if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) && (event.modifiers & Qt.ControlModifier)) {
            const back = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier);
            root.switchMode(Logic.cycleMode(root.mode, back ? -1 : 1));
            event.accepted = true;
            return;
        }
        // Ctrl+1..9: the quick row's applications.
        if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            const app = root.quickApps[event.key - Qt.Key_1] ?? null;
            if (app !== null) {
                root.launchApp(app.id);
                event.accepted = true;
                return;
            }
        }
        if (root.mode === "cmd") {
            const stop = event.key === Qt.Key_Escape || (event.key === Qt.Key_C && (event.modifiers & Qt.ControlModifier));
            if (stop && CommandModeService.running) {
                CommandModeService.cancel();
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                root.browseHistory(event.key === Qt.Key_Up ? -1 : 1);
                event.accepted = true;
                return;
            }
        }
        if (root.mode === "clip" && event.key === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier)) {
            const item = root.results[list.currentIndex] ?? null;
            if (item !== null) {
                const error = ClipboardService.remove(item.id);
                field.error = error === "" ? "" : TranslationService.tr(error);
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Down)
            root.move(1);
        else if (event.key === Qt.Key_Up)
            root.move(-1);
        else if (event.key === Qt.Key_PageDown)
            root.move(list.rows);
        else if (event.key === Qt.Key_PageUp)
            root.move(-list.rows);
        else
            return;
        event.accepted = true;
    }

    LoggingCategory {
        id: log
        name: "mao.modules.launcher"
        defaultLogLevel: LoggingCategory.Info
    }

    // Opening time, for validation: the first frame with the list.
    Connections {
        id: firstFrame

        target: root.Window.window
        ignoreUnknownSignals: true

        function onFrameSwapped() {
            firstFrame.enabled = false;
            console.debug(log, `first frame, ${list.count} applications`);
        }
    }

    Surface {
        id: box

        x: root.inPanel ? 0 : Math.round((root.width - box.width) / 2)
        y: root.topSpace
        width: Logic.width(root.areaWidth - 2 * ThemeService.spacingXl, ConfigService.values.launcher?.widthPercent)
        height: extras.y + extras.height + (root.mode === "calc" ? calculator.height : root.mode === "cmd" ? commands.height : list.height)
            + (clipPreview.visible ? clipPreview.height + ThemeService.spacingMd : 0) + ThemeService.spacingMd + 2 * box.padding
        translucent: true
        bordered: !root.inPanel
        color: root.inPanel ? "transparent" : Qt.alpha(ThemeService.surface, ThemeService.surfaceOpacity)
        radius: ThemeService.radiusLg
        padding: root.inPanel ? 0 : ThemeService.spacingLg

        Behavior on height {
            NumberAnimation {
                duration: ThemeService.durationNormal
                easing.type: Easing.OutCubic
            }
        }

        // Clicks on the box do not close the launcher.
        MouseArea {
            anchors.fill: parent
            anchors.margins: -box.padding
            acceptedButtons: Qt.AllButtons
        }

        TextField {
            id: field

            width: parent.width
            focus: true
            icon: "search"
            scaling: root.textScaling
            maximumLength: 256
            placeholder: TranslationService.tr("launcher.placeholder")
            onEdited: field.error = ""
            // Only the latest file query is searched; leaving the mode cancels it.
            // Read from the text itself: the fileQuery binding may not be updated yet here.
            onTextChanged: {
                FileService.search(FileService.fileQuery(field.text) ?? "");
                // The history is read when clipboard mode starts, never polled.
                const clip = ClipboardService.queryOf(field.text) !== null;
                if (clip && !root.clipOpen)
                    ClipboardService.refresh();
                root.clipOpen = clip;
            }
            onAccepted: root.launch(list.currentIndex)
        }

        // Mode buttons and, before typing, the quick row (P5-025).
        Column {
            id: extras

            anchors.top: field.bottom
            anchors.topMargin: ThemeService.spacingMd
            width: parent.width
            spacing: ThemeService.spacingMd

            Flow {
                id: modeBar

                width: parent.width
                spacing: ThemeService.spacingSm

                Repeater {
                    model: Logic.MODES

                    ActionButton {
                        required property var modelData

                        emphasized: root.mode === modelData.id
                        text: TranslationService.tr(`launcher.mode.${modelData.id}`)
                        activeFocusOnTab: false
                        onClicked: root.switchMode(modelData.id)
                    }
                }
            }

            Row {
                id: quickRow

                readonly property real cell: Math.round(ThemeService.textSize * 2.6 * root.iconScaling)

                visible: root.quickApps.length > 0
                height: visible ? implicitHeight : 0
                spacing: ThemeService.spacingMd

                Repeater {
                    model: root.quickApps

                    Item {
                        id: quick

                        required property var modelData
                        required property int index

                        width: quickRow.cell + ThemeService.spacingMd
                        height: quickRow.cell + quickLabel.height + ThemeService.spacingSm
                        visible: quick.x + quick.width <= extras.width

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -ThemeService.spacingSm / 2
                            radius: ThemeService.radius
                            color: quickPointer.containsMouse ? ThemeService.surfaceHovered : "transparent"
                        }

                        Image {
                            id: quickImage

                            anchors.horizontalCenter: parent.horizontalCenter
                            width: quickRow.cell
                            height: width
                            source: ApplicationService.iconSource(quick.modelData.icon)
                            sourceSize: Qt.size(width, height)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }

                        Icon {
                            anchors.centerIn: quickImage
                            visible: quickImage.status !== Image.Ready
                            name: "app"
                            size: "lg"
                            scaling: root.iconScaling
                            tone: "muted"
                        }

                        TextLabel {
                            id: quickLabel

                            anchors.top: quickImage.bottom
                            anchors.topMargin: ThemeService.spacingSm
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            size: "sm"
                            tone: "muted"
                            text: quick.modelData.name
                        }

                        MouseArea {
                            id: quickPointer

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.launchApp(quick.modelData.id)
                        }
                    }
                }
            }
        }

        // Command mode.
        CommandView {
            id: commands

            visible: root.mode === "cmd"
            onVisibleChanged: {
                if (commands.visible)
                    commandsFade.restart();
            }

            FadeAnimation {
                id: commandsFade

                target: commands
                property: "opacity"
                from: 0
                to: 1
            }
            anchors.top: extras.bottom
            anchors.topMargin: ThemeService.spacingMd
            width: parent.width
            height: implicitHeight
            maxHeight: root.areaHeight - root.topSpace - extras.y - extras.height - 2 * box.padding - 3 * ThemeService.spacingXl
        }

        // Calculator mode.
        Column {
            id: calculator

            visible: root.mode === "calc"
            onVisibleChanged: {
                if (calculator.visible)
                    calculatorFade.restart();
            }

            FadeAnimation {
                id: calculatorFade

                target: calculator
                property: "opacity"
                from: 0
                to: 1
            }
            anchors.top: extras.bottom
            anchors.topMargin: ThemeService.spacingMd
            width: parent.width
            spacing: ThemeService.spacingSm

            TextLabel {
                width: parent.width
                size: "lg"
                mono: true
                elide: Text.ElideLeft
                tone: root.calc?.error === "empty" ? "muted" : "normal"
                text: root.calc?.error === "empty" ? TranslationService.tr("launcher.calc.hint") : root.expression?.trim() ?? ""
            }

            TextLabel {
                width: parent.width
                size: "xl"
                font.bold: true
                mono: root.calc?.error === ""
                elide: Text.ElideLeft
                visible: root.calc?.error !== "empty"
                color: root.calc?.error === "" ? ThemeService.text : ThemeService.error
                text: root.calc === null ? "" : root.calc.error === "" ? `= ${Calc.format(root.calc.value, root.decimal)}`
                    : TranslationService.tr(`launcher.calc.error.${root.calc.error}`)
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }

            Repeater {
                model: root.history

                TextLabel {
                    id: kept

                    required property var modelData

                    width: calculator.width
                    size: "sm"
                    tone: "muted"
                    mono: true
                    elide: Text.ElideLeft
                    text: `${kept.modelData.expression} = ${kept.modelData.result}`
                }
            }
        }

        ScrollList {
            id: list

            visible: root.mode !== "calc" && root.mode !== "cmd"
            readonly property int rows: Logic.rows(root.results.length, root.rowHeight, root.areaHeight - root.topSpace - extras.y - extras.height - 2 * box.padding - 3 * ThemeService.spacingXl)

            anchors.top: extras.bottom
            anchors.topMargin: ThemeService.spacingMd
            width: parent.width
            height: list.rows * root.rowHeight
            model: root.results
            label: TranslationService.tr("launcher.results")
            emptyText: root.emptyText
            onActivated: index => root.launch(index)
            onCurrentIndexChanged: {
                const item = root.mode === "clip" ? root.results[list.currentIndex] ?? null : null;
                if (item !== null)
                    ClipboardService.preview(item.id);
            }
            // A new result list starts at its best match.
            onCountChanged: list.select()
            onModelChanged: list.select()
            Component.onCompleted: list.select()

            function select() {
                list.currentIndex = list.count > 0 ? 0 : -1;
            }

            delegate: LauncherRow {
                height: root.rowHeight
                textScaling: root.textScaling
                iconScaling: root.iconScaling
                entrance: root.fresh
                onLaunched: root.launch(index)
                onPointed: list.currentIndex = index
            }
        }

        // Clipboard mode: the chosen item, and what the keys do.
        Column {
            id: clipPreview

            visible: root.mode === "clip" && ClipboardService.available
            anchors.top: list.bottom
            anchors.topMargin: ThemeService.spacingMd
            width: parent.width
            spacing: ThemeService.spacingSm

            Rectangle {
                visible: ClipboardService.previewId !== "" && (ClipboardService.previewText !== "" || ClipboardService.previewImage !== "")
                width: parent.width
                height: Math.min(root.previewHeight, (previewImage.visible ? root.previewHeight : previewTextLabel.implicitHeight + 2 * ThemeService.spacingSm))
                radius: ThemeService.radius
                color: ThemeService.surfaceElevated
                clip: true

                TextLabel {
                    id: previewTextLabel

                    visible: ClipboardService.previewImage === ""
                    x: ThemeService.spacingSm
                    y: ThemeService.spacingSm
                    width: parent.width - 2 * ThemeService.spacingSm
                    mono: true
                    size: "sm"
                    wrapMode: Text.WrapAnywhere
                    elide: Text.ElideNone
                    text: ClipboardService.previewText
                }

                Image {
                    id: previewImage

                    visible: ClipboardService.previewImage !== ""
                    anchors.fill: parent
                    anchors.margins: ThemeService.spacingSm
                    source: ClipboardService.previewImage
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }
            }

            TextLabel {
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr(`launcher.clip.keys.${ClipboardService.recorder}`)
            }
        }
    }
}
