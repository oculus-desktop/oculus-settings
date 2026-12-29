/*
 * SPDX-License-Identifier: LGPL-2.1-or-later
 * SPDX-FileCopyrightText: 2026 Oculus Desktop
 */

/*
 * GNOME apps open a settings page by calling "launch-panel" on org.gnome.Settings. We answer it so they work
 * unpatched. Each call is passed on to our own org.freedesktop.Application together with the caller's activation
 * token, so GTK raises the window as it does for any other launch.
 */
namespace Switchboard.GnomeSettings {
    public const string BUS_NAME = "org.gnome.Settings";
    private const string OBJECT_PATH = "/org/gnome/Settings";

    public void register (DBusConnection connection, string app_id) throws IOError {
        connection.register_object (OBJECT_PATH, new Actions (connection, app_id));
        connection.register_object (OBJECT_PATH, new Application (connection, app_id));
        Bus.own_name_on_connection (connection, BUS_NAME, BusNameOwnerFlags.NONE);
    }

    // System Settings was com.oculusdesktop.settings: what still calls or activates that name reaches us // orbylis-keep
    public const string OLD_NAME = "com.oculusdesktop.settings"; // orbylis-keep

    public void register_old_name (DBusConnection connection, string app_id) throws IOError {
        connection.register_object ("/com/oculusdesktop/settings", new Renamed (connection, app_id)); // orbylis-keep
        Bus.own_name_on_connection (connection, OLD_NAME, BusNameOwnerFlags.NONE);
    }

    // gnome-control-center panel names to our settings:// paths. An unknown panel opens the main view.
    private string? path_for_panel (string panel) {
        switch (panel) {
            case "about":
            case "info-overview":
            case "system": return "about";
            case "applications": return "applications";
            case "background": return "desktop/appearance/wallpaper";
            case "bluetooth": return "network/bluetooth";
            case "datetime": return "time";
            case "default-apps": return "applications/defaults";
            case "display": return "display";
            case "keyboard": return "input/keyboard";
            case "location": return "security/privacy/location";
            case "mouse": return "input/pointer";
            case "multitasking": return "desktop/multitasking";
            case "network":
            case "wifi": return "network";
            case "notifications": return "notifications";
            case "online-accounts": return "accounts/online";
            case "power": return "power";
            case "printers": return "printer";
            case "privacy": return "security/privacy";
            case "region": return "language";
            case "screen": return "security/locking";
            case "sharing": return "network/share";
            case "sound": return "sound";
            case "users":
            case "user-accounts": return "accounts";
            case "wacom": return "input/wacom";
            case "wellbeing": return "parental-controls";
            default: return null;
        }
    }

    // "launch-panel" takes one (sav): the panel name and its arguments, which we have no use for
    private void launch (
        DBusConnection connection, string app_id, string action,
        Variant[] parameter, HashTable<string, Variant> platform_data
    ) {
        if (action != "launch-panel" || parameter.length != 1 || !parameter[0].is_of_type (new VariantType ("(sav)"))) {
            warning ("Unsupported action on %s: %s", BUS_NAME, action);
            return;
        }

        var path = path_for_panel (parameter[0].get_child_value (0).get_string ());
        open (connection, app_id, path, platform_data);
    }

    private void open (DBusConnection connection, string app_id, string? path, HashTable<string, Variant> platform_data) {
        var data = new VariantBuilder (VariantType.VARDICT);
        foreach (unowned var key in platform_data.get_keys ()) {
            data.add ("{sv}", key, platform_data[key]);
        }

        Variant parameters;
        if (path == null) {
            parameters = new Variant ("(@a{sv})", data.end ());
        } else {
            string[] uris = { "settings://" + path };
            parameters = new Variant ("(^as@a{sv})", uris, data.end ());
        }

        connection.call.begin (
            app_id, "/" + app_id.replace (".", "/"), "org.freedesktop.Application",
            path == null ? "Activate" : "Open",
            parameters, null, DBusCallFlags.NONE, -1, null,
            (obj, res) => {
                try {
                    connection.call.end (res);
                } catch (Error e) {
                    warning ("Could not open %s: %s", path ?? "System Settings", e.message);
                }
            }
        );
    }

    [DBus (name = "org.gtk.Actions")]
    private class Actions : Object {
        private DBusConnection connection;
        private string app_id;

        public Actions (DBusConnection connection, string app_id) {
            this.connection = connection;
            this.app_id = app_id;
        }

        public void activate (
            string action_name, Variant[] parameter, HashTable<string, Variant> platform_data
        ) throws DBusError, IOError {
            launch (connection, app_id, action_name, parameter, platform_data);
        }
    }

    // The old name's org.freedesktop.Application, passed on as it came
    [DBus (name = "org.freedesktop.Application")]
    private class Renamed : Object {
        private DBusConnection connection;
        private string app_id;

        public Renamed (DBusConnection connection, string app_id) {
            this.connection = connection;
            this.app_id = app_id;
        }

        public void activate (HashTable<string, Variant> platform_data) throws DBusError, IOError {
            forward ("Activate", new Variant ("(@a{sv})", dictionary (platform_data)));
        }

        public void open (string[] uris, HashTable<string, Variant> platform_data) throws DBusError, IOError {
            forward ("Open", new Variant ("(^as@a{sv})", uris, dictionary (platform_data)));
        }

        public void activate_action (
            string action_name, Variant[] parameter, HashTable<string, Variant> platform_data
        ) throws DBusError, IOError {
            var values = new VariantBuilder (new VariantType ("av"));
            foreach (unowned var value in parameter) {
                values.add ("v", value);
            }

            forward ("ActivateAction", new Variant ("(s@av@a{sv})", action_name, values.end (), dictionary (platform_data)));
        }

        private Variant dictionary (HashTable<string, Variant> platform_data) {
            var data = new VariantBuilder (VariantType.VARDICT);
            foreach (unowned var key in platform_data.get_keys ()) {
                data.add ("{sv}", key, platform_data[key]);
            }

            return data.end ();
        }

        private void forward (string method, Variant parameters) {
            connection.call.begin (
                app_id, "/" + app_id.replace (".", "/"), "org.freedesktop.Application", method,
                parameters, null, DBusCallFlags.NONE, -1, null,
                (obj, res) => {
                    try {
                        connection.call.end (res);
                    } catch (Error e) {
                        warning ("Could not pass %s on to System Settings: %s", method, e.message);
                    }
                }
            );
        }
    }

    // How a D-Bus activatable gnome-control-center desktop file is launched
    [DBus (name = "org.freedesktop.Application")]
    private class Application : Object {
        private DBusConnection connection;
        private string app_id;

        public Application (DBusConnection connection, string app_id) {
            this.connection = connection;
            this.app_id = app_id;
        }

        public void activate (HashTable<string, Variant> platform_data) throws DBusError, IOError {
            open (connection, app_id, null, platform_data);
        }

        public void activate_action (
            string action_name, Variant[] parameter, HashTable<string, Variant> platform_data
        ) throws DBusError, IOError {
            launch (connection, app_id, action_name, parameter, platform_data);
        }
    }
}
