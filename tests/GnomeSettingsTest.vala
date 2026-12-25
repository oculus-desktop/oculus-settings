/*
 * SPDX-License-Identifier: GPL-2.0-or-later
 * SPDX-FileCopyrightText: 2026 Oculus Desktop Project
 */

/* org.gnome.Settings as GNOME apps call it, passed on to a stand-in for our app, on a private bus */

const string APP_ID = "com.oculusdesktop.settings";

string address;
DBusConnection service;
DBusConnection caller;
/* "Method arguments" of what reached our app */
GenericArray<string> opened;
MainLoop? waiting = null;

DBusConnection connect_to_bus () throws Error {
    return new DBusConnection.for_address_sync (address,
        DBusConnectionFlags.AUTHENTICATION_CLIENT | DBusConnectionFlags.MESSAGE_BUS_CONNECTION);
}

[DBus (name = "org.freedesktop.Application")]
class FakeApp : Object {
    private void record (string call) {
        opened.add (call);
        if (waiting != null) {
            waiting.quit ();
        }
    }

    public void activate (HashTable<string, Variant> platform_data) throws DBusError, IOError {
        record ("Activate %u".printf (platform_data.size ()));
    }

    public void open (string[] uris, HashTable<string, Variant> platform_data) throws DBusError, IOError {
        record ("Open %s %u".printf (string.joinv (",", uris), platform_data.size ()));
    }
}

void settle (uint milliseconds) {
    var loop = new MainLoop ();
    Timeout.add (milliseconds, () => {
        loop.quit ();
        return Source.REMOVE;
    });
    loop.run ();
}

/* Calls `method` as a GNOME app would and returns what reached ours, or null if nothing did */
string? call_settings (string iface, string method, Variant parameters) {
    opened.remove_range (0, opened.length);
    caller.call.begin (Switchboard.GnomeSettings.BUS_NAME, "/org/gnome/Settings", iface, method, parameters,
                       null, DBusCallFlags.NONE, -1, null, (object, result) => {
        try {
            caller.call.end (result);
        } catch (Error e) {
            error ("%s", e.message);
        }
    });
    waiting = new MainLoop ();
    var timeout = Timeout.add (500, () => {
        waiting.quit ();
        return Source.CONTINUE;
    });
    waiting.run ();
    Source.remove (timeout);
    waiting = null;
    return opened.length == 0 ? null : opened[0];
}

Variant launch_panel (string panel) {
    var arguments = new Variant.variant (new Variant ("(s@av)", panel, new Variant.array (VariantType.VARIANT, {})));
    var platform = new VariantBuilder (VariantType.VARDICT);
    platform.add ("{sv}", "activation-token", new Variant.string ("token"));
    return new Variant ("(s@av@a{sv})", "launch-panel",
                        new Variant.array (VariantType.VARIANT, { arguments }), platform.end ());
}

void test_panels () {
    string[,] panels = {
        { "wifi", "network" }, { "network", "network" }, { "background", "desktop/appearance/wallpaper" },
        { "datetime", "time" }, { "user-accounts", "accounts" }, { "printers", "printer" },
        { "info-overview", "about" }, { "screen", "security/locking" }, { "online-accounts", "accounts/online" }
    };
    for (var i = 0; i < panels.length[0]; i++) {
        var got = call_settings ("org.gtk.Actions", "Activate", launch_panel (panels[i, 0]));
        assert_cmpstr (got, CompareOperator.EQ, "Open settings://%s 1".printf (panels[i, 1]));
    }

    /* The same through the interface a D-Bus activated desktop file uses */
    assert_cmpstr (call_settings ("org.freedesktop.Application", "ActivateAction", launch_panel ("sound")), CompareOperator.EQ, "Open settings://sound 1");
}

void test_unknown_panel () {
    /* The main view rather than nothing */
    assert_cmpstr (call_settings ("org.gtk.Actions", "Activate", launch_panel ("nonsense")), CompareOperator.EQ, "Activate 1");
    var empty = new VariantBuilder (VariantType.VARDICT);
    assert_cmpstr (call_settings ("org.freedesktop.Application", "Activate", new Variant ("(@a{sv})", empty.end ())), CompareOperator.EQ, "Activate 0");
}

void test_unsupported_action () {
    var platform = new VariantBuilder (VariantType.VARDICT);
    Test.expect_message ("switchboard", LogLevelFlags.LEVEL_WARNING, "*Unsupported action*");
    assert_null (call_settings ("org.gtk.Actions", "Activate", new Variant ("(s@av@a{sv})", "quit",
                  new Variant.array (VariantType.VARIANT, {}), platform.end ())));
    Test.assert_expected_messages ();
}

int main (string[] args) {
    Test.init (ref args);
    Log.set_always_fatal (LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_CRITICAL);

    Subprocess bus;
    try {
        bus = new Subprocess.newv ({ "dbus-daemon", "--session", "--nofork", "--print-address" },
                                   SubprocessFlags.STDOUT_PIPE);
        address = new DataInputStream (bus.get_stdout_pipe ()).read_line ();
    } catch (Error e) {
        return 77;
    }

    opened = new GenericArray<string> ();
    try {
        service = connect_to_bus ();
        caller = connect_to_bus ();
        var app = connect_to_bus ();
        app.register_object ("/com/oculusdesktop/settings", new FakeApp ());
        app.call_sync ("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "RequestName",
                       new Variant ("(su)", APP_ID, 0), null, DBusCallFlags.NONE, -1);
        Switchboard.GnomeSettings.register (service, APP_ID);
    } catch (Error e) {
        error ("%s", e.message);
    }

    settle (300);
    Test.add_func ("/gnome-settings/panels", test_panels);
    Test.add_func ("/gnome-settings/unknown", test_unknown_panel);
    Test.add_func ("/gnome-settings/unsupported", test_unsupported_action);
    var status = Test.run ();
    bus.force_exit ();
    return status;
}
