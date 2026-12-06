.pragma library

// Reads bluetoothctl's output while it pairs a device. Pure.
//
// Events: { type: "ready" } (its agent is registered),
// { type: "prompt", prompt: { kind, code } or null } and
// { type: "end", reason } (of the pairing) and { type: "connected", reason } (of
// the connection that follows). Prompt kinds:
//   "confirm"      compare `code` with the one on the device, yes or no;
//   "authorize"    allow the pairing, yes or no;
//   "service"      allow the device to use a service, yes or no;
//   "passkey"      type the number the device shows;
//   "pin"          type the device's PIN;
//   "show"         type `code` on the device (nothing to answer here).
// Reasons: "" (paired), "auth", "rejected", "canceled", "timeout",
// "unreachable" or "failed".

const MAX_REST = 4096;

// The last piece has no line end yet: only a complete prompt counts there.
const PROMPTS = [
    [/^\[agent\] Confirm passkey (\d{1,6}) \(yes\/no\): ?$/, "confirm"],
    [/^\[agent\] Accept pairing \(yes\/no\): ?$/, "authorize"],
    [/^\[agent\] Authorize service .* \(yes\/no\): ?$/, "service"],
    [/^\[agent\] Enter passkey \(number in 0-999999\): ?$/, "passkey"],
    [/^\[agent\] Enter PIN code: ?$/, "pin"]
];

const REASONS = {
    AuthenticationFailed: "auth",
    AuthenticationRejected: "rejected",
    AuthenticationCanceled: "canceled",
    AuthenticationTimeout: "timeout",
    ConnectionAttemptFailed: "unreachable"
};

function clean(text) {
    return text.replace(/\x1b\[[0-9;]*[A-Za-z]/g, "");
}

function prompt(text) {
    for (const [pattern, kind] of PROMPTS) {
        const match = pattern.exec(text);
        if (match)
            return { type: "prompt", prompt: { kind: kind, code: match[1] ?? "" } };
    }
    return null;
}

function line(text) {
    if (text === "Agent registered")
        return { type: "ready" };
    if (text === "Pairing successful")
        return { type: "end", reason: "" };
    if (text === "Connection successful")
        return { type: "connected", reason: "" };
    if (text.startsWith("Failed to connect:"))
        return { type: "connected", reason: "unreachable" };
    const shown = /^\[agent\] (?:Passkey|PIN code): ([0-9A-Za-z]{1,16})$/.exec(text);
    if (shown)
        return { type: "prompt", prompt: { kind: "show", code: shown[1] } };
    if (text === "Request canceled")
        return { type: "prompt", prompt: null };
    const failed = /^Failed to pair(?:: org\.bluez\.Error\.(\w+))?/.exec(text);
    if (failed)
        return { type: "end", reason: REASONS[failed[1]] ?? "failed" };
    if (text === "Failed to register agent" || text.startsWith("Failed to register agent:") || /^Device [0-9A-F:]{17} not available$/i.test(text))
        return { type: "end", reason: "failed" };
    return null;
}

// text: what was left over plus the new output. Returns { events, rest }.
function parse(text) {
    const pieces = text.split(/[\r\n]/);
    let rest = pieces.pop();
    const events = [];
    for (const piece of pieces) {
        const event = line(clean(piece).trim());
        if (event)
            events.push(event);
    }
    const last = prompt(clean(rest));
    if (last) {
        events.push(last);
        rest = "";
    }
    return { events: events, rest: rest.slice(-MAX_REST) };
}

// The text to send for an answer, or null when it is not valid for the prompt.
// Letters and digits only: it is one line typed into bluetoothctl.
function reply(prompt, answer) {
    const kind = prompt?.kind ?? "";
    const text = String(answer ?? "").trim();
    if (["confirm", "authorize", "service"].includes(kind))
        return text === "yes" || text === "no" ? text : null;
    if (kind === "passkey")
        return /^\d{1,6}$/.test(text) ? text : null;
    if (kind === "pin")
        return /^[0-9A-Za-z]{1,16}$/.test(text) ? text : null;
    return null;
}
