#!/usr/bin/env python3
"""Export an isolated synthetic PPD service for the Wayland runner."""

import os
import sys

from gi.repository import Gio, GLib


if os.environ.get("OZIRO_PRIVATE_BUS") != "1" or not os.environ.get("DBUS_SESSION_BUS_ADDRESS"):
    sys.exit("Use the disposable session bus")

SERVICE = "org.freedesktop.UPower.PowerProfiles"
PATH = "/org/freedesktop/UPower/PowerProfiles"
loop = GLib.MainLoop()
state = {"profile": "balanced"}
node = Gio.DBusNodeInfo.new_for_xml(f"""<node>
  <interface name="{SERVICE}">
    <property name="ActiveProfile" type="s" access="readwrite"/>
    <property name="Profiles" type="aa{{sv}}" access="read"/>
  </interface>
</node>""")


def get_property(_connection, _sender, _path, _interface, name):
    if name == "ActiveProfile":
        return GLib.Variant("s", state["profile"])
    return GLib.Variant("aa{sv}", [
        {"Profile": GLib.Variant("s", mode), "PlatformDriver": GLib.Variant("s", "fixture")}
        for mode in ("balanced", "power-saver")
    ])


def set_property(_connection, _sender, _path, _interface, name, value):
    if name != "ActiveProfile" or value.unpack() not in ("balanced", "power-saver"):
        return False
    state["profile"] = value.unpack()
    return True


bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.register_object(PATH, node.interfaces[0], None, get_property, set_property)
Gio.bus_own_name_on_connection(bus, SERVICE, Gio.BusNameOwnerFlags.NONE, None, None)
loop.run()
