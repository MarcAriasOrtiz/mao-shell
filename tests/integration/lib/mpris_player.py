#!/usr/bin/env python3
"""A fake MPRIS player for integration tests (tests/integration/media-service.sh).

Usage: mpris_player.py <name> [desktop entry]. Run only on a private session
bus. It owns org.mpris.MediaPlayer2.<name> and
implements the MediaPlayer2 and MediaPlayer2.Player interfaces as far as the
shell uses them.

Every method call it receives is printed to stdout as "call <Method>", so a
test can check that a request reached the player. Lines read from stdin change
its state, as another application would:

    state Playing|Paused|Stopped
    track <title>|<artist>|<art url>
    can <Property> true|false        e.g. "can CanGoNext false"
    position <seconds>
    quit
"""

import os
import sys
import time

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

PATH = "/org/mpris/MediaPlayer2"
ROOT = "org.mpris.MediaPlayer2"
PLAYER = "org.mpris.MediaPlayer2.Player"

XML = """
<node>
  <interface name="org.mpris.MediaPlayer2">
    <method name="Raise"/>
    <method name="Quit"/>
    <property name="CanQuit" type="b" access="read"/>
    <property name="CanRaise" type="b" access="read"/>
    <property name="HasTrackList" type="b" access="read"/>
    <property name="Identity" type="s" access="read"/>
    <property name="DesktopEntry" type="s" access="read"/>
    <property name="SupportedUriSchemes" type="as" access="read"/>
    <property name="SupportedMimeTypes" type="as" access="read"/>
  </interface>
  <interface name="org.mpris.MediaPlayer2.Player">
    <method name="Next"/>
    <method name="Previous"/>
    <method name="Pause"/>
    <method name="PlayPause"/>
    <method name="Stop"/>
    <method name="Play"/>
    <method name="Seek"><arg name="Offset" type="x" direction="in"/></method>
    <method name="SetPosition">
      <arg name="TrackId" type="o" direction="in"/>
      <arg name="Position" type="x" direction="in"/>
    </method>
    <method name="OpenUri"><arg name="Uri" type="s" direction="in"/></method>
    <signal name="Seeked"><arg name="Position" type="x"/></signal>
    <property name="PlaybackStatus" type="s" access="read"/>
    <property name="Rate" type="d" access="read"/>
    <property name="Metadata" type="a{sv}" access="read"/>
    <property name="Volume" type="d" access="read"/>
    <property name="Position" type="x" access="read"/>
    <property name="MinimumRate" type="d" access="read"/>
    <property name="MaximumRate" type="d" access="read"/>
    <property name="CanGoNext" type="b" access="read"/>
    <property name="CanGoPrevious" type="b" access="read"/>
    <property name="CanPlay" type="b" access="read"/>
    <property name="CanPause" type="b" access="read"/>
    <property name="CanSeek" type="b" access="read"/>
    <property name="CanControl" type="b" access="read"/>
  </interface>
</node>
"""


class Player:
    def __init__(self, name):
        self.name = name
        self.status = "Stopped"
        self.entry = sys.argv[2] if len(sys.argv) > 2 else f"mao-test-{name}"
        self.raisable = False
        self.base = 0.0
        self.since = time.monotonic()
        self.track = ("Track 1", "Artist 1", "")
        self.number = 1
        self.can = {
            "CanGoNext": True,
            "CanGoPrevious": True,
            "CanPlay": True,
            "CanPause": True,
            "CanSeek": True,
            "CanControl": True,
        }
        self.connection = None

    def position(self):
        played = time.monotonic() - self.since if self.status == "Playing" else 0
        return int((self.base + played) * 1_000_000)

    def seek(self, seconds):
        self.base = seconds
        self.since = time.monotonic()
        self.connection.emit_signal(
            None, PATH, PLAYER, "Seeked", GLib.Variant("(x)", (int(seconds * 1_000_000),)))

    def metadata(self):
        title, artist, art = self.track
        data = {
            "mpris:trackid": GLib.Variant("o", f"/org/mao/test/track/{self.number}"),
            "mpris:length": GLib.Variant("x", 180_000_000),
            "xesam:title": GLib.Variant("s", title),
            "xesam:artist": GLib.Variant("as", [artist]),
            "xesam:album": GLib.Variant("s", "Test Album"),
        }
        if art:
            data["mpris:artUrl"] = GLib.Variant("s", art)
        return data

    def player_props(self):
        props = {
            "PlaybackStatus": GLib.Variant("s", self.status),
            "Rate": GLib.Variant("d", 1.0),
            "Metadata": GLib.Variant("a{sv}", self.metadata()),
            "Volume": GLib.Variant("d", 1.0),
            "Position": GLib.Variant("x", self.position()),
            "MinimumRate": GLib.Variant("d", 1.0),
            "MaximumRate": GLib.Variant("d", 1.0),
        }
        for key, value in self.can.items():
            props[key] = GLib.Variant("b", value)
        return props

    def root_props(self):
        return {
            "CanQuit": GLib.Variant("b", False),
            "CanRaise": GLib.Variant("b", self.raisable),
            "HasTrackList": GLib.Variant("b", False),
            "Identity": GLib.Variant("s", f"Test Player {self.name}"),
            "DesktopEntry": GLib.Variant("s", self.entry),
            "SupportedUriSchemes": GLib.Variant("as", []),
            "SupportedMimeTypes": GLib.Variant("as", []),
        }

    def changed(self, names):
        props = self.player_props()
        changed = {name: props[name] for name in names}
        self.connection.emit_signal(
            None, PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged",
            GLib.Variant("(sa{sv}as)", (PLAYER, changed, [])))

    def set_status(self, status):
        if status != self.status:
            self.base = self.position() / 1_000_000
            self.since = time.monotonic()
            self.status = status
            self.changed(["PlaybackStatus"])

    def skip(self, step):
        self.number = max(1, self.number + step)
        self.track = (f"Track {self.number}", self.track[1], self.track[2])
        self.changed(["Metadata"])

    def on_call(self, _conn, _sender, _path, _iface, method, _params, invocation):
        print(f"call {method}", flush=True)
        if method == "Play":
            self.set_status("Playing")
        elif method == "Pause":
            self.set_status("Paused")
        elif method == "PlayPause":
            self.set_status("Paused" if self.status == "Playing" else "Playing")
        elif method == "Stop":
            self.set_status("Stopped")
        elif method == "Next":
            self.skip(1)
        elif method == "Previous":
            self.skip(-1)
        elif method == "SetPosition":
            self.seek(_params.unpack()[1] / 1_000_000)
        elif method == "Seek":
            self.seek(self.position() / 1_000_000 + _params.unpack()[0] / 1_000_000)
        invocation.return_value(None)

    def on_get(self, _conn, _sender, _path, iface, prop):
        props = self.player_props() if iface == PLAYER else self.root_props()
        return props.get(prop)

    def on_stdin(self, channel, _condition):
        line = channel.readline()
        if line == "":
            loop.quit()
            return False
        command, _, rest = line.strip().partition(" ")
        if command == "state":
            self.set_status(rest)
        elif command == "track":
            parts = (rest.split("|") + ["", "", ""])[:3]
            self.track = tuple(parts)
            self.number += 1
            self.changed(["Metadata"])
        elif command == "can":
            key, _, value = rest.partition(" ")
            if key == "CanRaise":
                self.raisable = value == "true"
                self.connection.emit_signal(
                    None, PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged",
                    GLib.Variant("(sa{sv}as)", (ROOT, {key: GLib.Variant("b", self.raisable)}, [])))
                print("done can", flush=True)
                return True
            self.can[key] = value == "true"
            self.changed([key])
        elif command == "position":
            self.seek(float(rest))
        elif command == "quit":
            loop.quit()
            return False
        print(f"done {command}", flush=True)
        return True


def main():
    # Never on the user's session bus: the test sets this only for its own bus.
    user_bus = f"unix:path={os.environ.get('XDG_RUNTIME_DIR', '')}/bus"
    address = os.environ.get("DBUS_SESSION_BUS_ADDRESS", "")
    if os.environ.get("MAO_SHELL_TEST_PRIVATE_BUS") != "1" or address in ("", user_bus):
        sys.exit("mpris_player.py: refusing to run outside a private test bus")
    name = sys.argv[1]
    player = Player(name)
    info = Gio.DBusNodeInfo.new_for_xml(XML)

    def on_bus(connection, _name):
        player.connection = connection
        for iface in info.interfaces:
            connection.register_object(PATH, iface, player.on_call, player.on_get, None)

    def on_name(_connection, bus_name):
        print(f"owned {bus_name}", flush=True)

    Gio.bus_own_name(Gio.BusType.SESSION, f"{ROOT}.{name}", Gio.BusNameOwnerFlags.NONE,
                     on_bus, on_name, lambda *_: loop.quit())
    channel = GLib.IOChannel.unix_new(sys.stdin.fileno())
    GLib.io_add_watch(channel, GLib.IO_IN | GLib.IO_HUP, player.on_stdin)
    loop.run()


loop = GLib.MainLoop()
if __name__ == "__main__":
    main()
