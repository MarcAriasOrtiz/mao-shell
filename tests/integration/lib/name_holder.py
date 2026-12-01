#!/usr/bin/env python3
"""Owns a bus name on a private session bus, standing in for another program
(for example a second notification daemon) in integration tests.

    name_holder.py <bus name>     prints "owned <name>"; quits on "quit" or EOF

It refuses to run unless MAO_SHELL_TEST_PRIVATE_BUS=1 is set and the session
bus is not the user's.
"""

import os
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402


def main():
    user_bus = f"unix:path={os.environ.get('XDG_RUNTIME_DIR', '')}/bus"
    address = os.environ.get("DBUS_SESSION_BUS_ADDRESS", "")
    if os.environ.get("MAO_SHELL_TEST_PRIVATE_BUS") != "1" or address in ("", user_bus):
        sys.exit("name_holder.py: refusing to run outside a private test bus")
    loop = GLib.MainLoop()

    def on_stdin(channel, _condition):
        line = channel.readline()
        if line == "" or line.strip() == "quit":
            loop.quit()
            return False
        return True

    Gio.bus_own_name(Gio.BusType.SESSION, sys.argv[1], Gio.BusNameOwnerFlags.NONE, None,
                     lambda _c, name: print(f"owned {name}", flush=True), lambda *_: loop.quit())
    GLib.io_add_watch(GLib.IOChannel.unix_new(sys.stdin.fileno()), GLib.IO_IN | GLib.IO_HUP, on_stdin)
    loop.run()


if __name__ == "__main__":
    main()
