.pragma library

// Pure logic of the assistant's connection (P6-001): the backends, the request
// and the answer in the chat completions format, and the errors.

// `url` is where the address starts when the user gives none; `model` likewise
// ("" when it depends on what is installed); `key`: it does not answer without one.
const BACKENDS = {
    deepseek: { url: "https://api.deepseek.com", model: "deepseek-flash", key: true, local: false },
    ollama: { url: "http://localhost:11434/v1", model: "", key: false, local: true },
    lmstudio: { url: "http://localhost:1234/v1", model: "", key: false, local: true },
    custom: { url: "", model: "", key: false, local: false }
};

// What is sent of the conversation: the newest messages.
const MAX_MESSAGES = 40;
const MAX_CHARS = 120000;
const MAX_QUESTION = 20000;
const MAX_DETAIL = 200;

const PROMPT = "You are mao, the assistant of mao-shell, a Linux desktop shell. Answer in the language the user writes in, briefly and plainly. "
    + "For now you can only talk: you cannot see or change anything on this computer. If you are asked to, say so instead of pretending.";

function isLocalHost(host) {
    return /^(localhost|127\.\d+\.\d+\.\d+|\[::1\])$/i.test(host);
}

// "https://host[:port][/path]" without the last "/", or "" when it is not one.
// http only on this machine and the home network. scripts/assistant.sh checks it again.
function cleanUrl(text) {
    const url = String(text ?? "").trim().replace(/\/+$/, "");
    const m = /^(https?):\/\/([A-Za-z0-9.-]+|\[[0-9A-Fa-f:]+\])(:\d{1,5})?(\/[A-Za-z0-9._~\/-]*)?$/.exec(url);
    if (m === null)
        return "";
    const own = isLocalHost(m[2]) || /^(10\.\d+|192\.168|172\.(1[6-9]|2\d|3[01]))\.\d+\.\d+$/.test(m[2]);
    return m[1] === "https" || own ? url : "";
}

// The settings `assistant` -> { id, url, model, needsKey, local, thinking }.
// `local`: nothing leaves the machine.
function backend(settings) {
    const id = BACKENDS[settings?.backend] !== undefined ? settings.backend : "deepseek";
    const base = BACKENDS[id];
    const own = String(settings?.url ?? "").trim();
    const url = own === "" ? base.url : cleanUrl(own);
    const host = /^https?:\/\/(\[[^\]]+\]|[^:\/]+)/.exec(url)?.[1] ?? "";
    return { id: id, url: url, model: String(settings?.model ?? "").trim() || base.model, needsKey: base.key,
        local: isLocalHost(host), thinking: settings?.thinking === true };
}

// Why a backend cannot be asked: "ready", "invalidUrl", "noModel" or
// "noKey". An unread key is not a reason.
function state(target, keyState) {
    if (target.url === "")
        return "invalidUrl";
    if (target.model === "")
        return "noModel";
    if (target.needsKey && keyState === "missing")
        return "noKey";
    return "ready";
}

// The newest messages [{ role, text }] that fit, starting with the user's.
function recent(messages) {
    const out = [];
    let chars = 0;
    for (let i = messages.length - 1; i >= 0 && out.length < MAX_MESSAGES; i--) {
        chars += messages[i].text.length;
        if (out.length > 0 && chars > MAX_CHARS)
            break;
        out.unshift(messages[i]);
    }
    while (out.length > 1 && out[0].role !== "user")
        out.shift();
    return out;
}

function request(target, messages) {
    const body = {
        model: target.model,
        stream: true,
        messages: [{ role: "system", content: PROMPT }].concat(recent(messages).filter(m => m.text !== "").map(m => ({ role: m.role, content: m.text })))
    };
    // DeepSeek thinks unless it is told not to; others may refuse the field.
    if (target.id === "deepseek")
        body.thinking = { type: target.thinking ? "enabled" : "disabled" };
    return JSON.stringify(body);
}

function begin() {
    return { text: "", thinking: false, finish: "", done: false, code: 0, detail: "", other: "" };
}

function plain(text) {
    // eslint-disable-next-line no-control-regex
    return String(text ?? "").replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/ +/g, " ").trim().slice(0, MAX_DETAIL);
}

// The message of an error body: { error: { message } }, { error: "..." } or { message }.
function errorText(body) {
    const e = body?.error;
    const text = typeof e === "string" ? e : typeof e?.message === "string" ? e.message : typeof body?.message === "string" ? body.message : "";
    return plain(text);
}

// The answer after one more line of what assistant.sh writes. A new object, or
// the same one when the line says nothing.
function read(answer, line) {
    const text = String(line ?? "").replace(/\r$/, "");
    const status = /^status\t(\d{3})$/.exec(text);
    if (status !== null)
        return Object.assign({}, answer, { code: Number(status[1]) });
    if (!text.startsWith("data:")) {
        // An error comes as a plain body; ":" starts a comment of the stream.
        if (text === "" || /^(:|event:|id:|retry:)/.test(text) || answer.other.length > 4000)
            return answer;
        return Object.assign({}, answer, { other: answer.other + text.slice(0, 4000) + "\n" });
    }
    const data = text.slice(5).trim();
    if (data === "[DONE]")
        return Object.assign({}, answer, { done: true });
    let chunk;
    try {
        chunk = JSON.parse(data);
    } catch (e) {
        return answer;
    }
    if (chunk?.error)
        return Object.assign({}, answer, { detail: errorText(chunk) || "error" });
    const choice = Array.isArray(chunk?.choices) ? chunk.choices[0] : undefined;
    if (!choice)
        return answer;
    const next = Object.assign({}, answer);
    if (typeof choice.delta?.content === "string" && choice.delta.content !== "")
        next.text += choice.delta.content;
    // Ollama names it `reasoning`. It is not kept: only that it is thinking.
    next.thinking = next.text === "" && (answer.thinking || !!(choice.delta?.reasoning_content || choice.delta?.reasoning));
    if (typeof choice.finish_reason === "string")
        next.finish = choice.finish_reason;
    return next;
}

// curl's exit codes: 5, 6 no name, 7 refused, 28 time out, 35... TLS.
function transportError(exitCode, target) {
    if (exitCode === 7 && target.local)
        return "notRunning";
    return exitCode === 28 ? "timeout" : [5, 6, 7].includes(exitCode) ? "offline" : "connection";
}

// How a finished run went: "" when well, "cut" (the answer was too long) or the
// error, for assistant.error.<error>. result: that of CommandRunner.
function failure(answer, result, target) {
    if (result.outcome === "cancelled")
        return "";
    if (result.outcome === "timeout")
        return "timeout";
    if (result.outcome !== "ok")
        return answer.code >= 200 && answer.code < 300 ? "interrupted" : transportError(result.exitCode, target);
    if (answer.code === 401 || answer.code === 403)
        return "key";
    if (answer.code === 402)
        return "credit";
    if (answer.code === 404)
        return "notFound";
    if (answer.code === 429)
        return "busy";
    if (answer.code >= 500)
        return "server";
    if (answer.code < 200 || answer.code >= 300)
        return "refused";
    if (answer.detail !== "" || ["insufficient_system_resource", "aborted"].includes(answer.finish))
        return "server";
    if (answer.finish === "content_filter")
        return "filtered";
    if (answer.finish === "length")
        return "cut";
    if (!answer.done && answer.finish === "")
        return "interrupted";
    return answer.text.trim() === "" ? "empty" : "";
}

// What the backend says about an error, only when it helps (a wrong key's
// message may repeat a part of it).
function detail(answer, error) {
    if (!["notFound", "refused", "server"].includes(error))
        return "";
    if (answer.detail !== "")
        return answer.detail;
    try {
        return errorText(JSON.parse(answer.other));
    } catch (e) {
        return "";
    }
}

// The output of `key-state` -> { state: "set", "missing" or "unknown", place:
// "keyring" or "file" }.
function parseKeyState(output) {
    const m = /^(set|missing) (keyring|file)$/.exec(String(output ?? "").trim());
    return m === null ? { state: "unknown", place: "" } : { state: m[1], place: m[2] };
}

// The output of `models` -> { code, models: [id] }.
function parseModels(output) {
    const text = String(output ?? "");
    const code = Number(/(?:^|\n)status\t(\d{3})\s*$/.exec(text)?.[1] ?? 0);
    try {
        const data = JSON.parse(text.replace(/\n?status\t\d{3}\s*$/, "")).data;
        return { code: code, models: Array.isArray(data) ? data.map(m => m?.id).filter(id => typeof id === "string" && id !== "" && id.length <= 200).slice(0, 200).sort() : [] };
    } catch (e) {
        return { code: code, models: [] };
    }
}
