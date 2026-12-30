.pragma library

// Pure logic of the kept conversations (P6-002). The file is
// { version: 1, conversations: [{ id, title, updated, messages: [{ role, text }] }] },
// the newest first; `updated` in ms.

const VERSION = 1;
const MAX_CONVERSATIONS = 50;
const MAX_MESSAGES = 400;
const MAX_TITLE = 60;

// The first line of the first question.
function title(messages) {
    const first = messages.find(m => m.role === "user")?.text ?? "";
    const line = first.trim().split("\n")[0].replace(/\s+/g, " ").trim();
    return line.length > MAX_TITLE ? `${line.slice(0, MAX_TITLE - 1).trim()}…` : line;
}

function cleanMessages(list) {
    return (Array.isArray(list) ? list : [])
        .filter(m => ["user", "assistant"].includes(m?.role) && typeof m.text === "string" && m.text !== "")
        .map(m => ({ role: m.role, text: m.text }))
        .slice(-MAX_MESSAGES);
}

// The text of the file -> { ok, conversations }. What is not valid is left out.
function parse(text) {
    let data;
    try {
        data = JSON.parse(text);
    } catch (e) {
        return { ok: false, conversations: [] };
    }
    if (data?.version !== VERSION || !Array.isArray(data.conversations))
        return { ok: false, conversations: [] };
    const seen = {};
    const out = [];
    for (const c of data.conversations) {
        const messages = cleanMessages(c?.messages);
        if (typeof c?.id !== "string" || !/^[a-z0-9-]{1,40}$/.test(c.id) || seen[c.id] || !Number.isFinite(c.updated) || messages.length === 0)
            continue;
        seen[c.id] = true;
        out.push({ id: c.id, title: title(messages), updated: c.updated, messages: messages });
    }
    return { ok: true, conversations: sorted(out) };
}

function sorted(list) {
    return list.slice().sort((a, b) => b.updated - a.updated).slice(0, MAX_CONVERSATIONS);
}

function serialize(list) {
    return JSON.stringify({ version: VERSION, conversations: list });
}

// The list with this conversation as it is now, first.
function put(list, id, messages, now) {
    const kept = cleanMessages(messages);
    if (kept.length === 0)
        return list;
    return sorted([{ id: id, title: title(kept), updated: now, messages: kept }].concat(list.filter(c => c.id !== id)));
}

function without(list, id) {
    return list.some(c => c.id === id) ? list.filter(c => c.id !== id) : list;
}

function find(list, id) {
    return list.find(c => c.id === id) ?? null;
}

// Letters and digits, new for each conversation.
function newId(now, random) {
    return `${Math.floor(now).toString(36)}-${Math.floor(random * 1e9).toString(36)}`;
}

// How long ago: { kind: "now", "minutes", "hours", "yesterday", "days" or
// "date", n }.
function age(updated, now) {
    const minutes = Math.floor((now - updated) / 60000);
    if (minutes < 1)
        return { kind: "now", n: 0 };
    if (minutes < 60)
        return { kind: "minutes", n: minutes };
    const day = t => {
        const d = new Date(t);
        return Math.round(new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime() / 86400000);
    };
    const days = day(now) - day(updated);
    if (days <= 0)
        return { kind: "hours", n: Math.floor(minutes / 60) };
    return days === 1 ? { kind: "yesterday", n: 1 } : days < 7 ? { kind: "days", n: days } : { kind: "date", n: days };
}
