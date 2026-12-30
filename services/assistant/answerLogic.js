.pragma library

// Pure logic to show an answer (P6-002): its text and code blocks, and
// Markdown that can only write. The model's words are not trusted: pictures
// (which would be fetched from the network) become links and HTML is shown as
// written.

// [{ kind: "text" or "code", text, lang }]. A block still being written has
// no end yet.
function blocks(answer) {
    const out = [];
    let text = [];
    let code = null;
    let fence = "";
    const flush = () => {
        const t = text.join("\n").replace(/^\n+|\s+$/g, "");
        if (t !== "")
            out.push({ kind: "text", text: t, lang: "" });
        text = [];
    };
    for (const line of String(answer ?? "").split("\n")) {
        const mark = /^ {0,3}(`{3,}|~{3,})\s*([^\s`]*)[^`]*$/.exec(line);
        if (code === null && mark !== null) {
            flush();
            fence = mark[1];
            code = { kind: "code", text: [], lang: mark[2].slice(0, 20) };
        } else if (code !== null && mark !== null && mark[2] === "" && mark[1][0] === fence[0] && mark[1].length >= fence.length) {
            out.push({ kind: "code", text: code.text.join("\n"), lang: code.lang });
            code = null;
        } else if (code !== null) {
            code.text.push(line);
        } else {
            text.push(line);
        }
    }
    if (code !== null)
        out.push({ kind: "code", text: code.text.join("\n"), lang: code.lang });
    flush();
    return out;
}

// Outside `code`: no HTML and no pictures.
function safeMarkdown(text) {
    return String(text ?? "").split(/(`+[^`]*`+)/).map((part, i) => i % 2 === 1 ? part
        : part.replace(/</g, "&lt;").replace(/!(?=\[)/g, "")).join("");
}

// Qt gives Markdown links its own blue and no way to change it: the HTML it
// makes (TextEdit.getFormattedText, already without the model's) with the
// links and the code in `colour` ("#rrggbb"), and in the font of who shows it.
function recoloured(html, colour) {
    // A piece between these marks loses its first and last lists.
    return String(html ?? "").replace(/<!--(Start|End)Fragment-->/g, "").replace(/color:#0000ff/g, `color:${colour}`)
        .replace(/font-family:'([^']*)';/g, (all, family) => family === "monospace" ? `color:${colour};` : "");
}

// Only web pages open.
function isWebLink(url) {
    return /^https?:\/\/[^\s\x00-\x1f"'<>\\]+$/i.test(String(url ?? ""));
}
