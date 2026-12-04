#!/usr/bin/env python3
"""A fake logind for tests/integration/session-service.sh.

Run only on a private bus used as the system bus. It owns
org.freedesktop.login1 and prints "call <Method>" for Suspend, Reboot and
PowerOff; it never does anything else. Commands on stdin, each answered with
"done <command>":

    can <Method> <answer>     answer of CanSuspend, CanReboot or CanPowerOff
    fail <none|inhibited|denied|other>   how the actions answer
    quit

It also exports /org/freedesktop/login1/session/auto with SetBrightness: it
prints "call SetBrightness <subsystem> <name> <value>" and, when
FAKE_SYSFS_ROOT is set, writes the value to
$FAKE_SYSFS_ROOT/class/<subsystem>/<name>/brightness. The failure mode
applies to it too.
"""

import os
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

NAME = "org.freedesktop.login1"
ACTIONS = ("Suspend", "Reboot", "PowerOff")
INFO = Gio.DBusNodeInfo.new_for_xml(
    '<node><interface name="org.freedesktop.login1.Manager">'
    + "".join(f'<method name="{a}"><arg direction="in" type="b"/></method>'
              f'<method name="Can{a}"><arg direction="out" type="s"/></method>' for a in ACTIONS)
    + "</interface></node>").interfaces[0]
SESSION_INFO = Gio.DBusNodeInfo.new_for_xml(
    '<node><interface name="org.freedesktop.login1.Session">'
    '<method name="SetBrightness"><arg direction="in" type="s"/><arg direction="in" type="s"/>'
    '<arg direction="in" type="u"/></method></interface></node>').interfaces[0]
FAILURES = {
    "inhibited": ("org.freedesktop.login1.BlockedByInhibitorLock", "Operation inhibited by \"test\""),
    "denied": ("org.freedesktop.DBus.Error.AccessDenied", "Access denied"),
    "other": ("org.freedesktop.DBus.Error.Failed", "Something broke"),
}
can = {f"Can{a}": "yes" for a in ACTIONS}
failure = "none"
loop = GLib.MainLoop()


def out(text):
    print(text, flush=True)


def on_call(_conn, _sender, _path, _iface, method, _params, invocation):
    if method in can:
        invocation.return_value(GLib.Variant("(s)", (can[method],)))
        return
    out(f"call {method}")
    if failure == "none":
        invocation.return_value(None)
    else:
        invocation.return_dbus_error(*FAILURES[failure])


def on_session_call(_conn, _sender, _path, _iface, method, params, invocation):
    subsystem, name, value = params.unpack()
    out(f"call {method} {subsystem} {name} {value}")
    if failure != "none":
        invocation.return_dbus_error(*FAILURES[failure])
        return
    root = os.environ.get("FAKE_SYSFS_ROOT", "")
    if root and "/" not in subsystem + name and ".." not in subsystem + name:
        with open(os.path.join(root, "class", subsystem, name, "brightness"), "w") as f:
            f.write(f"{value}\n")
    invocation.return_value(None)


def on_input(channel, _condition):
    global failure
    line = channel.readline()
    if not line:
        loop.quit()
        return False
    words = line.split()
    if words[0] == "quit":
        loop.quit()
        return False
    if words[0] == "can":
        can[words[1]] = words[2]
    elif words[0] == "fail":
        failure = words[1]
    out(f"done {line.strip()}")
    return True


if os.environ.get("MAO_SHELL_TEST_PRIVATE_BUS") != "1" or not os.environ.get("DBUS_SYSTEM_BUS_ADDRESS"):
    sys.exit("fake_logind: not on a private bus")
conn = Gio.bus_get_sync(Gio.BusType.SYSTEM)
conn.register_object("/org/freedesktop/login1", INFO, on_call, None, None)
conn.register_object("/org/freedesktop/login1/session/auto", SESSION_INFO, on_session_call, None, None)
Gio.bus_own_name_on_connection(conn, NAME, Gio.BusNameOwnerFlags.NONE,
                               lambda *_: out(f"owned {NAME}"), lambda *_: sys.exit("name lost"))
GLib.io_add_watch(sys.stdin, GLib.IO_IN | GLib.IO_HUP, on_input)
loop.run()
