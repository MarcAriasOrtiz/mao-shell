.pragma library

// Pure logic for CommandRunner (DESIGN_PATTERNS.md §9): command validation,
// result classification, bounded log excerpts and polling backoff.

const MAX_ARGS = 64;
const MAX_ARG_LENGTH = 4096;
const EXCERPT_LENGTH = 300;

// Qt's QProcess::ExitStatus: 0 normal exit, 1 crash (including a signal).
const NORMAL_EXIT = 0;

// Returns "" when `command` is a safe argument array, or the reason it is not.
// The program is a bare name looked up in PATH, or an absolute path. Commands
// are never run through a shell string, so arguments need no quoting.
function validateCommand(command) {
    if (!Array.isArray(command) || command.length === 0)
        return "command must be a non-empty array";
    if (command.length > MAX_ARGS)
        return `command has more than ${MAX_ARGS} arguments`;
    for (let i = 0; i < command.length; i++) {
        const arg = command[i];
        if (typeof arg !== "string")
            return `argument ${i} is not a string`;
        if (arg.length > MAX_ARG_LENGTH)
            return `argument ${i} is longer than ${MAX_ARG_LENGTH} characters`;
        if (arg.indexOf("\0") !== -1)
            return `argument ${i} contains a NUL character`;
    }
    const program = command[0];
    if (program === "" || /\s/.test(program))
        return "program name is empty or contains whitespace";
    if (program.indexOf("/") !== -1 && (!program.startsWith("/") || program.split("/").includes("..")))
        return "program must be a bare name or an absolute path";
    return "";
}

// Classifies a finished run:
//   "ok"        - exited normally with status 0;
//   "failed"    - exited with another status, or crashed;
//   "timeout"   - stopped by the runner's timeout;
//   "cancelled" - stopped by cancel().
function outcome(run) {
    if (run.timedOut)
        return "timeout";
    if (run.cancelled)
        return "cancelled";
    return run.exitStatus === NORMAL_EXIT && run.exitCode === 0 ? "ok" : "failed";
}

// One trimmed line of at most `max` characters, for logs. Output of external
// commands can be long or contain private data, so only an excerpt is logged.
function excerpt(text, max) {
    const limit = max > 0 ? max : EXCERPT_LENGTH;
    const line = String(text ?? "").trim().replace(/\s*\n\s*/g, " | ");
    return line.length > limit ? `${line.slice(0, limit - 1)}…` : line;
}

// Keeps at most `max` characters of command output; reports truncation.
function bounded(text, max) {
    const value = String(text ?? "");
    return value.length > max ? { text: value.slice(0, max), truncated: true } : { text: value, truncated: false };
}

// Polling delay after `failures` consecutive failures: the interval doubles
// with each failure, capped at `maxMs`. No failures gives the base interval.
function nextDelay(baseMs, failures, maxMs) {
    const n = Math.max(0, Math.min(Math.floor(failures) || 0, 30));
    return Math.min(baseMs * Math.pow(2, n), Math.max(baseMs, maxMs));
}

// A configured interval clamped to [min, max]; invalid values give `fallback`.
function clampInterval(value, min, max, fallback) {
    if (typeof value !== "number" || !isFinite(value))
        return fallback;
    return Math.min(Math.max(Math.round(value), min), max);
}
