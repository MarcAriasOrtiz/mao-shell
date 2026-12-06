#!/usr/bin/env python3
"""A fake system tray item (StatusNotifierItem with a com.canonical.dbusmenu
menu) for integration tests (tests/integration/tray-service.sh) and
scripts/run-nested.sh --fake-tray.

Usage: fake_tray_item.py <name> [icon|pixmap]. Run only on a private session
bus. It owns org.kde.StatusNotifierItem-<pid>-1 and registers with the
StatusNotifierWatcher whenever one appears, as applications do. "pixmap" gives
it pixel data instead of an icon name.

Every call it receives is printed as "call <Method> <args>", and every menu
event as "event <id> <event>", so a test can check that a request reached it.
Lines read from stdin change its state, as the application would:

    status Passive|Active|NeedsAttention
    title <text>
    tooltip <title>|<description>
    icon <icon name>
    onlymenu true|false
    menu <label of entry 1>          renames the first entry (LayoutUpdated)
    quit

Menu: 1 "_Open", 2 "Mute" (checkbox), 3 separator, 4 "More" (5 "Option A",
6 "Disabled", disabled), 7 "Quit".
"""

import os
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

ITEM_PATH = "/StatusNotifierItem"
MENU_PATH = "/MenuBar"
ITEM = "org.kde.StatusNotifierItem"
MENU = "com.canonical.dbusmenu"
WATCHER = "org.kde.StatusNotifierWatcher"

XML = """
<node>
  <interface name="org.kde.StatusNotifierItem">
    <method name="Activate"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
    <method name="SecondaryActivate"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
    <method name="ContextMenu"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
    <method name="Scroll"><arg type="i" direction="in"/><arg type="s" direction="in"/></method>
    <signal name="NewTitle"/>
    <signal name="NewIcon"/>
    <signal name="NewAttentionIcon"/>
    <signal name="NewOverlayIcon"/>
    <signal name="NewToolTip"/>
    <signal name="NewStatus"><arg type="s"/></signal>
    <property name="Category" type="s" access="read"/>
    <property name="Id" type="s" access="read"/>
    <property name="Title" type="s" access="read"/>
    <property name="Status" type="s" access="read"/>
    <property name="WindowId" type="i" access="read"/>
    <property name="IconThemePath" type="s" access="read"/>
    <property name="IconName" type="s" access="read"/>
    <property name="IconPixmap" type="a(iiay)" access="read"/>
    <property name="OverlayIconName" type="s" access="read"/>
    <property name="OverlayIconPixmap" type="a(iiay)" access="read"/>
    <property name="AttentionIconName" type="s" access="read"/>
    <property name="AttentionIconPixmap" type="a(iiay)" access="read"/>
    <property name="ToolTip" type="(sa(iiay)ss)" access="read"/>
    <property name="ItemIsMenu" type="b" access="read"/>
    <property name="Menu" type="o" access="read"/>
  </interface>
  <interface name="com.canonical.dbusmenu">
    <method name="GetLayout">
      <arg type="i" direction="in"/><arg type="i" direction="in"/><arg type="as" direction="in"/>
      <arg type="u" direction="out"/><arg type="(ia{sv}av)" direction="out"/>
    </method>
    <method name="GetGroupProperties">
      <arg type="ai" direction="in"/><arg type="as" direction="in"/>
      <arg type="a(ia{sv})" direction="out"/>
    </method>
    <method name="GetProperty">
      <arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="out"/>
    </method>
    <method name="Event">
      <arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="in"/><arg type="u" direction="in"/>
    </method>
    <method name="EventGroup">
      <arg type="a(isvu)" direction="in"/><arg type="ai" direction="out"/>
    </method>
    <method name="AboutToShow"><arg type="i" direction="in"/><arg type="b" direction="out"/></method>
    <method name="AboutToShowGroup">
      <arg type="ai" direction="in"/><arg type="ai" direction="out"/><arg type="ai" direction="out"/>
    </method>
    <signal name="ItemsPropertiesUpdated"><arg type="a(ia{sv})"/><arg type="a(ias)"/></signal>
    <signal name="LayoutUpdated"><arg type="u"/><arg type="i"/></signal>
    <signal name="ItemActivationRequested"><arg type="i"/><arg type="u"/></signal>
    <property name="Version" type="u" access="read"/>
    <property name="TextDirection" type="s" access="read"/>
    <property name="Status" type="s" access="read"/>
    <property name="IconThemePath" type="as" access="read"/>
  </interface>
</node>
"""


def pixmap():
    """A 22x22 ARGB32 (network byte order) disc."""
    size, data = 22, bytearray()
    for y in range(size):
        for x in range(size):
            inside = (x - 10.5) ** 2 + (y - 10.5) ** 2 <= 100
            data += bytes((255, 230, 120, 40)) if inside else bytes(4)
    return [(size, size, bytes(data))]


class Item:
    def __init__(self, name, kind):
        self.name = name
        self.kind = kind
        self.status = "Active"
        self.title = f"Test {name}"
        self.tooltip = (f"Test {name}", "")
        self.icon = "" if kind == "pixmap" else "audio-volume-high"
        self.only_menu = False
        self.muted = False
        self.first = "_Open"
        self.revision = 1
        self.connection = None
        self.service = ""

    # --- StatusNotifierItem

    def props(self):
        return {
            "Category": GLib.Variant("s", "ApplicationStatus"),
            "Id": GLib.Variant("s", f"mao-test-{self.name}"),
            "Title": GLib.Variant("s", self.title),
            "Status": GLib.Variant("s", self.status),
            "WindowId": GLib.Variant("i", 0),
            "IconThemePath": GLib.Variant("s", ""),
            "IconName": GLib.Variant("s", self.icon),
            "IconPixmap": GLib.Variant("a(iiay)", pixmap() if self.kind == "pixmap" else []),
            "OverlayIconName": GLib.Variant("s", ""),
            "OverlayIconPixmap": GLib.Variant("a(iiay)", []),
            "AttentionIconName": GLib.Variant("s", ""),
            "AttentionIconPixmap": GLib.Variant("a(iiay)", []),
            "ToolTip": GLib.Variant("(sa(iiay)ss)", ("", [], self.tooltip[0], self.tooltip[1])),
            "ItemIsMenu": GLib.Variant("b", self.only_menu),
            "Menu": GLib.Variant("o", MENU_PATH),
        }

    def signal(self, iface, name, params=None):
        self.connection.emit_signal(None, ITEM_PATH if iface == ITEM else MENU_PATH, iface, name, params)

    # --- dbusmenu

    def entries(self):
        return {
            0: ({"children-display": GLib.Variant("s", "submenu")}, [1, 2, 3, 4, 7]),
            1: ({"label": GLib.Variant("s", self.first), "icon-name": GLib.Variant("s", "document-open")}, []),
            2: ({"label": GLib.Variant("s", "Mute"), "toggle-type": GLib.Variant("s", "checkmark"),
                 "toggle-state": GLib.Variant("i", 1 if self.muted else 0)}, []),
            3: ({"type": GLib.Variant("s", "separator")}, []),
            4: ({"label": GLib.Variant("s", "More"), "children-display": GLib.Variant("s", "submenu")}, [5, 6]),
            5: ({"label": GLib.Variant("s", "Option A")}, []),
            6: ({"label": GLib.Variant("s", "Disabled"), "enabled": GLib.Variant("b", False)}, []),
            7: ({"label": GLib.Variant("s", "Quit")}, []),
        }

    def layout(self, node, depth):
        entries = self.entries()
        props, children = entries[node]
        nested = []
        if depth != 0:
            for child in children:
                nested.append(GLib.Variant("(ia{sv}av)", self.layout(child, depth - 1)))
        return (node, props, nested)

    def on_call(self, _conn, _sender, _path, iface, method, params, invocation):
        args = params.unpack()
        if iface == ITEM:
            print(f"call {method} {' '.join(str(a) for a in args)}", flush=True)
            invocation.return_value(None)
            return
        if method == "GetLayout":
            parent, depth, _names = args
            if parent not in self.entries():
                invocation.return_dbus_error("com.canonical.dbusmenu.Error", "no such item")
                return
            invocation.return_value(GLib.Variant("(u(ia{sv}av))", (self.revision, self.layout(parent, depth))))
        elif method == "GetGroupProperties":
            ids, _names = args
            entries = self.entries()
            found = [(i, entries[i][0]) for i in (ids or entries.keys()) if i in entries]
            invocation.return_value(GLib.Variant("(a(ia{sv}))", (found,)))
        elif method == "GetProperty":
            node, name = args
            value = self.entries().get(node, ({}, []))[0].get(name)
            if value is None:
                invocation.return_dbus_error("com.canonical.dbusmenu.Error", "no such property")
            else:
                invocation.return_value(GLib.Variant("(v)", (value,)))
        elif method == "Event":
            self.event(args[0], args[1])
            invocation.return_value(None)
        elif method == "EventGroup":
            for node, event, _data, _time in args[0]:
                self.event(node, event)
            invocation.return_value(GLib.Variant("(ai)", ([],)))
        elif method == "AboutToShow":
            invocation.return_value(GLib.Variant("(b)", (False,)))
        elif method == "AboutToShowGroup":
            invocation.return_value(GLib.Variant("(aiai)", ([], [])))
        else:
            invocation.return_value(None)

    def event(self, node, event):
        print(f"event {node} {event}", flush=True)
        if node == 2 and event == "clicked":
            self.muted = not self.muted
            self.signal(MENU, "ItemsPropertiesUpdated", GLib.Variant(
                "(a(ia{sv})a(ias))", ([(2, {"toggle-state": GLib.Variant("i", 1 if self.muted else 0)})], [])))

    def on_get(self, _conn, _sender, _path, iface, prop):
        if iface == MENU:
            return {
                "Version": GLib.Variant("u", 3),
                "TextDirection": GLib.Variant("s", "ltr"),
                "Status": GLib.Variant("s", "normal"),
                "IconThemePath": GLib.Variant("as", []),
            }.get(prop)
        return self.props().get(prop)

    # --- watcher

    def register(self, connection, _name, _owner):
        connection.call(WATCHER, "/StatusNotifierWatcher", WATCHER, "RegisterStatusNotifierItem",
                        GLib.Variant("(s)", (self.service,)), None, Gio.DBusCallFlags.NONE, 5000, None,
                        self.registered)

    def registered(self, connection, result):
        try:
            connection.call_finish(result)
            print("registered", flush=True)
        except GLib.Error as error:
            print(f"register failed: {error.message}", flush=True)

    # --- commands

    def on_stdin(self, channel, _condition):
        line = channel.readline()
        if line == "":
            loop.quit()
            return False
        command, _, rest = line.strip().partition(" ")
        if command == "status":
            self.status = rest
            self.signal(ITEM, "NewStatus", GLib.Variant("(s)", (rest,)))
        elif command == "title":
            self.title = rest
            self.signal(ITEM, "NewTitle")
        elif command == "tooltip":
            title, _, description = rest.partition("|")
            self.tooltip = (title, description)
            self.signal(ITEM, "NewToolTip")
        elif command == "icon":
            self.icon = rest
            self.signal(ITEM, "NewIcon")
        elif command == "onlymenu":
            self.only_menu = rest == "true"
        elif command == "menu":
            self.first = rest
            self.revision += 1
            self.signal(MENU, "LayoutUpdated", GLib.Variant("(ui)", (self.revision, 0)))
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
        sys.exit("fake_tray_item.py: refusing to run outside a private test bus")
    item = Item(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "icon")
    item.service = f"org.kde.StatusNotifierItem-{os.getpid()}-1"
    info = Gio.DBusNodeInfo.new_for_xml(XML)

    def on_bus(connection, _name):
        item.connection = connection
        connection.register_object(ITEM_PATH, info.lookup_interface(ITEM), item.on_call, item.on_get, None)
        connection.register_object(MENU_PATH, info.lookup_interface(MENU), item.on_call, item.on_get, None)

    def on_name(connection, bus_name):
        print(f"owned {bus_name}", flush=True)
        Gio.bus_watch_name_on_connection(connection, WATCHER, Gio.BusNameWatcherFlags.NONE, item.register, None)

    Gio.bus_own_name(Gio.BusType.SESSION, item.service, Gio.BusNameOwnerFlags.NONE,
                     on_bus, on_name, lambda *_: loop.quit())
    channel = GLib.IOChannel.unix_new(sys.stdin.fileno())
    GLib.io_add_watch(channel, GLib.IO_IN | GLib.IO_HUP, item.on_stdin)
    loop.run()


loop = GLib.MainLoop()
if __name__ == "__main__":
    main()
