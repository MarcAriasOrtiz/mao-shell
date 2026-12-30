import QtQuick
import QtTest
import "../../../services/assistant/conversationLogic.js" as Logic

TestCase {
    name: "ConversationLogic"

    function said(text) {
        return [{ role: "user", text: text }, { role: "assistant", text: "yes" }];
    }

    function test_title() {
        compare(Logic.title(said("  hello   there\nmore")), "hello there");
        const long = Logic.title(said("x".repeat(200)));
        compare(long.length, 60);
        verify(long.endsWith("…"));
        compare(Logic.title([]), "");
    }

    function test_put_and_read() {
        let list = Logic.put([], "a", said("one"), 1000);
        list = Logic.put(list, "b", said("two"), 2000);
        compare(list.map(c => c.id), ["b", "a"]);
        list = Logic.put(list, "a", said("one").concat(said("again")), 3000);
        compare(list.map(c => [c.id, c.title, c.messages.length]), [["a", "one", 4], ["b", "two", 2]]);
        compare(Logic.put(list, "c", [], 4000), list);
        const read = Logic.parse(Logic.serialize(list));
        compare(read, { ok: true, conversations: list });
        compare(Logic.without(list, "a").map(c => c.id), ["b"]);
        verify(Logic.without(list, "z") === list);
        compare(Logic.find(list, "b").title, "two");
        compare(Logic.find(list, "z"), null);
    }

    function test_limits() {
        let list = [];
        for (let i = 0; i < 60; i++)
            list = Logic.put(list, `c${i}`, said(String(i)), i);
        compare(list.length, 50);
        compare(list[0].id, "c59");
        let many = [];
        for (let i = 0; i < 300; i++)
            many = many.concat(said(String(i)));
        compare(Logic.put([], "a", many, 1)[0].messages.length, 400);
    }

    function test_invalid_data() {
        return [
            { tag: "text", text: "{" },
            { tag: "null", text: "null" },
            { tag: "version", text: '{"version": 9, "conversations": []}' }
        ];
    }

    function test_invalid(data) {
        compare(Logic.parse(data.text), { ok: false, conversations: [] });
    }

    function test_leaves_out_what_is_not_valid() {
        const good = { id: "a", updated: 1, messages: [{ role: "user", text: "x", extra: 1 }, { role: "system", text: "no" }, null] };
        const read = Logic.parse(JSON.stringify({ version: 1, conversations: [good, good, { id: "../b", updated: 1, messages: said("x") }, { id: "c", updated: "x", messages: said("x") }, { id: "d", updated: 1, messages: [] }, null] }));
        compare(read, { ok: true, conversations: [{ id: "a", title: "x", updated: 1, messages: [{ role: "user", text: "x" }] }] });
    }

    function test_newId() {
        verify(/^[a-z0-9-]{1,40}$/.test(Logic.newId(Date.now(), 0.5)));
        verify(Logic.newId(1, 0.1) !== Logic.newId(1, 0.2));
    }

    function test_age() {
        const now = new Date(2026, 11, 30, 12, 0).getTime();
        compare(Logic.age(now - 5000, now).kind, "now");
        compare(Logic.age(now - 5 * 60000, now), { kind: "minutes", n: 5 });
        compare(Logic.age(now - 3 * 3600000, now), { kind: "hours", n: 3 });
        compare(Logic.age(now - 13 * 3600000, now).kind, "yesterday");
        compare(Logic.age(now - 3 * 86400000, now), { kind: "days", n: 3 });
        compare(Logic.age(now - 30 * 86400000, now).kind, "date");
    }
}
