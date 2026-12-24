import QtQuick
import QtTest
import "../../../services/applications/terminalThemeLogic.js" as Logic
import "../../../services/theme/themeLogic.js" as Theme

TestCase {
    name: "TerminalThemeLogic"

    function makePalette(background, foreground, colours) {
        const p = { background: background, foreground: foreground };
        for (let i = 0; i < 16; i++)
            p[`color${i}`] = colours[i % colours.length];
        return p;
    }

    readonly property var blue: makePalette("#1B1A20", "#DDE3EE", ["#161730", "#354369", "#50699B", "#71A6B6"])
    readonly property var grey: makePalette("#000000", "#EEEEEE", ["#303030", "#676767", "#9A9999"])
    readonly property var light: makePalette("#F4F0E8", "#2B2A28", ["#C9B89A", "#8A6D3B", "#B5432E"])

    function test_coloursAreReadableAndDistinct() {
        for (const p of [blue, grey, light, Theme.FALLBACK_PALETTE]) {
            for (const high of [false, true]) {
                const c = Logic.colours(p, high);
                compare(c.ansi.length, 16);
                compare(c.background, p.background);
                for (let i = 1; i < 16; i++)
                    verify(Theme.contrast(c.ansi[i], c.background) >= (high ? 6.9 : 4.4), `${i} ${c.ansi[i]} on ${c.background}`);
                compare(new Set(c.ansi.slice(1, 7)).size, 6);
            }
            // Red stays red and green stays green, whatever the wallpaper.
            const c = Logic.colours(p, false);
            verify(Logic.hueDistance(Theme.hueSat(c.ansi[1]).hue, 0) < 45, c.ansi[1]);
            verify(Logic.hueDistance(Theme.hueSat(c.ansi[2]).hue, 120) < 45, c.ansi[2]);
        }
    }

    function test_thePalettesOwnHueWins() {
        const p = makePalette("#101010", "#F0F0F0", ["#FF5A4F", "#808080"]);
        compare(Logic.colours(p, false).ansi[1], "#FF5A4F");
    }

    function test_settings() {
        compare(Logic.settingsFrom(undefined, undefined), { follow: true, font: "", fontSize: null, opacity: null });
        compare(Logic.settingsFrom({ follow: false, font: " Hack\n", fontSize: 200, opacity: 5 }, { numbers: "Mono" }), { follow: false, font: "Hack", fontSize: 40, opacity: 20 });
        compare(Logic.settingsFrom({ font: "", fontSize: -1, opacity: "x" }, { numbers: "Mono" }), { follow: true, font: "Mono", fontSize: null, opacity: null });
    }

    function test_toml() {
        const plain = Logic.toml(blue, Logic.settingsFrom({}, {}), false);
        compare(plain.split("\n")[0], Logic.MARKER);
        verify(!plain.includes("[font]") && !plain.includes("[window]"));
        const full = Logic.toml(blue, { font: 'A "b" \\c', fontSize: 14, opacity: 85 }, false);
        verify(full.includes('family = "A \\"b\\" \\\\c"\nsize = 14\n'));
        verify(full.endsWith("[window]\nopacity = 0.85"));
        compare(Logic.command("/d", "").slice(4, 6), ["remove", "/d"]);
        compare(Logic.command("/d", full).slice(4), ["write", "/d", Logic.MARKER, full]);
    }
}
