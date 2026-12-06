#!/usr/bin/env python3
"""A fake UPower for integration tests and run-nested.sh --fake-power.

Run only on a private bus that the shell uses as its system bus. It owns
org.freedesktop.UPower with the display device, an AC adapter and, once
asked, one laptop battery. Lines read from stdin change its state; each one
prints "done <command>" when handled:

    battery <percent> <state> [seconds]   add or update BAT0; state is a UPower
                                          State number (1 charging,
                                          2 discharging, 4 full); seconds is
                                          the time to empty (discharging) or
                                          to full (charging)
    ac <true|false>                       AC adapter online (OnBattery is the
                                          opposite)
    no-battery                            remove BAT0
    quit
"""

import os
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

NAME = "org.freedesktop.UPower"
ROOT = "/org/freedesktop/UPower"
DEVICE = "org.freedesktop.UPower.Device"
PROPS = "org.freedesktop.DBus.Properties"
TYPE_LINE_POWER, TYPE_BATTERY = 1, 2

DEVICE_PROPS = {
    "NativePath": "s", "Vendor": "s", "Model": "s", "Serial": "s", "UpdateTime": "t", "Type": "u",
    "PowerSupply": "b", "HasHistory": "b", "HasStatistics": "b", "Online": "b", "Energy": "d",
    "EnergyEmpty": "d", "EnergyFull": "d", "EnergyFullDesign": "d", "EnergyRate": "d", "Voltage": "d",
    "ChargeCycles": "i", "Luminosity": "d", "TimeToEmpty": "x", "TimeToFull": "x", "Percentage": "d",
    "Temperature": "d", "IsPresent": "b", "State": "u", "IsRechargeable": "b", "Capacity": "d",
    "Technology": "u", "WarningLevel": "u", "BatteryLevel": "u", "IconName": "s",
}
MANAGER_PROPS = {"DaemonVersion": "s", "OnBattery": "b", "LidIsClosed": "b", "LidIsPresent": "b"}


def interface(name, props, methods=""):
    xml = "".join(f'<property name="{n}" type="{t}" access="read"/>' for n, t in props.items())
    node = f'<node><interface name="{name}">{xml}{methods}</interface></node>'
    return Gio.DBusNodeInfo.new_for_xml(node).interfaces[0]


DEVICE_INFO = interface(DEVICE, DEVICE_PROPS, '<method name="Refresh"/>')
MANAGER_INFO = interface(NAME, MANAGER_PROPS,
                         '<method name="EnumerateDevices"><arg direction="out" type="ao"/></method>'
                         '<method name="GetDisplayDevice"><arg direction="out" type="o"/></method>'
                         '<method name="GetCriticalAction"><arg direction="out" type="s"/></method>'
                         '<signal name="DeviceAdded"><arg type="o"/></signal>'
                         '<signal name="DeviceRemoved"><arg type="o"/></signal>')


def device_values(kind, **changes):
    values = {n: GLib.Variant(t, "" if t == "s" else False if t == "b" else 0.0 if t == "d" else 0).unpack()
              for n, t in DEVICE_PROPS.items()}
    values.update(Type=kind, UpdateTime=1, **changes)
    return values


class Obj:
    def __init__(self, conn, path, info, props, values, handler=None):
        self.conn, self.path, self.info, self.props, self.values = conn, path, info, props, values
        self.handler = handler
        self.id = conn.register_object(path, info, self.on_call, self.on_get, None)

    def on_get(self, _conn, _sender, _path, _iface, name):
        return GLib.Variant(self.props[name], self.values[name]) if name in self.values else None

    def on_call(self, _conn, _sender, _path, _iface, method, _params, invocation):
        print(f"call {method}", flush=True)
        invocation.return_value(self.handler(method) if self.handler else None)

    def set(self, **changes):
        self.values.update(changes)
        changed = {n: GLib.Variant(self.props[n], v) for n, v in changes.items()}
        self.conn.emit_signal(None, self.path, PROPS, "PropertiesChanged",
                              GLib.Variant("(sa{sv}as)", (self.info.name, changed, [])))

    def remove(self):
        self.conn.unregister_object(self.id)


class Fake:
    def __init__(self, conn):
        self.conn = conn
        self.battery = None
        self.ac = Obj(conn, f"{ROOT}/devices/line_power_AC", DEVICE_INFO, DEVICE_PROPS,
                      device_values(TYPE_LINE_POWER, NativePath="AC", Online=True, IsPresent=True))
        self.display = Obj(conn, f"{ROOT}/devices/DisplayDevice", DEVICE_INFO, DEVICE_PROPS,
                           device_values(0, PowerSupply=True))
        self.manager = Obj(conn, ROOT, MANAGER_INFO, MANAGER_PROPS,
                           {"DaemonVersion": "1.91.5", "OnBattery": False, "LidIsClosed": False, "LidIsPresent": False},
                           self.on_manager)

    def devices(self):
        return [self.ac.path] + ([self.battery.path] if self.battery else [])

    def on_manager(self, method):
        if method == "EnumerateDevices":
            return GLib.Variant("(ao)", (self.devices(),))
        if method == "GetDisplayDevice":
            return GLib.Variant("(o)", (self.display.path,))
        return GLib.Variant("(s)", ("PowerOff",))

    def command(self, line):
        words = line.split()
        cmd = words[0]
        if cmd == "battery":
            percent, state = float(words[1]), int(words[2])
            seconds = int(words[3]) if len(words) > 3 else 0
            values = dict(Percentage=percent, State=state, IsPresent=True, PowerSupply=True,
                          TimeToEmpty=seconds if state == 2 else 0, TimeToFull=seconds if state == 1 else 0,
                          Energy=percent / 2, EnergyFull=50.0, EnergyFullDesign=55.0, Capacity=91.0)
            if self.battery is None:
                self.battery = Obj(self.conn, f"{ROOT}/devices/battery_BAT0", DEVICE_INFO, DEVICE_PROPS,
                                   device_values(TYPE_BATTERY, NativePath="BAT0", Model="Fake battery",
                                                 IsRechargeable=True, **values))
                self.manager.conn.emit_signal(None, ROOT, NAME, "DeviceAdded", GLib.Variant("(o)", (self.battery.path,)))
            else:
                self.battery.set(**values)
            self.display.set(Type=TYPE_BATTERY, **values)
        elif cmd == "ac":
            online = words[1] == "true"
            self.ac.set(Online=online)
            self.manager.set(OnBattery=not online)
        elif cmd == "no-battery" and self.battery is not None:
            path = self.battery.path
            self.battery.remove()
            self.battery = None
            self.conn.emit_signal(None, ROOT, NAME, "DeviceRemoved", GLib.Variant("(o)", (path,)))
            self.display.set(Type=0, IsPresent=False, Percentage=0.0, State=0)
        elif cmd == "quit":
            loop.quit()
            return
        print(f"done {line}", flush=True)


def main():
    # Never on the real system bus: the test sets this only for its own bus.
    address = os.environ.get("DBUS_SYSTEM_BUS_ADDRESS", "")
    if os.environ.get("MAO_SHELL_TEST_PRIVATE_BUS") != "1" or address in (
            "", "unix:path=/run/dbus/system_bus_socket", "unix:path=/var/run/dbus/system_bus_socket"):
        sys.exit("fake_upower.py: refusing to run outside a private test bus")
    state = {}

    def on_bus(connection, _name):
        state["fake"] = Fake(connection)

    def on_name(_connection, bus_name):
        print(f"owned {bus_name}", flush=True)

    def on_stdin(channel, _condition):
        line = channel.readline()
        if line == "":
            loop.quit()
            return False
        if line.strip() and "fake" in state:
            state["fake"].command(line.strip())
        return True

    Gio.bus_own_name(Gio.BusType.SYSTEM, NAME, Gio.BusNameOwnerFlags.NONE, on_bus, on_name, lambda *_: loop.quit())
    GLib.io_add_watch(GLib.IOChannel.unix_new(sys.stdin.fileno()), GLib.IO_IN | GLib.IO_HUP, on_stdin)
    loop.run()


loop = GLib.MainLoop()
if __name__ == "__main__":
    main()
