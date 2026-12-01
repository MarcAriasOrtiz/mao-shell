#!/usr/bin/env python3
"""A fake BlueZ for integration tests (tests/integration/bluetooth-service.sh).

Run only on a private bus that the shell uses as its system bus. It owns
org.bluez and implements what Quickshell.Bluetooth (0.3.2) uses: the object
manager at /, org.bluez.Adapter1, org.bluez.Device1 and org.bluez.Battery1.

Method calls and property writes from the shell are printed as
"call <Method> <address or adapter>" and "set <Property> <value>". Connect and
Disconnect complete after 100 ms, like a real device would report.

It starts with no adapter. Lines read from stdin change its state; each one
prints "done <command>" when handled:

    adapter <hci0>                                   add a powered adapter
    power <hci0> <on|off|blocked>                    change it from outside
    device <hci0> <address> <icon> <paired> <name>   add a device
    connected <address> <true|false>                 change from outside
    battery <address> <0..100|none>                  add, change or remove Battery1
    remove <address>                                 remove a device
    stop                                             remove everything, then quit
    quit                                             quit at once
"""

import os
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

BLUEZ = "org.bluez"
OM = "org.freedesktop.DBus.ObjectManager"
PROPS = "org.freedesktop.DBus.Properties"
ADAPTER, DEVICE, BATTERY = "org.bluez.Adapter1", "org.bluez.Device1", "org.bluez.Battery1"

SIGNATURES = {
    ADAPTER: {"Address": "s", "Name": "s", "Alias": "s", "Powered": "b", "PowerState": "s",
              "Discoverable": "b", "DiscoverableTimeout": "u", "Discovering": "b",
              "Pairable": "b", "PairableTimeout": "u"},
    DEVICE: {"Address": "s", "Name": "s", "Alias": "s", "Icon": "s", "Connected": "b",
             "Paired": "b", "Bonded": "b", "Trusted": "b", "Blocked": "b", "WakeAllowed": "b",
             "Adapter": "o"},
    BATTERY: {"Percentage": "y"},
}
WRITABLE = {"Powered", "Discoverable", "DiscoverableTimeout", "Pairable", "PairableTimeout",
            "Alias", "Trusted", "Blocked", "WakeAllowed"}
METHODS = {
    ADAPTER: '<method name="StartDiscovery"/><method name="StopDiscovery"/>'
             '<method name="RemoveDevice"><arg direction="in" type="o"/></method>',
    DEVICE: '<method name="Connect"/><method name="Disconnect"/><method name="Pair"/>'
            '<method name="CancelPairing"/>',
}


def iface_info(name):
    props = "".join(
        f'<property name="{p}" type="{t}" access="{"readwrite" if p in WRITABLE else "read"}"/>'
        for p, t in SIGNATURES[name].items())
    xml = f'<node><interface name="{name}">{props}{METHODS.get(name, "")}</interface></node>'
    return Gio.DBusNodeInfo.new_for_xml(xml).interfaces[0]


OM_INFO = Gio.DBusNodeInfo.new_for_xml(f"""<node><interface name="{OM}">
  <method name="GetManagedObjects"><arg direction="out" type="a{{oa{{sa{{sv}}}}}}"/></method>
  <signal name="InterfacesAdded"><arg type="o"/><arg type="a{{sa{{sv}}}}"/></signal>
  <signal name="InterfacesRemoved"><arg type="o"/><arg type="as"/></signal>
</interface></node>""").interfaces[0]


class Fake:
    def __init__(self, conn):
        self.conn = conn
        self.objects = {}   # path -> {iface: {prop: value}}
        self.ids = {}       # (path, iface) -> registration id
        conn.register_object("/", OM_INFO, self.on_om_call, None, None)

    # Object manager --------------------------------------------------------
    def variants(self, path, iface):
        return {p: GLib.Variant(SIGNATURES[iface][p], v) for p, v in self.objects[path][iface].items()}

    def on_om_call(self, _conn, _sender, _path, _iface, _method, _params, invocation):
        managed = {path: {i: self.variants(path, i) for i in ifaces} for path, ifaces in self.objects.items()}
        invocation.return_value(GLib.Variant("(a{oa{sa{sv}}})", (managed,)))

    def add(self, path, iface, values):
        self.objects.setdefault(path, {})[iface] = values
        self.ids[(path, iface)] = self.conn.register_object(
            path, iface_info(iface), self.on_call, self.on_get, self.on_set)
        self.conn.emit_signal(None, "/", OM, "InterfacesAdded",
                              GLib.Variant("(oa{sa{sv}})", (path, {iface: self.variants(path, iface)})))

    def drop(self, path, ifaces):
        for iface in ifaces:
            self.conn.unregister_object(self.ids.pop((path, iface)))
            del self.objects[path][iface]
        if not self.objects[path]:
            del self.objects[path]
        self.conn.emit_signal(None, "/", OM, "InterfacesRemoved", GLib.Variant("(oas)", (path, ifaces)))

    def change(self, path, iface, **values):
        self.objects[path][iface].update(values)
        changed = {p: GLib.Variant(SIGNATURES[iface][p], v) for p, v in values.items()}
        self.conn.emit_signal(None, path, PROPS, "PropertiesChanged",
                              GLib.Variant("(sa{sv}as)", (iface, changed, [])))

    # Calls from the shell ---------------------------------------------------
    def on_get(self, _conn, _sender, path, iface, prop):
        value = self.objects.get(path, {}).get(iface, {}).get(prop)
        return None if value is None else GLib.Variant(SIGNATURES[iface][prop], value)

    def on_set(self, _conn, _sender, path, iface, prop, value):
        value = value.unpack()
        print(f"set {prop} {str(value).lower()}", flush=True)
        changes = {prop: value}
        if iface == ADAPTER and prop == "Powered":
            if self.objects[path][ADAPTER]["PowerState"] == "off-blocked":
                return True  # rfkill wins: the write changes nothing
            changes["PowerState"] = "on" if value else "off"
            if not value:
                for dev in self.devices(path):
                    if self.objects[dev][DEVICE]["Connected"]:
                        self.change(dev, DEVICE, Connected=False)
        self.change(path, iface, **changes)
        return True

    def on_call(self, _conn, _sender, path, iface, method, _params, invocation):
        target = self.objects[path][DEVICE]["Address"] if iface == DEVICE else path.rsplit("/", 1)[-1]
        print(f"call {method} {target}", flush=True)
        if method in ("Connect", "Disconnect"):
            GLib.timeout_add(100, self.finish, path, method == "Connect")
        invocation.return_value(None)

    def finish(self, path, connected):
        if path in self.objects:
            self.change(path, DEVICE, Connected=connected)
        return False

    # Commands from the test ---------------------------------------------------
    def devices(self, adapter):
        return [p for p in self.objects if p.startswith(adapter + "/")]

    def device_path(self, address):
        return [p for p in self.objects if self.objects[p].get(DEVICE, {}).get("Address") == address][0]

    def command(self, line):
        cmd, *args = line.split()
        if cmd == "adapter":
            self.add(f"/org/bluez/{args[0]}", ADAPTER, {
                "Address": "02:00:00:00:00:AA", "Name": "test-host", "Alias": "test-host",
                "Powered": True, "PowerState": "on", "Discoverable": False,
                "DiscoverableTimeout": 180, "Discovering": False, "Pairable": False, "PairableTimeout": 0})
        elif cmd == "power":
            state = {"on": "on", "off": "off", "blocked": "off-blocked"}[args[1]]
            self.change(f"/org/bluez/{args[0]}", ADAPTER, Powered=state == "on", PowerState=state)
        elif cmd == "device":
            adapter, address, icon, paired, name = args[0], args[1], args[2], args[3] == "true", " ".join(args[4:])
            path = f"/org/bluez/{adapter}/dev_{address.replace(':', '_')}"
            self.add(path, DEVICE, {
                "Address": address, "Name": name, "Alias": name, "Icon": icon, "Connected": False,
                "Paired": paired, "Bonded": paired, "Trusted": False, "Blocked": False,
                "WakeAllowed": False, "Adapter": f"/org/bluez/{adapter}"})
        elif cmd == "connected":
            self.change(self.device_path(args[0]), DEVICE, Connected=args[1] == "true")
        elif cmd == "battery":
            path = self.device_path(args[0])
            if args[1] == "none":
                self.drop(path, [BATTERY])
            elif BATTERY in self.objects[path]:
                self.change(path, BATTERY, Percentage=int(args[1]))
            else:
                self.add(path, BATTERY, {"Percentage": int(args[1])})
        elif cmd == "remove":
            path = self.device_path(args[0])
            self.drop(path, list(self.objects[path]))
        elif cmd == "stop":
            for path in sorted(self.objects, key=len, reverse=True):
                self.drop(path, list(self.objects[path]))
            loop.quit()
            return
        elif cmd == "quit":
            loop.quit()
            return
        print(f"done {cmd}", flush=True)


FAKE = None


def main():
    # Never on the real system bus: the test sets this only for its own bus.
    address = os.environ.get("DBUS_SYSTEM_BUS_ADDRESS", "")
    if os.environ.get("MAO_SHELL_TEST_PRIVATE_BUS") != "1" or address in (
            "", "unix:path=/run/dbus/system_bus_socket", "unix:path=/var/run/dbus/system_bus_socket"):
        sys.exit("fake_bluez.py: refusing to run outside a private test bus")

    def on_bus(connection, _name):
        global FAKE
        FAKE = Fake(connection)

    def on_name(_connection, bus_name):
        print(f"owned {bus_name}", flush=True)

    def on_stdin(channel, _condition):
        line = channel.readline()
        if line == "":
            loop.quit()
            return False
        if line.strip() and FAKE:
            FAKE.command(line.strip())
        return True

    Gio.bus_own_name(Gio.BusType.SYSTEM, BLUEZ, Gio.BusNameOwnerFlags.NONE, on_bus, on_name,
                     lambda *_: loop.quit())
    GLib.io_add_watch(GLib.IOChannel.unix_new(sys.stdin.fileno()), GLib.IO_IN | GLib.IO_HUP, on_stdin)
    loop.run()


loop = GLib.MainLoop()
if __name__ == "__main__":
    main()
