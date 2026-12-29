/*
 * SPDX-License-Identifier: GPL-2.0-or-later
 * SPDX-FileCopyrightText: 2026 Oculus Desktop Project
 */

/* org.gnome.Settings as GNOME apps call it, passed on to a stand-in for our app, on a private bus */

const string APP_ID = "org.orbylis.settings";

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

    public void activate_action (
        string action_name, Variant[] parameter, HashTable<string, Variant> platform_data
    ) throws DBusError, IOError {
        record ("ActivateAction %s %d %u".printf (action_name, parameter.length, platform_data.size ()));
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
            ((DBusConnection) object).call.end (result);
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

/* What still calls System Settings by its old name reaches the app, method for method */
void test_old_name () {
    var data = new VariantBuilder (VariantType.VARDICT);
    data.add ("{sv}", "activation-token", new Variant.string ("token"));
    var platform = data.end ();
    string[] uris = { "settings://sound" };
    Variant[] values = { new Variant.variant (new Variant.string ("x")) };

    assert_cmpstr (call_old_name ("Activate", new Variant ("(@a{sv})", platform)), CompareOperator.EQ, "Activate 1");
    assert_cmpstr (call_old_name ("Open", new Variant ("(^as@a{sv})", uris, platform)), CompareOperator.EQ, "Open settings://sound 1");
    assert_cmpstr (
        call_old_name ("ActivateAction", new Variant ("(s@av@a{sv})", "about", new Variant.array (VariantType.VARIANT, values), platform)),
        CompareOperator.EQ, "ActivateAction about 1 1"
    );
}

string? call_old_name (string method, Variant parameters) {
    opened.remove_range (0, opened.length);
    caller.call.begin (Switchboard.GnomeSettings.OLD_NAME, "/com/oculusdesktop/settings", "org.freedesktop.Application", // orbylis-keep
                       method, parameters, null, DBusCallFlags.NONE, -1, null, (object, result) => {
        try {
            ((DBusConnection) object).call.end (result);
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

// Our app's stand-in, the org.gnome.Settings service and the GNOME app calling it, each on a new connection
class Fixture {
    private unowned TestFunc body;
    private DBusConnection? app = null;

    public Fixture (TestFunc body) {
        this.body = body;
    }

    public void set_up () {
        opened = new GenericArray<string> ();
        try {
            service = connect_to_bus ();
            caller = connect_to_bus ();
            app = connect_to_bus ();
            app.register_object ("/org/orbylis/settings", new FakeApp ());
            app.call_sync ("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "RequestName",
                           new Variant ("(su)", APP_ID, 0), null, DBusCallFlags.NONE, -1);
            Switchboard.GnomeSettings.register (service, APP_ID);
            Switchboard.GnomeSettings.register_old_name (service, APP_ID);
        } catch (Error e) {
            error ("%s", e.message);
        }
        settle (300);
    }

    public void run () {
        body ();
    }

    // GLib also calls this when it frees a case that never ran
    public void tear_down () {
        if (app == null) {
            return;
        }
        // Replies still on their way belong to this case
        settle (100);
        try {
            caller.close_sync ();
            service.close_sync ();
            app.close_sync ();
        } catch (Error e) {
            error ("%s", e.message);
        }
        app = null;
    }
}

GenericArray<Fixture> fixtures;

void add (TestSuite suite, string name, TestFunc body) {
    var fixture = new Fixture (body);
    fixtures.add (fixture);
    suite.add (new TestCase (name, fixture.set_up, (TestFixtureFunc) fixture.run, fixture.tear_down));
}

int main (string[] args) {
    Test.init (ref args);
    Log.set_always_fatal (LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_CRITICAL);

    if (Environment.find_program_in_path ("dbus-daemon") == null) {
        return 77;
    }
    var test_bus = new TestDBus (TestDBusFlags.NONE);
    test_bus.up ();
    address = test_bus.get_bus_address ();

    fixtures = new GenericArray<Fixture> ();
    var suite = new TestSuite ("gnome-settings");
    add (suite, "panels", test_panels);
    add (suite, "unknown", test_unknown_panel);
    add (suite, "unsupported", test_unsupported_action);
    add (suite, "old-name", test_old_name);
    TestSuite.get_root ().add_suite ((owned) suite);
    var status = Test.run ();
    test_bus.stop ();
    return status;
}
