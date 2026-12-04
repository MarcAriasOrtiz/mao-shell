.pragma library

// The launcher's command mode (COMPONENT_SPECS.md §19.5): reading a command
// line and checking it against the allow-list. Pure, so it can be unit
// tested. Nothing here runs anything.
//
// Allow-list agreed with the user (2026-12-05): system information and
// network information, read only. Each command lists the options it accepts;
// anything else is refused with a reason. Commands run without a shell, get
// no input and stop after TIMEOUT_MS.

const TIMEOUT_MS = 15000;
const MAX_LINE = 512;
const MAX_ARGS = 16;
const MAX_ARG = 128;
const MAX_OUTPUT = 65536;

// A command's rules:
//   flags   - options taken alone; short ones can be grouped ("-hT") when
//             every letter is one of them;
//   values  - options followed by a value: { option: RegExp for the value };
//             "--name=value" works too;
//   prefixes - options of the form "--name=" with any safe value;
//   positionals - RegExp each positional argument must match, or null (none);
//   maxPositionals - how many.
const SAFE = /^[A-Za-z0-9_.,:/@%+=-]+$/;
const COMMANDS = {
    uptime: { flags: ["-p", "--pretty", "-s", "--since"], positionals: null },
    date: {
        flags: ["-u", "--utc", "--universal", "-R", "--rfc-email", "-I", "-Idate", "-Ihours", "-Iminutes", "-Iseconds", "-Ins", "--iso-8601"],
        values: { "-d": /^[A-Za-z0-9 _.,:+-]{1,64}$/, "--date": /^[A-Za-z0-9 _.,:+-]{1,64}$/ },
        prefixes: ["--iso-8601=", "--rfc-3339="],
        positionals: /^\+[^\u0000-\u001f]{0,64}$/, maxPositionals: 1
    },
    cal: { flags: ["-1", "-3", "-y", "-Y", "-m", "-s", "-j", "-w", "--monday", "--sunday", "--julian", "--week", "--year", "--twelve"], positionals: /^\d{1,4}$/, maxPositionals: 2 },
    df: {
        flags: ["-h", "-H", "-T", "-i", "-a", "-l", "-P", "-k", "-m", "--total", "--human-readable", "--si", "--print-type", "--inodes", "--local", "--all", "--portability"],
        values: { "-t": /^[a-z0-9]{1,16}$/, "-x": /^[a-z0-9]{1,16}$/, "--type": /^[a-z0-9]{1,16}$/, "--exclude-type": /^[a-z0-9]{1,16}$/ },
        positionals: /^[^\u0000-\u001f-][^\u0000-\u001f]*$/, maxPositionals: 4
    },
    free: { flags: ["-h", "-b", "-k", "-m", "-g", "--kilo", "--mega", "--giga", "--human", "--si", "-w", "--wide", "-t", "--total", "-l", "--lohi", "-v", "--committed"], positionals: null },
    lsblk: {
        flags: ["-a", "-b", "-d", "-f", "-l", "-m", "-p", "-J", "-P", "-r", "-t", "-S", "-z", "--all", "--bytes", "--nodeps", "--fs", "--list", "--perms", "--paths", "--json", "--pairs", "--raw", "--topology", "--scsi"],
        values: { "-o": /^[A-Za-z0-9_,+:-]{1,128}$/, "--output": /^[A-Za-z0-9_,+:-]{1,128}$/ },
        positionals: /^\/dev\/[A-Za-z0-9_/-]{1,64}$/, maxPositionals: 4
    },
    uname: { flags: ["-a", "-s", "-n", "-r", "-v", "-m", "-p", "-i", "-o", "--all", "--kernel-name", "--nodename", "--kernel-release", "--kernel-version", "--machine", "--processor", "--hardware-platform", "--operating-system"], positionals: null },
    whoami: { flags: [], positionals: null },
    sensors: { flags: ["-f", "-A", "-u", "-j", "--fahrenheit", "--no-adapter"], positionals: /^[a-z0-9_*-]{1,64}$/, maxPositionals: 4 },
    "nvidia-smi": { flags: ["-L", "--list-gpus", "-q", "--query"], values: { "-i": /^\d{1,2}$/, "--id": /^\d{1,2}$/, "-d": /^[A-Z_,]{1,64}$/ }, prefixes: ["--query-gpu=", "--format="], positionals: null },
    fastfetch: { flags: [], positionals: null },
    ip: { special: "ip" },
    ping: { special: "ping" }
};

// Programs that wait for the keyboard or redraw the screen.
const INTERACTIVE = ["top", "htop", "btop", "vim", "vi", "nvim", "nano", "less", "more", "man", "watch", "ssh", "sudo", "su", "bash", "sh", "zsh", "fish", "python", "python3", "mc", "nmtui"];

const IP_OPTIONS = ["-4", "-6", "-br", "-brief", "-c", "-color", "-j", "-json", "-p", "-pretty", "-s", "-stats", "-d", "-details", "-o", "-oneline"];
const IP_OBJECTS = { address: "address", addr: "address", a: "address", link: "link", l: "link", route: "route", r: "route", ro: "route", neigh: "neigh", neighbor: "neigh", neighbour: "neigh", n: "neigh" };
const IP_VERBS = ["show", "list", "ls", "lst"];
// Words that change something, refused even where a name could go.
const IP_CHANGES = ["add", "del", "delete", "change", "replace", "set", "flush", "append", "prepend", "restore", "save", "monitor", "exec", "netns", "batch", "update", "dev-add"];

function names() {
    return Object.keys(COMMANDS).sort();
}

// The command part of a launcher query ("!uptime -p" or "! uptime -p"), or
// null when the query is not in command mode.
function line(query) {
    const text = String(query ?? "");
    return text.startsWith("!") ? text.slice(1).trim() : null;
}

// Splits a command line into words: spaces separate them; "..." and '...'
// keep spaces inside one word. Returns { words, error }: error "" or
// "quote", "tooLong", "control", "tooMany". Nothing is expanded: $, *, ~,
// ; and | are plain characters.
function tokenize(text) {
    const source = String(text ?? "");
    if (source.length > MAX_LINE)
        return { words: [], error: "tooLong" };
    // eslint-disable-next-line no-control-regex
    if (/[\u0000-\u0008\u000a-\u001f\u007f]/.test(source))
        return { words: [], error: "control" };
    const words = [];
    let word = null, quote = "";
    for (const c of source) {
        if (quote !== "") {
            if (c === quote)
                quote = "";
            else
                word += c;
        } else if (c === "\"" || c === "'") {
            quote = c;
            word = word ?? "";
        } else if (c === " " || c === "\t") {
            if (word !== null)
                words.push(word);
            word = null;
        } else {
            word = (word ?? "") + c;
        }
    }
    if (quote !== "")
        return { words: [], error: "quote" };
    if (word !== null)
        words.push(word);
    if (words.length > MAX_ARGS + 1 || words.some(w => w.length > MAX_ARG))
        return { words: [], error: "tooMany" };
    return { words: words, error: "" };
}

// Checks words against the allow-list. Returns { argv, error, detail }:
// argv is what runs (ping gets "-c 4" when no count is given); error is ""
// or a reason key (launcher.cmd.refused.<error>) with `detail` the word it
// is about.
function check(words) {
    const refuse = (error, detail) => ({ argv: [], error: error, detail: detail ?? "" });
    if (!Array.isArray(words) || words.length === 0)
        return refuse("empty");
    const program = words[0];
    const rules = Object.prototype.hasOwnProperty.call(COMMANDS, program) ? COMMANDS[program] : null;
    if (rules === null)
        return refuse(INTERACTIVE.includes(program) ? "interactive" : "notAllowed", program);
    const args = words.slice(1);
    if (rules.special === "ip")
        return checkIp(args, refuse);
    if (rules.special === "ping")
        return checkPing(args, refuse);
    let positionals = 0;
    for (let i = 0; i < args.length; i++) {
        const a = args[i];
        if (a.startsWith("-") && a !== "-") {
            if (rules.flags.includes(a))
                continue;
            const eq = a.indexOf("=");
            if (eq > 0 && rules.values?.[a.slice(0, eq)]) {
                if (!rules.values[a.slice(0, eq)].test(a.slice(eq + 1)))
                    return refuse("value", a);
                continue;
            }
            if (rules.prefixes?.some(p => a.startsWith(p) && SAFE.test(a.slice(p.length)) && a.length > p.length))
                continue;
            if (rules.values?.[a]) {
                const v = args[i + 1];
                if (v === undefined || !rules.values[a].test(v))
                    return refuse("value", a);
                i++;
                continue;
            }
            // Grouped short options: "-hT".
            if (/^-[A-Za-z]{2,}$/.test(a) && Array.from(a.slice(1)).every(c => rules.flags.includes(`-${c}`)))
                continue;
            return refuse("option", a);
        }
        if (rules.positionals === null || !rules.positionals.test(a) || ++positionals > (rules.maxPositionals ?? 0))
            return refuse("argument", a);
    }
    return { argv: [program].concat(args), error: "", detail: "" };
}

function checkIp(args, refuse) {
    let i = 0;
    while (i < args.length && args[i].startsWith("-")) {
        if (!IP_OPTIONS.includes(args[i]))
            return refuse("option", args[i]);
        i++;
    }
    const object = IP_OBJECTS[args[i]];
    if (object === undefined)
        return refuse(args[i] === undefined ? "ipObject" : "argument", args[i] ?? "");
    i++;
    if (i < args.length && IP_VERBS.includes(args[i]))
        i++;
    else if (object === "route" && args[i] === "get")
        i++;
    for (; i < args.length; i++) {
        if (IP_CHANGES.includes(args[i]) || !/^[A-Za-z0-9_.:/@%-]+$/.test(args[i]) || args[i].startsWith("-"))
            return refuse("argument", args[i]);
    }
    return { argv: ["ip"].concat(args), error: "", detail: "" };
}

function checkPing(args, refuse) {
    const out = [];
    let host = "", count = false;
    for (let i = 0; i < args.length; i++) {
        const a = args[i];
        if (a === "-4" || a === "-6" || a === "-n" || a === "-q") {
            out.push(a);
        } else if (a === "-c" || a === "-W" || a === "-i") {
            const v = args[i + 1] ?? "";
            const n = Number(v);
            const ok = a === "-c" ? /^\d$/.test(v) && n >= 1 && n <= 5
                : a === "-W" ? /^\d$/.test(v) && n >= 1 && n <= 5
                : /^\d(\.\d{1,2})?$/.test(v) && n >= 0.2 && n <= 2;
            if (!ok)
                return refuse("value", a);
            count = count || a === "-c";
            out.push(a, v);
            i++;
        } else if (!a.startsWith("-") && host === "" && /^[A-Za-z0-9.:%-]{1,253}$/.test(a)) {
            host = a;
        } else {
            return refuse(a.startsWith("-") ? "option" : "argument", a);
        }
    }
    if (host === "")
        return refuse("pingHost");
    return { argv: ["ping"].concat(count ? [] : ["-c", "4"], out, [host]), error: "", detail: "" };
}

// Removes terminal escape sequences (colours, cursor moves) and other control
// characters but tabs and newlines, so output is shown as plain text.
function plain(text) {
    // eslint-disable-next-line no-control-regex
    return String(text ?? "").replace(/\u001b\[[0-9;?]*[ -/]*[@-~]/g, "").replace(/\u001b\][^\u0007\u001b]*(\u0007|\u001b\\)/g, "")
        // eslint-disable-next-line no-control-regex
        .replace(/\r\n/g, "\n").replace(/[\u0000-\u0008\u000b-\u001f\u007f]/g, "");
}
