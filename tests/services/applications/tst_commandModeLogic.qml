import QtQuick
import QtTest
import "../../../services/applications/commandModeLogic.js" as Cmd

TestCase {
    name: "CommandModeLogic"

    function run(text) {
        const t = Cmd.tokenize(text);
        return t.error !== "" ? { argv: [], error: t.error, detail: "" } : Cmd.check(t.words);
    }

    function ok(text) {
        const r = run(text);
        compare(r.error, "", `${text}: ${r.detail}`);
        return r.argv;
    }

    function refused(text) {
        return run(text).error;
    }

    function test_line() {
        compare(Cmd.line("!uptime"), "uptime");
        compare(Cmd.line("! df -h "), "df -h");
        compare(Cmd.line("uptime"), null);
    }

    function test_tokenize() {
        compare(Cmd.tokenize('date "+%H %M"').words, ["date", "+%H %M"]);
        compare(Cmd.tokenize("a  'b c'  d").words, ["a", "b c", "d"]);
        compare(Cmd.tokenize("a ''").words, ["a", ""]);
        compare(Cmd.tokenize('a "b').error, "quote");
        compare(Cmd.tokenize("a\nb").error, "control");
        compare(Cmd.tokenize("x".repeat(600)).error, "tooLong");
        compare(Cmd.tokenize("a ".repeat(20)).error, "tooMany");
        // Nothing is expanded.
        compare(Cmd.tokenize("echo $HOME ~ *; |").words, ["echo", "$HOME", "~", "*;", "|"]);
    }

    function test_allowed() {
        compare(ok("uptime -p"), ["uptime", "-p"]);
        compare(ok("df -hT"), ["df", "-hT"]);
        compare(ok("df -h /home"), ["df", "-h", "/home"]);
        compare(ok("free -h --wide"), ["free", "-h", "--wide"]);
        compare(ok('date "+%Y-%m-%d"'), ["date", "+%Y-%m-%d"]);
        compare(ok("date -d tomorrow"), ["date", "-d", "tomorrow"]);
        compare(ok("date --iso-8601=seconds"), ["date", "--iso-8601=seconds"]);
        compare(ok("cal -3"), ["cal", "-3"]);
        compare(ok("cal 12 2026"), ["cal", "12", "2026"]);
        compare(ok("lsblk -f -o NAME,SIZE /dev/sda"), ["lsblk", "-f", "-o", "NAME,SIZE", "/dev/sda"]);
        compare(ok("uname -a"), ["uname", "-a"]);
        compare(ok("whoami"), ["whoami"]);
        compare(ok("sensors -j"), ["sensors", "-j"]);
        compare(ok("nvidia-smi --query-gpu=name,temperature.gpu --format=csv"), ["nvidia-smi", "--query-gpu=name,temperature.gpu", "--format=csv"]);
        compare(ok("fastfetch"), ["fastfetch"]);
    }

    function test_refused() {
        compare(refused("rm -rf ~"), "notAllowed");
        compare(refused("top"), "interactive");
        compare(refused("sudo uptime"), "interactive");
        compare(refused("date -s 2020-01-01"), "option");
        compare(refused("date --set=now"), "option");
        compare(refused("date +%s extra"), "argument");
        compare(refused("free -s 1"), "option");
        compare(refused("whoami root"), "argument");
        compare(refused("sensors -s"), "option");
        compare(refused("sensors -c /etc/x"), "option");
        compare(refused("nvidia-smi -pm 1"), "option");
        compare(refused("nvidia-smi --gpu-reset"), "option");
        compare(refused("lsblk /etc/passwd"), "argument");
        compare(refused("lsblk -o '$(reboot)'"), "value");
        compare(refused("fastfetch --gen-config"), "option");
        compare(refused("df -hX"), "option");
        compare(refused("uptime; reboot"), "notAllowed");
        compare(refused("uname -a; reboot"), "option");
        compare(refused(""), "empty");
    }

    function test_ip() {
        compare(ok("ip -br addr"), ["ip", "-br", "addr"]);
        compare(ok("ip a"), ["ip", "a"]);
        compare(ok("ip route show"), ["ip", "route", "show"]);
        compare(ok("ip route get 1.1.1.1"), ["ip", "route", "get", "1.1.1.1"]);
        compare(ok("ip -j link show dev eth0"), ["ip", "-j", "link", "show", "dev", "eth0"]);
        compare(refused("ip addr add 10.0.0.1/24 dev eth0"), "argument");
        compare(refused("ip link set eth0 down"), "argument");
        compare(refused("ip route flush all"), "argument");
        compare(refused("ip netns exec x sh"), "argument");
        compare(refused("ip -batch file"), "option");
        compare(refused("ip -n other addr"), "option");
        compare(refused("ip"), "ipObject");
        compare(refused("ip addr show dev 'eth0; reboot'"), "argument");
    }

    function test_ping() {
        compare(ok("ping archlinux.org"), ["ping", "-c", "4", "archlinux.org"]);
        compare(ok("ping -c 2 1.1.1.1"), ["ping", "-c", "2", "1.1.1.1"]);
        compare(ok("ping -4 -W 2 -i 0.5 host"), ["ping", "-c", "4", "-4", "-W", "2", "-i", "0.5", "host"]);
        compare(refused("ping -c 100 host"), "value");
        compare(refused("ping -c 0 host"), "value");
        compare(refused("ping -f host"), "option");
        compare(refused("ping -i 0.01 host"), "value");
        compare(refused("ping a b"), "argument");
        compare(refused("ping"), "pingHost");
        compare(refused("ping -- -c"), "option");
    }

    function test_plain() {
        compare(Cmd.plain("\u001b[1;31mred\u001b[0m text"), "red text");
        compare(Cmd.plain("a\r\nb\u0007"), "a\nb");
        compare(Cmd.plain("\u001b]0;title\u0007ok"), "ok");
        compare(Cmd.plain("tab\there"), "tab\there");
    }
}
