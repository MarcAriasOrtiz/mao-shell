#!/usr/bin/env python3
"""A fake NetworkManager for integration tests (tests/integration/network-service.sh).

Run only on a private bus that the shell uses as its system bus. It owns
org.freedesktop.NetworkManager and implements the parts of the NetworkManager
D-Bus API that Quickshell.Networking (0.3.2) reads: the manager, Ethernet and
Wi-Fi devices, access points, active connections and connection profiles.

It starts with no devices. Lines read from stdin change its state, as
NetworkManager would; each one prints "done <command>" when handled:

    connectivity <0..4>                  NMConnectivityState (4 = full)
    wireless <true|false>                WirelessEnabled
    wired <iface> <profile>              add a connected Ethernet device
    wired-state <iface> <up|down>        connect or disconnect it
    wifi <iface>                         add a disconnected Wi-Fi device
    ap <iface> <ssid> <strength> [open]  add an access point (strength 0..100)
    password <text>                      the only password networks accept
    refuse <true|false>                  answer connection requests with an error
    strength <ssid> <strength>           change an access point's strength
    join <iface> <ssid>                  connect to a visible access point
    leave <iface>                        disconnect the Wi-Fi device
    remove <iface>                       remove a device
    quit

Connecting takes half a second. Requests print "call <Method>", never their
arguments.
"""

import os
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

NM = "org.freedesktop.NetworkManager"
ROOT = "/org/freedesktop/NetworkManager"
PROPS = "org.freedesktop.DBus.Properties"

# Property signatures per interface (only what Quickshell reads).
INTERFACES = {
    NM: {
        "Connectivity": "u", "ConnectivityCheckAvailable": "b", "ConnectivityCheckEnabled": "b",
        "WirelessEnabled": "b", "WirelessHardwareEnabled": "b",
    },
    NM + ".Device": {
        "DeviceType": "u", "Interface": "s", "HwAddress": "s", "Managed": "b", "State": "u",
        "Autoconnect": "b", "AvailableConnections": "ao", "ActiveConnection": "o",
        "InterfaceFlags": "u",
    },
    NM + ".Device.Wired": {"Speed": "u", "HwAddress": "s"},
    NM + ".Device.Wireless": {
        "LastScan": "x", "WirelessCapabilities": "u", "ActiveAccessPoint": "o", "Mode": "u",
        "HwAddress": "s",
    },
    NM + ".AccessPoint": {
        "Ssid": "ay", "Strength": "y", "Flags": "u", "WpaFlags": "u", "RsnFlags": "u", "Mode": "u",
    },
    NM + ".Connection.Active": {"Connection": "o", "State": "u", "Id": "s", "Type": "s"},
    NM + ".Settings.Connection": {},
}

METHODS = {
    NM: """
    <method name="CheckConnectivity"><arg direction="out" type="u"/></method>
    <method name="GetAllDevices"><arg direction="out" type="ao"/></method>
    <method name="GetDevices"><arg direction="out" type="ao"/></method>
    <method name="ActivateConnection"><arg direction="in" type="o"/><arg direction="in" type="o"/><arg direction="in" type="o"/><arg direction="out" type="o"/></method>
    <method name="AddAndActivateConnection"><arg direction="in" type="a{sa{sv}}"/><arg direction="in" type="o"/><arg direction="in" type="o"/><arg direction="out" type="o"/><arg direction="out" type="o"/></method>
    <signal name="DeviceAdded"><arg type="o"/></signal>
    <signal name="DeviceRemoved"><arg type="o"/></signal>""",
    NM + ".Device": """
    <method name="Disconnect"/>
    <signal name="StateChanged"><arg type="u"/><arg type="u"/><arg type="u"/></signal>""",
    NM + ".Device.Wireless": """
    <method name="GetAllAccessPoints"><arg direction="out" type="ao"/></method>
    <method name="RequestScan"><arg direction="in" type="a{sv}"/></method>
    <signal name="AccessPointAdded"><arg type="o"/></signal>
    <signal name="AccessPointRemoved"><arg type="o"/></signal>""",
    NM + ".Connection.Active": """
    <signal name="StateChanged"><arg type="u"/><arg type="u"/></signal>""",
    NM + ".Settings.Connection": """
    <method name="GetSettings"><arg direction="out" type="a{sa{sv}}"/></method>
    <method name="Delete"/>
    <method name="Update"><arg direction="in" type="a{sa{sv}}"/></method>
    <method name="ClearSecrets"/>
    <signal name="Updated"/>
    <signal name="Removed"/>""",
}

# NetworkManager constants.
TYPE_ETHERNET, TYPE_WIFI = 1, 2
DEV_DISCONNECTED, DEV_ACTIVATED = 30, 100
ACTIVE_ACTIVATED = 2
FLAG_CARRIER = 0x10000
MODE_INFRA = 2


def node_info(iface):
    props = "".join(f'<property name="{n}" type="{t}" access="{"readwrite" if n == "WirelessEnabled" else "read"}"/>'
                    for n, t in INTERFACES[iface].items())
    xml = f'<node><interface name="{iface}">{props}{METHODS.get(iface, "")}</interface></node>'
    return Gio.DBusNodeInfo.new_for_xml(xml).interfaces[0]


class Obj:
    """One exported object with property values per interface."""

    def __init__(self, fake, path, values, handler=None):
        self.fake, self.path, self.values, self.handler = fake, path, values, handler
        self.ids = [fake.conn.register_object(path, node_info(iface), self.on_call, self.on_get, self.on_set)
                    for iface in values]

    def variant(self, iface, name):
        return GLib.Variant(INTERFACES[iface][name], self.values[iface][name])

    def on_get(self, _conn, _sender, _path, iface, name):
        return self.variant(iface, name) if name in self.values.get(iface, {}) else None

    def on_set(self, _conn, _sender, _path, iface, name, value):
        print(f"call Set{name}", flush=True)
        GLib.idle_add(lambda: self.set(iface, **{name: value.unpack()}) and False)
        return True

    def on_call(self, _conn, _sender, _path, iface, method, params, invocation):
        print(f"call {method}", flush=True)
        if method.endswith("ActivateConnection") and self.fake.refuse:
            invocation.return_dbus_error(NM + ".PermissionDenied", "not allowed")
            return
        result = self.handler(iface, method, params.unpack()) if self.handler else None
        invocation.return_value(result)

    def set(self, iface, **changes):
        self.values[iface].update(changes)
        changed = {n: self.variant(iface, n) for n in changes}
        self.fake.conn.emit_signal(None, self.path, PROPS, "PropertiesChanged",
                                   GLib.Variant("(sa{sv}as)", (iface, changed, [])))

    def signal(self, iface, name, signature, args):
        self.fake.conn.emit_signal(None, self.path, iface, name, GLib.Variant(signature, args))

    def remove(self):
        for i in self.ids:
            self.fake.conn.unregister_object(i)


class Fake:
    def __init__(self, conn):
        self.conn = conn
        self.counter = 0
        self.devices = {}    # iface -> Obj
        self.aps = {}        # ssid -> (iface, Obj)
        self.active = {}     # iface -> (active Obj, settings Obj)
        self.profiles = {}   # settings path -> (Obj, data, iface)
        self.password = "correct-password"
        self.refuse = False
        self.manager = Obj(self, ROOT, {NM: {
            "Connectivity": 1, "ConnectivityCheckAvailable": True, "ConnectivityCheckEnabled": True,
            "WirelessEnabled": True, "WirelessHardwareEnabled": True,
        }}, self.on_manager)

    def path(self, kind):
        self.counter += 1
        return f"{ROOT}/{kind}/{self.counter}"

    def on_manager(self, _iface, method, params):
        if method == "ActivateConnection":
            return GLib.Variant("(o)", (self.connect(params[0], params[1]),))
        if method == "AddAndActivateConnection":
            data, dev_path, ap_path = params
            ssid, ap = next((s, o) for s, (_i, o) in self.aps.items() if o.path == ap_path)
            iface = next(i for i, d in self.devices.items() if d.path == dev_path)
            profile = self.settings(ssid, ssid, iface, data.get("802-11-wireless-security", {}).get("psk"))
            return GLib.Variant("(oo)", (profile.path, self.connect(profile.path, dev_path)))
        if method in ("GetAllDevices", "GetDevices"):
            return GLib.Variant("(ao)", ([d.path for d in self.devices.values()],))
        if method == "CheckConnectivity":
            return GLib.Variant("(u)", (self.manager.values[NM]["Connectivity"],))
        return None

    def on_device(self, iface):
        def handler(_dbus_iface, method, _params):
            if method == "Disconnect":
                GLib.idle_add(lambda: self.deactivate(iface, forget=False) and False)
            if method == "GetAllAccessPoints":
                return GLib.Variant("(ao)", ([o.path for i, o in self.aps.values() if i == iface],))
            return None
        return handler

    # Activates a Wi-Fi profile as NetworkManager does: activating, then
    # activated, or failed with "no secrets" when the password is wrong.
    def connect(self, path, dev_path):
        settings, data, iface = self.profiles[path]
        dev = self.devices[iface]
        if iface in self.active:
            self.deactivate(iface, forget=False)
        ssid = bytes(data["802-11-wireless"]["ssid"].unpack()).decode()
        psk = data.get("802-11-wireless-security", {}).get("psk")
        secured = self.aps[ssid][1].values[NM + ".AccessPoint"]["RsnFlags"] != 0
        active = Obj(self, self.path("ActiveConnection"), {NM + ".Connection.Active": {
            "Connection": path, "State": 1, "Id": ssid, "Type": "802-11-wireless"}})
        self.active[iface] = (active, settings)
        dev.set(NM + ".Device", ActiveConnection=active.path, State=40)
        dev.signal(NM + ".Device", "StateChanged", "(uuu)", (40, DEV_DISCONNECTED, 0))

        def finish():
            if self.active.get(iface, (None,))[0] is not active:
                return False
            if secured and (psk is None or psk.unpack() != self.password):
                dev.set(NM + ".Device", State=120)
                dev.signal(NM + ".Device", "StateChanged", "(uuu)", (120, 60, 7))
                active.set(NM + ".Connection.Active", State=4)
                active.signal(NM + ".Connection.Active", "StateChanged", "(uu)", (4, 3))
                self.deactivate(iface, forget=False)
                return False
            active.set(NM + ".Connection.Active", State=ACTIVE_ACTIVATED)
            active.signal(NM + ".Connection.Active", "StateChanged", "(uu)", (ACTIVE_ACTIVATED, 1))
            dev.set(NM + ".Device.Wireless", ActiveAccessPoint=self.aps[ssid][1].path)
            dev.set(NM + ".Device", State=DEV_ACTIVATED)
            dev.signal(NM + ".Device", "StateChanged", "(uuu)", (DEV_ACTIVATED, 40, 0))
            return False

        GLib.timeout_add(500, finish)
        return active.path

    def forget(self, path):
        settings, _data, iface = self.profiles.pop(path)
        if iface in self.active and self.active[iface][1] is settings:
            self.deactivate(iface, forget=False)
        dev = self.devices[iface]
        dev.set(NM + ".Device", AvailableConnections=[
            p for p in dev.values[NM + ".Device"]["AvailableConnections"] if p != path])
        settings.signal(NM + ".Settings.Connection", "Removed", "()", ())
        settings.remove()

    def settings(self, profile, ssid=None, iface=None, psk=None):
        data = {"connection": {"id": GLib.Variant("s", profile),
                               "uuid": GLib.Variant("s", f"00000000-0000-4000-8000-{self.counter:012d}"),
                               "type": GLib.Variant("s", "802-11-wireless" if ssid else "802-3-ethernet")}}
        if ssid:
            data["802-11-wireless"] = {"ssid": GLib.Variant("ay", ssid.encode()),
                                       "mode": GLib.Variant("s", "infrastructure")}
            data["802-11-wireless-security"] = {"key-mgmt": GLib.Variant("s", "wpa-psk")}
            if psk is not None:
                data["802-11-wireless-security"]["psk"] = GLib.Variant("s", psk)

        def handler(_iface, method, params):
            if method == "GetSettings":
                # Secrets are never part of GetSettings.
                return GLib.Variant("(a{sa{sv}})", ({k: {n: v for n, v in s.items() if n != "psk"} for k, s in data.items()},))
            if method == "Delete":
                GLib.idle_add(lambda: self.forget(settings.path) and False)
            if method == "Update":
                new = params[0].get("802-11-wireless-security", {}).get("psk")
                if new is not None:
                    data["802-11-wireless-security"]["psk"] = GLib.Variant("s", new)
                settings.signal(NM + ".Settings.Connection", "Updated", "()", ())
            return None

        settings = Obj(self, self.path("Settings"), {NM + ".Settings.Connection": {}}, handler)
        if iface is not None:
            self.profiles[settings.path] = (settings, data, iface)
            dev = self.devices[iface]
            dev.set(NM + ".Device", AvailableConnections=dev.values[NM + ".Device"]["AvailableConnections"] + [settings.path])
        return settings

    def device(self, iface, kind, extra_iface, extra):
        dev = Obj(self, self.path("Devices"), {
            NM + ".Device": {
                "DeviceType": kind, "Interface": iface, "HwAddress": "02:00:00:00:00:01",
                "Managed": True, "State": DEV_DISCONNECTED, "Autoconnect": True,
                "AvailableConnections": [], "ActiveConnection": "/", "InterfaceFlags": 0,
            },
            extra_iface: extra,
        }, self.on_device(iface))
        self.devices[iface] = dev
        self.manager.signal(NM, "DeviceAdded", "(o)", (dev.path,))
        return dev

    def activate(self, iface, profile, ssid=None):
        dev = self.devices[iface]
        if ssid:
            settings = self.settings(profile, ssid, iface, self.password)
        else:
            settings = self.settings(profile)
            dev.set(NM + ".Device", AvailableConnections=dev.values[NM + ".Device"]["AvailableConnections"] + [settings.path])
        active = Obj(self, self.path("ActiveConnection"), {NM + ".Connection.Active": {
            "Connection": settings.path, "State": ACTIVE_ACTIVATED, "Id": profile,
            "Type": "802-11-wireless" if ssid else "802-3-ethernet"}})
        self.active[iface] = (active, settings)
        if ssid:
            dev.set(NM + ".Device.Wireless", ActiveAccessPoint=self.aps[ssid][1].path)
        dev.set(NM + ".Device", ActiveConnection=active.path, State=DEV_ACTIVATED)
        dev.signal(NM + ".Device", "StateChanged", "(uuu)", (DEV_ACTIVATED, DEV_DISCONNECTED, 0))

    def deactivate(self, iface, forget):
        if iface not in self.active:
            return
        dev = self.devices[iface]
        active, settings = self.active.pop(iface)
        changes = {"ActiveConnection": "/", "State": DEV_DISCONNECTED}
        if forget:
            changes["AvailableConnections"] = [p for p in dev.values[NM + ".Device"]["AvailableConnections"]
                                               if p != settings.path]
        if NM + ".Device.Wireless" in dev.values:
            dev.set(NM + ".Device.Wireless", ActiveAccessPoint="/")
        dev.set(NM + ".Device", **changes)
        dev.signal(NM + ".Device", "StateChanged", "(uuu)", (DEV_DISCONNECTED, DEV_ACTIVATED, 39))
        active.remove()
        if forget:
            settings.signal(NM + ".Settings.Connection", "Removed", "()", ())
            settings.remove()

    def command(self, line):
        cmd, *args = line.split()
        if cmd == "connectivity":
            self.manager.set(NM, Connectivity=int(args[0]))
        elif cmd == "wireless":
            self.manager.set(NM, WirelessEnabled=args[0] == "true")
        elif cmd == "wired":
            iface, profile = args[0], " ".join(args[1:])
            self.device(iface, TYPE_ETHERNET, NM + ".Device.Wired",
                        {"Speed": 1000, "HwAddress": "02:00:00:00:00:01"})
            self.devices[iface].set(NM + ".Device", InterfaceFlags=FLAG_CARRIER)
            self.activate(iface, profile)
        elif cmd == "wired-state":
            iface = args[0]
            if args[1] == "down":
                self.deactivate(iface, forget=True)
            else:
                self.activate(iface, "Wired connection 1")
        elif cmd == "wifi":
            self.device(args[0], TYPE_WIFI, NM + ".Device.Wireless", {
                "LastScan": 0, "WirelessCapabilities": 0x1FF, "ActiveAccessPoint": "/", "Mode": MODE_INFRA,
                "HwAddress": "02:00:00:00:00:02"})
        elif cmd == "ap":
            iface, ssid, strength = args[0], args[1], int(args[2])
            is_open = len(args) > 3 and args[3] == "open"
            ap = Obj(self, self.path("AccessPoint"), {NM + ".AccessPoint": {
                "Ssid": list(ssid.encode()), "Strength": strength, "Flags": 0 if is_open else 1, "WpaFlags": 0,
                "RsnFlags": 0 if is_open else 0x188, "Mode": MODE_INFRA}})
            self.aps[ssid] = (iface, ap)
            self.devices[iface].signal(NM + ".Device.Wireless", "AccessPointAdded", "(o)", (ap.path,))
        elif cmd == "strength":
            self.aps[args[0]][1].set(NM + ".AccessPoint", Strength=int(args[1]))
        elif cmd == "join":
            self.activate(args[0], args[1], ssid=args[1])
        elif cmd == "password":
            self.password = args[0]
        elif cmd == "refuse":
            self.refuse = args[0] == "true"
        elif cmd == "leave":
            self.deactivate(args[0], forget=False)
        elif cmd == "remove":
            dev = self.devices.pop(args[0])
            self.manager.signal(NM, "DeviceRemoved", "(o)", (dev.path,))
            dev.remove()
        elif cmd == "quit":
            loop.quit()
            return
        print(f"done {cmd}", flush=True)


def main():
    # Never on the real system bus: the test sets this only for its own bus.
    address = os.environ.get("DBUS_SYSTEM_BUS_ADDRESS", "")
    if os.environ.get("MAO_SHELL_TEST_PRIVATE_BUS") != "1" or address in (
            "", "unix:path=/run/dbus/system_bus_socket", "unix:path=/var/run/dbus/system_bus_socket"):
        sys.exit("fake_networkmanager.py: refusing to run outside a private test bus")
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

    Gio.bus_own_name(Gio.BusType.SYSTEM, NM, Gio.BusNameOwnerFlags.NONE,
                     on_bus, on_name, lambda *_: loop.quit())
    GLib.io_add_watch(GLib.IOChannel.unix_new(sys.stdin.fileno()), GLib.IO_IN | GLib.IO_HUP, on_stdin)
    loop.run()


loop = GLib.MainLoop()
if __name__ == "__main__":
    main()
