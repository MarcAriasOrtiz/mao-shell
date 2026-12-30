import QtQuick
import QtTest
import "../../../services/assistant/assistantLogic.js" as Logic

TestCase {
    name: "assistantLogic"

    function readAll(lines) {
        return lines.reduce((a, l) => Logic.read(a, l), Logic.begin());
    }

    function chunk(delta, finish) {
        return "data: " + JSON.stringify({ choices: [{ index: 0, delta: delta, finish_reason: finish ?? null }] });
    }

    function test_cleanUrl() {
        compare(Logic.cleanUrl(" https://api.deepseek.com/ "), "https://api.deepseek.com");
        compare(Logic.cleanUrl("http://localhost:11434/v1"), "http://localhost:11434/v1");
        compare(Logic.cleanUrl("http://[::1]:1234/v1"), "http://[::1]:1234/v1");
        compare(Logic.cleanUrl("http://192.168.1.20:1234/v1"), "http://192.168.1.20:1234/v1");
        for (const bad of ["", "api.deepseek.com", "http://api.deepseek.com", "http://192.168.1.20.evil.com", "http://localhost.evil.com", "http://127.0.0.1.evil.com",
            "https://user:pass@host", "https://localhost@evil.com", "file:///etc/passwd", "https://a.b/?q=1", "https://a.b/ -o x", "https://a.b/\"x"])
            compare(Logic.cleanUrl(bad), "", bad);
    }

    function test_backend() {
        const def = Logic.backend(undefined);
        compare([def.id, def.url, def.model, def.needsKey, def.local], ["deepseek", "https://api.deepseek.com", "deepseek-flash", true, false]);
        const own = Logic.backend({ backend: "ollama", url: "", model: " qwen " });
        compare([own.url, own.model, own.needsKey, own.local], ["http://localhost:11434/v1", "qwen", false, true]);
        // Not local because of its name: because of where it is.
        compare(Logic.backend({ backend: "ollama", url: "http://192.168.1.5:11434/v1" }).local, false);
        compare(Logic.state(def, "unknown"), "ready");
        compare(Logic.state(def, "missing"), "noKey");
        compare(Logic.parseKeyState("set file\n"), { state: "set", place: "file" });
        compare(Logic.parseKeyState("sk-123"), { state: "unknown", place: "" });
        compare(Logic.state(own, "missing"), "ready");
        compare(Logic.state(Logic.backend({ backend: "ollama" }), "missing"), "noModel");
        compare(Logic.state(Logic.backend({ backend: "custom" }), "missing"), "invalidUrl");
        compare(Logic.state(Logic.backend({ url: "http://evil.com" }), "set"), "invalidUrl");
    }

    function test_request() {
        const messages = [{ role: "user", text: "hola" }, { role: "assistant", text: "qué tal" }, { role: "user", text: "bien" }];
        const body = JSON.parse(Logic.request(Logic.backend({}), messages));
        compare(body.model, "deepseek-flash");
        compare(body.stream, true);
        compare(body.thinking.type, "disabled");
        compare(body.messages.map(m => m.role), ["system", "user", "assistant", "user"]);
        compare(JSON.parse(Logic.request(Logic.backend({ thinking: true }), messages)).thinking.type, "enabled");
        compare(JSON.parse(Logic.request(Logic.backend({ backend: "ollama", model: "x" }), messages)).thinking, undefined);
        const many = [];
        for (let i = 0; i < 101; i++)
            many.push({ role: i % 2 ? "assistant" : "user", text: String(i) });
        const kept = Logic.recent(many);
        verify(kept.length <= Logic.MAX_MESSAGES);
        compare(kept[0].role, "user");
        compare(kept[kept.length - 1].text, "100");
        // The question goes even if it is long; what was before it does not.
        compare(Logic.recent([{ role: "user", text: "a" }, { role: "user", text: "b".repeat(Logic.MAX_CHARS) }]).length, 1);
    }

    function test_read() {
        const a = readAll([chunk({ role: "assistant", content: "" }), ": keep-alive", "", chunk({ content: "Ho" }), chunk({ content: "la\nñ" }), "data: {broken", chunk({ content: "" }, "stop"), "data: [DONE]", "status\t200"]);
        compare([a.text, a.finish, a.done, a.code], ["Hola\nñ", "stop", true, 200]);
        compare(readAll([chunk({ reasoning_content: "hmm" })]).thinking, true);
        compare(readAll([chunk({ reasoning_content: "hmm" }), chunk({ content: "x" })]).thinking, false);
        // The model cannot give the end by itself: its text is inside the JSON.
        compare(readAll([chunk({ content: "\nstatus\t500\n" })]).code, 0);
        compare(readAll(["data: null", "data: {\"choices\":[]}", "data: 3"]).text, "");
    }

    function test_failure() {
        const remote = Logic.backend({}), local = Logic.backend({ backend: "ollama", model: "x" });
        const ok = { outcome: "ok", exitCode: 0 };
        const run = (lines, result, target) => Logic.failure(readAll(lines), result ?? ok, target ?? remote);
        compare(run([chunk({ content: "a" }, "stop"), "data: [DONE]", "status\t200"]), "");
        compare(run([chunk({ content: "a" }, "length"), "status\t200"]), "cut");
        compare(run([chunk({ content: "a" }), "status\t200"]), "interrupted");
        compare(run([chunk({}, "stop"), "data: [DONE]", "status\t200"]), "empty");
        compare(run([chunk({}, "content_filter"), "status\t200"]), "filtered");
        compare(run(["data: {\"error\":{\"message\":\"no\"}}", "status\t200"]), "server");
        for (const [code, error] of [[401, "key"], [402, "credit"], [404, "notFound"], [422, "refused"], [429, "busy"], [503, "server"], [302, "refused"], ["000", "refused"]])
            compare(run([`status\t${code}`]), error);
        compare(run([], { outcome: "failed", exitCode: 7 }), "offline");
        compare(run([], { outcome: "failed", exitCode: 7 }, local), "notRunning");
        compare(run([], { outcome: "failed", exitCode: 28 }), "timeout");
        compare(run([], { outcome: "failed", exitCode: 60 }), "connection");
        compare(run([chunk({ content: "a" })], { outcome: "cancelled", exitCode: 15 }), "");
    }

    function test_detail() {
        const a = readAll(["{\"error\":{\"message\":\"Model\\u001b not\\nfound\",\"code\":1}}", "status\t404"]);
        compare(Logic.detail(a, "notFound"), "Model not found");
        compare(Logic.detail(a, "key"), "");
        compare(Logic.detail(readAll(["<html>"]), "refused"), "");
    }

    function test_models() {
        compare(Logic.parseModels("{\"data\":[{\"id\":\"b\"},{\"id\":\"a\"},{}]}\nstatus\t200\n"), { code: 200, models: ["a", "b"] });
        compare(Logic.parseModels("{}\nstatus\t401\n"), { code: 401, models: [] });
        compare(Logic.parseModels(""), { code: 0, models: [] });
    }
}
