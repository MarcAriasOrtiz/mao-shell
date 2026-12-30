pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import "assistantLogic.js" as Logic
import "conversationLogic.js" as Conversations

// The assistant's conversation with a model (COMPONENT_SPECS.md §27, P6-001),
// through scripts/assistant.sh and the chat completions format: DeepSeek, or
// Ollama, LM Studio and others with the same format. Nothing is sent until
// something is asked.
//
//   - settings `assistant`: backend, url and model ("" for the backend's own),
//     thinking (slower, DeepSeek only);
//   - status: "ready", "noKey", "noModel" or "invalidUrl"; local: nothing leaves the machine;
//   - keyState: "unknown" until refresh() or the first question, "set",
//     or "missing"; keyPlace: "keyring" or "file" (without a secret service);
//     keyError: a translation key or "". setKey(text), clearKey(): the key goes
//     straight to assistant.sh and is not kept here;
//   - messages: [{ role ("user", "assistant"), text }]; ask(text)
//     returns "" or a translation key; stop(); clear() starts a new
//     conversation;
//   - conversations: [{ id, title, updated, messages }], the newest first, kept
//     in $XDG_STATE_HOME/mao-shell/assistant/ (only the user can read it)
//     while `assistant.keep` is on; current: the id of the one shown, or "";
//     openConversation(id), removeConversation(id), removeConversations();
//   - phase: "" (idle), "waiting", "thinking" or "writing"; answer: the text
//     so far; error: a translation key or ""; errorDetail: the backend's words;
//   - models: the backend's, after refreshModels(); modelsState: "", "asking",
//     "ok" or a translation key.
//
// Conversations, keys and the backend's words are never logged.
//
// IPC: `qs ipc call assistant snapshot|ask <text>|stop|clear|refresh|models|conversations|open <id>`.
Singleton {
    id: root

    readonly property var backend: Logic.backend(ConfigService.values.assistant)
    readonly property string status: Logic.state(root.backend, d.keyState)
    readonly property bool local: root.backend.local
    readonly property string keyState: d.keyState
    readonly property string keyPlace: d.keyPlace
    readonly property string keyError: d.keyError
    readonly property bool keyBusy: keyRunner.running
    readonly property var messages: d.messages
    readonly property bool busy: chat.running || d.sending
    readonly property string phase: !root.busy ? "" : d.answer.text !== "" ? "writing" : d.answer.thinking ? "thinking" : "waiting"
    readonly property string answer: d.answer.text
    readonly property string error: d.error
    readonly property string errorDetail: d.errorDetail
    readonly property var models: d.models
    readonly property string modelsState: d.modelsState

    readonly property bool keep: ConfigService.values.assistant?.keep ?? true
    readonly property var conversations: d.conversations
    readonly property string current: d.current
    readonly property string directory: `${Quickshell.env("XDG_STATE_HOME") || `${Quickshell.env("HOME")}/.local/state`}/mao-shell/assistant`

    readonly property string script: Quickshell.shellPath("scripts/assistant.sh")

    function ask(text: string): string {
        const question = text.trim();
        if (question === "")
            return "assistant.error.nothing";
        if (question.length > Logic.MAX_QUESTION)
            return "assistant.error.tooLong";
        if (root.busy)
            return "assistant.error.answering";
        if (root.status !== "ready")
            return `assistant.error.${root.status}`;
        d.messages = d.messages.concat([{ role: "user", text: question }]);
        d.remember();
        d.answer = Logic.begin();
        d.error = "";
        d.errorDetail = "";
        d.asked = root.backend;
        chat.command = ["bash", root.script, "chat", root.backend.url];
        chat.input = Logic.request(root.backend, d.messages);
        d.sending = chat.run();
        if (!d.sending)
            d.error = "assistant.error.connection";
        return d.error;
    }

    function stop() {
        chat.cancel();
    }

    function clear() {
        // What is still being written is not wanted either.
        d.discard = root.busy;
        root.stop();
        d.show("", []);
    }

    function openConversation(id: string): bool {
        const found = Conversations.find(d.conversations, id);
        if (found === null)
            return false;
        if (id === d.current)
            return true;
        root.clear();
        d.show(id, found.messages);
        return true;
    }

    function removeConversation(id: string) {
        if (id === d.current)
            root.clear();
        const next = Conversations.without(d.conversations, id);
        if (next !== d.conversations) {
            d.conversations = next;
            d.save();
        }
    }

    function removeConversations() {
        root.clear();
        d.conversations = [];
        d.save();
    }

    // Reads whether there is a key.
    function refresh() {
        d.runKey("key-state", null);
    }

    function setKey(text: string): string {
        const key = text.trim();
        if (!/^[\x21-\x7e]{8,512}$/.test(key))
            return "assistant.error.keyFormat";
        return d.runKey("key-set", `${key}\n`) ? "" : "assistant.error.answering";
    }

    function clearKey(): string {
        return d.runKey("key-clear", null) ? "" : "assistant.error.answering";
    }

    // Asks for the models: also the way to check the address and the key.
    function refreshModels() {
        if (root.backend.url === "") {
            d.modelsState = "assistant.error.invalidUrl";
            return;
        }
        if (root.status === "noKey") {
            d.modelsState = "assistant.error.noKey";
            return;
        }
        lister.asked = root.backend;
        lister.command = ["bash", root.script, "models", root.backend.url];
        if (lister.run())
            d.modelsState = "asking";
    }

    QtObject {
        id: d

        property string keyState: "unknown"
        property string keyPlace: ""
        property string keyError: ""
        property var messages: []
        property string current: ""
        property var conversations: []
        property bool read: false
        // What there is to write once the directory exists, or null.
        property var unsaved: null

        function show(id: string, messages: var) {
            d.current = id;
            d.messages = messages;
            d.answer = Logic.begin();
            d.error = "";
            d.errorDetail = "";
        }

        // Keeps the conversation shown, as it is now.
        function remember() {
            if (!root.keep || !d.read)
                return;
            if (d.current === "")
                d.current = Conversations.newId(Date.now(), Math.random());
            d.conversations = Conversations.put(d.conversations, d.current, d.messages, Date.now());
            d.save();
        }

        function save() {
            d.unsaved = Conversations.serialize(d.conversations);
            if (!directoryMaker.running)
                directoryMaker.run();
        }
        property var answer: Logic.begin()
        property var asked: null
        // From run() until the runner starts (it looks the program up first).
        property bool sending: false
        property bool discard: false
        property string error: ""
        property string errorDetail: ""
        property var models: []
        property string modelsState: ""

        function runKey(action: string, input: var): bool {
            if (root.backend.url === "" || keyRunner.running)
                return false;
            keyRunner.action = action;
            keyRunner.url = root.backend.url;
            keyRunner.command = ["bash", root.script, action, root.backend.url];
            keyRunner.input = input;
            const started = keyRunner.run();
            // The runner has its copy only while it runs.
            keyRunner.input = null;
            return started;
        }
    }

    // Another address has another key and other models.
    readonly property string url: root.backend.url
    onUrlChanged: {
        d.keyState = "unknown";
        d.keyPlace = "";
        d.keyError = "";
        d.models = [];
        d.modelsState = "";
    }

    CommandRunner {
        id: chat

        label: "assistant"
        timeoutMs: 900000
        lines: true
        onRunningChanged: if (running) d.sending = false
        onLine: text => {
            const next = Logic.read(d.answer, text);
            if (next !== d.answer && !d.discard)
                d.answer = next;
        }
        onFinished: result => {
            d.sending = false;
            chat.input = null;
            if (d.discard) {
                d.discard = false;
                return;
            }
            const error = Logic.failure(d.answer, result, d.asked);
            d.errorDetail = Logic.detail(d.answer, error);
            d.error = error === "" ? "" : `assistant.error.${error}`;
            if (error === "key" && root.backend.url === d.asked.url)
                root.refresh();
            // What was written stays, also when it was stopped.
            if (d.answer.text.trim() !== "") {
                d.messages = d.messages.concat([{ role: "assistant", text: d.answer.text }]);
                d.remember();
            }
            d.answer = Logic.begin();
            console.info(log, `${d.asked.id}: ${error || result.outcome}`);
        }
    }

    CommandRunner {
        id: keyRunner

        property string action: ""
        property string url: ""

        label: "assistant key"
        // The secret service may ask for its password.
        timeoutMs: 120000
        onFinished: result => {
            if (keyRunner.url !== root.backend.url) {
                Qt.callLater(root.refresh);
                return;
            }
            const ok = result.outcome === "ok";
            if (keyRunner.action === "key-state") {
                const read = Logic.parseKeyState(ok ? result.stdout : "");
                d.keyState = read.state;
                d.keyPlace = read.place;
                return;
            }
            d.keyError = ok ? "" : "assistant.error.keyStore";
            // What was said of the key before is no longer true.
            d.modelsState = "";
            if (ok && ["assistant.error.key", "assistant.error.noKey"].includes(d.error))
                d.error = "";
            Qt.callLater(root.refresh);
        }
    }

    CommandRunner {
        id: lister

        property var asked: null

        label: "assistant models"
        timeoutMs: 30000
        onFinished: result => {
            if (lister.asked.url !== root.backend.url)
                return;
            const read = Logic.parseModels(result.stdout);
            const error = Logic.failure({ code: read.code, detail: "", finish: "stop", text: "-", done: true }, result, lister.asked);
            d.models = error === "" ? read.models : [];
            d.modelsState = error === "" ? "ok" : `assistant.error.${error}`;
        }
    }

    // Conversations are private: the directory is the user's alone.
    CommandRunner {
        id: directoryMaker

        label: "assistant directory"
        command: ["install", "-d", "-m", "700", root.directory]
        onFinished: result => {
            if (result.outcome !== "ok") {
                console.warn(log, "cannot keep the conversations: no directory");
                return;
            }
            const text = d.unsaved;
            d.unsaved = null;
            if (text !== null)
                file.setText(text);
        }
    }

    FileView {
        id: file

        path: `${root.directory}/conversations.json`
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (d.read)
                return;
            const parsed = Conversations.parse(file.text());
            if (!parsed.ok)
                console.warn(log, "ignoring an invalid conversations file");
            d.conversations = parsed.conversations;
            d.read = true;
        }
        onLoadFailed: err => {
            if (d.read)
                return;
            if (err !== FileViewError.FileNotFound)
                console.warn(log, `cannot read the conversations: ${FileViewError.toString(err)}`);
            d.read = true;
        }
        onSaveFailed: err => console.warn(log, `cannot keep the conversations: ${FileViewError.toString(err)}`)
    }

    IpcHandler {
        target: "assistant"

        function snapshot(): string {
            return JSON.stringify({ status: root.status, backend: root.backend.id, url: root.backend.url, model: root.backend.model, local: root.local,
                keyState: root.keyState, keyPlace: root.keyPlace, keyError: root.keyError, phase: root.phase, messages: root.messages, answer: root.answer, error: root.error, errorDetail: root.errorDetail,
                models: root.models, modelsState: root.modelsState });
        }

        function ask(text: string): string {
            return root.ask(text) || "ok";
        }

        function stop(): string {
            root.stop();
            return "ok";
        }

        function clear(): string {
            root.clear();
            return "ok";
        }

        // Without what was said.
        function conversations(): string {
            return JSON.stringify({ current: root.current, conversations: root.conversations.map(c => ({ id: c.id, title: c.title, updated: c.updated, messages: c.messages.length })) });
        }

        function open(id: string): string {
            return root.openConversation(id) ? "ok" : "unknown";
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }

        function models(): string {
            root.refreshModels();
            return "ok";
        }
    }

    LoggingCategory {
        id: log
        name: "mao.assistant"
        defaultLogLevel: LoggingCategory.Info
    }
}
