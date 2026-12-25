/*
 * SPDX-License-Identifier: LGPL-2.1-or-later
 * SPDX-FileCopyrightText: 2026 Oculus Desktop Project
 */

/* System Settings with plugs of the test's own: the categories, opening pages and settings:// links, and search.
 * It runs on a private session bus with temporary XDG folders, and loads no installed plug. */

[CCode (cname = "g_assert_cmpint", cheader_filename = "glib.h")]
extern void assert_cmpint64 (int64 n1, CompareOperator cmp, int64 n2);

public class FakePlug : Switchboard.Plug {
    public string events = "";
    private Gee.TreeMap<string, string> results = new Gee.TreeMap<string, string> ();
    private Gtk.Widget? widget = null;

    public FakePlug (Switchboard.Plug.Category category, string name, string[] settings, string[] found) {
        var supported = new Gee.TreeMap<string, string?> (null, null);
        for (var i = 0; i < settings.length; i += 2) {
            supported.set (settings[i], settings[i + 1] == "" ? null : settings[i + 1]);
        }
        Object (category: category, code_name: "test." + name.down (), display_name: name,
                description: "About " + name, icon: "preferences-other", supported_settings: supported);
        for (var i = 0; i < found.length; i += 2) {
            results.set (found[i], found[i + 1]);
        }
    }

    public override Gtk.Widget get_widget () {
        if (widget == null) {
            widget = new Gtk.Label (display_name + " page");
        }
        return widget;
    }

    public override void shown () {
        events += "shown;";
    }

    public override void hidden () {
        events += "hidden;";
    }

    public override void search_callback (string location) {
        events += "location " + location + ";";
    }

    public override async Gee.TreeMap<string, string> search (string search) {
        return results;
    }
}

private delegate bool Condition ();

private Switchboard.SwitchboardApp app;
private Gtk.Window window;
private Adw.NavigationView navigation;
private FakePlug network;
private FakePlug about;
private FakePlug displays;

private void wait_for (Condition condition) {
    var deadline = get_monotonic_time () + 10 * TimeSpan.SECOND;
    while (!condition ()) {
        assert_cmpint64 (get_monotonic_time (), CompareOperator.LT, deadline);
        if (!MainContext.default ().iteration (false)) {
            Thread.usleep (1000);
        }
    }
}

private void collect (Gtk.Widget widget, Type type, GenericArray<Gtk.Widget> found) {
    if (widget.get_type ().is_a (type)) {
        found.add (widget);
    }
    for (var child = widget.get_first_child (); child != null; child = child.get_next_sibling ()) {
        collect (child, type, found);
    }
}

private GenericArray<Gtk.Widget> all (Gtk.Widget root, Type type) {
    var found = new GenericArray<Gtk.Widget> ();
    collect (root, type, found);
    return found;
}

private bool has_label (Gtk.Widget root, string text) {
    var labels = all (root, typeof (Gtk.Label));
    for (var i = 0; i < labels.length; i++) {
        if (((Gtk.Label) labels[i]).label == text) {
            return true;
        }
    }
    return false;
}

private string page_title () {
    return navigation.visible_page.title;
}

private void go_back () {
    app.activate_action ("back", null);
    wait_for (() => page_title () == "All Settings");
}

private Gtk.SearchEntry search_entry () {
    return (Gtk.SearchEntry) all (window, typeof (Gtk.SearchEntry))[0];
}

/* The search results that the filter lets through, in the order they are listed */
private string[] results () {
    var view = (Switchboard.SearchView) all (window, typeof (Switchboard.SearchView))[0];
    var list = (Gtk.ListBox) view.child;
    string[] found = {};
    for (var i = 0; list.get_row_at_index (i) != null; i++) {
        var row = list.get_row_at_index (i);
        if (row.get_child_visible ()) {
            var labels = all (row, typeof (Gtk.Label));
            found += ((Gtk.Label) labels[0]).get_text ();
        }
    }
    return found;
}

private void test_no_plugs () {
    var view = new Switchboard.CategoryView ();
    var host = new Gtk.Window () { child = view };
    host.present ();
    assert_true (has_label (view, "No Settings Found"));
    assert_false (((Gtk.SearchEntry) all (view, typeof (Gtk.SearchEntry))[0]).sensitive);
    host.destroy ();
}

private void test_load_missing_plug () {
    Test.expect_message ("switchboard", LogLevelFlags.LEVEL_CRITICAL, "*no-such-plug*");
    assert_null (Switchboard.PlugsManager.load_plug ("hardware/no-such-plug.so"));
    Test.assert_expected_messages ();
}

private void test_start () {
    var manager = Switchboard.PlugsManager.get_default ();
    var added = 0;
    var handler = manager.plug_added.connect (() => added++);

    network = new FakePlug (NETWORK, "Network", { "network", "", "network/share", "share" },
        { "Network → Proxy", "share", "Network → Firewall", "" });
    about = new FakePlug (SYSTEM, "About", { "about", "", "about/os", "os" }, {});
    displays = new FakePlug (HARDWARE, "Displays", { "display", "" }, {});
    manager.register_plug (network);
    manager.register_plug (about);
    manager.register_plug (displays);
    /* The same plug is listed once */
    manager.register_plug (displays);
    assert_cmpint (added, CompareOperator.EQ, 3);
    assert_true (manager.has_plugs ());
    assert_cmpint (manager.get_plugs ().size, CompareOperator.EQ, 3);
    manager.disconnect (handler);

    new Settings ("io.elementary.settings").set_int ("window-width", 900);
    try {
        app.register ();
    } catch (Error e) {
        error (e.message);
    }
    app.activate ();
    window = app.get_windows ().data;
    navigation = (Adw.NavigationView) window.child;
    assert_cmpstr (window.title, CompareOperator.EQ, "System Settings");
    assert_cmpstr (page_title (), CompareOperator.EQ, "All Settings");
    assert_cmpint (window.default_width, CompareOperator.EQ, 900);
    var handler_app = AppInfo.get_default_for_uri_scheme ("settings");
    assert_cmpstr (handler_app.get_id (), CompareOperator.EQ, "com.oculusdesktop.settings.desktop");

    /* A second launch presents the same window */
    app.activate ();
    assert_cmpuint (app.get_windows ().length (), CompareOperator.EQ, 1);
}

private void test_categories () {
    var categories = all (window, typeof (Switchboard.Category));
    assert_cmpint (categories.length, CompareOperator.EQ, 4);
    assert_true (has_label (window, "Network & Wireless"));
    assert_true (has_label (window, "Administration"));
    /* Only those with something in them are shown */
    assert_false (categories[0].visible);
    assert_true (categories[1].visible);
    assert_true (categories[2].visible);
    assert_true (categories[3].visible);

    /* A plug that turns up later joins its category, in name order */
    Switchboard.PlugsManager.get_default ().register_plug (new FakePlug (NETWORK, "Accounts", {}, {}));
    var plugs = ((Switchboard.Category) categories[2]).get_plugs ();
    assert_cmpint (plugs.size, CompareOperator.EQ, 2);
    var flowbox = (Gtk.FlowBox) all (categories[2], typeof (Gtk.FlowBox))[0];
    assert_cmpstr (((Switchboard.CategoryIcon) flowbox.get_child_at_index (0)).plug.display_name, CompareOperator.EQ, "Accounts");
    assert_true (((Switchboard.CategoryIcon) flowbox.get_child_at_index (1)).plug == network);
}

private void test_open_from_grid () {
    var categories = all (window, typeof (Switchboard.Category));
    var flowbox = (Gtk.FlowBox) all (categories[2], typeof (Gtk.FlowBox))[0];
    flowbox.child_activated (flowbox.get_child_at_index (1));
    wait_for (() => page_title () == "Network" && "shown" in network.events);
    assert_cmpstr (window.title, CompareOperator.EQ, "Network");
    go_back ();
    wait_for (() => "hidden" in network.events);
    assert_cmpstr (window.title, CompareOperator.EQ, "All Settings");
}

private void open_link (string uri) {
    app.open ({ File.new_for_uri (uri) }, "");
}

private void test_links () {
    open_link ("settings://about/os/");
    wait_for (() => page_title () == "About" && "location os" in about.events);
    go_back ();

    /* An unknown page below a known one opens the known one */
    open_link ("settings://display/night/light");
    wait_for (() => page_title () == "Displays");
    go_back ();

    app.activate_action ("show-updates", null);
    wait_for (() => page_title () == "About");
    go_back ();

    Test.expect_message ("switchboard", LogLevelFlags.LEVEL_WARNING, "*'nowhere' does not exist*");
    open_link ("settings://nowhere");
    Test.assert_expected_messages ();
    open_link ("settings://network");
    wait_for (() => page_title () == "Network");
    go_back ();

    Test.expect_message ("switchboard", LogLevelFlags.LEVEL_CRITICAL, "*settings:// scheme*");
    open_link ("file:///nothing");
    Test.assert_expected_messages ();
}

private void test_gnome_settings () {
    var panel = new Variant ("(sav)", "display", new VariantBuilder (new VariantType ("av")));
    var builder = new VariantBuilder (new VariantType ("av"));
    builder.add ("v", panel);
    app.get_dbus_connection ().call.begin ("org.gnome.Settings", "/org/gnome/Settings", "org.freedesktop.Application",
        "ActivateAction", new Variant ("(sava{sv})", "launch-panel", builder,
            new VariantBuilder (VariantType.VARDICT)), null, NONE, -1);
    wait_for (() => page_title () == "Displays");
    go_back ();
}

private void test_search () {
    var entry = search_entry ();
    entry.text = "prox";
    wait_for (() => results ().length == 1);
    assert_cmpstr (results ()[0], CompareOperator.EQ, "Proxy");
    var view = (Switchboard.SearchView) all (window, typeof (Switchboard.SearchView))[0];
    wait_for (() => view.get_mapped () && ((Gtk.ListBox) view.child).get_row_at_y (0) != null);

    network.events = "";
    entry.activate ();
    wait_for (() => page_title () == "Network" && "location share" in network.events);
    assert_cmpstr (entry.text, CompareOperator.EQ, "");
    go_back ();

    /* Those that start with the words come first */
    entry.text = "a";
    wait_for (() => results ().length > 1);
    assert_cmpstr (results ()[0], CompareOperator.EQ, "About");

    entry.text = "zzq";
    wait_for (() => results ().length == 0);
    assert_true (has_label (view, "No Results for “zzq”"));

    entry.text = "";
    wait_for (() => !view.get_mapped ());
}

private void test_search_index () {
    var index = new Switchboard.PlugsSearch ();
    wait_for (() => index.ready);
    assert_cmpint (index.search_entries.size, CompareOperator.EQ, 2);
    var proxy = false;
    foreach (var entry in index.search_entries) {
        assert_cmpstr (entry.plug_name, CompareOperator.EQ, "Network");
        if (entry.ui_elements == "Network → Proxy") {
            proxy = entry.open_window == "share";
        }
    }
    assert_true (proxy);
}

/* A session bus of the test's own and no system bus: the real ones are never used.
 * Kept until the process ends, when its daemon is stopped with it */
TestDBus private_bus;

void start_bus () {
    var x11 = Environment.get_variable ("DISPLAY");
    var wayland = Environment.get_variable ("WAYLAND_DISPLAY");
    private_bus = new TestDBus (TestDBusFlags.NONE);
    private_bus.add_service_dir ("/usr/share/dbus-1/services"); // as any session bus has
    private_bus.up (); // which forgets the display
    if (x11 != null) {
        Environment.set_variable ("DISPLAY", x11, true);
    }
    if (wayland != null) {
        Environment.set_variable ("WAYLAND_DISPLAY", wayland, true);
    }
    Environment.set_variable ("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=/nonexistent/system-bus", true);
}

int main (string[] args) {
    /* Before GLib reads them: the application makes itself the handler of settings:// links */
    string dir;
    try {
        dir = DirUtils.make_tmp ("settings-test-XXXXXX");
    } catch (Error e) {
        error (e.message);
    }
    foreach (unowned var name in new string[] { "HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_RUNTIME_DIR" }) {
        var path = Path.build_filename (dir, name);
        DirUtils.create (path, 0700);
        /* The display is found through the runtime folder when there is no X server */
        if (name != "XDG_RUNTIME_DIR" || Environment.get_variable ("WAYLAND_DISPLAY") == null) {
            Environment.set_variable (name, path, true);
        }
    }

    Test.init (ref args);
    start_bus ();
    Log.set_always_fatal (LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_CRITICAL);
    var result = 77;
    if (Gtk.init_check ()) {
        Switchboard.PlugsManager.search_prefix = dir;
        /* As installed, so that there is something to make the handler */
        var applications = Path.build_filename (dir, "XDG_DATA_HOME", "applications");
        DirUtils.create (applications, 0700);
        try {
            FileUtils.set_contents (Path.build_filename (applications, "com.oculusdesktop.settings.desktop"),
                "[Desktop Entry]\nType=Application\nName=System Settings\nExec=true %U\n");
        } catch (Error e) {
            error (e.message);
        }
        app = new Switchboard.SwitchboardApp ();

        Test.add_func ("/plugs/none", test_no_plugs);
        Test.add_func ("/plugs/missing", test_load_missing_plug);
        Test.add_func ("/application/start", test_start);
        Test.add_func ("/application/categories", test_categories);
        Test.add_func ("/application/open-from-grid", test_open_from_grid);
        Test.add_func ("/application/links", test_links);
        Test.add_func ("/application/gnome-settings", test_gnome_settings);
        Test.add_func ("/application/search", test_search);
        Test.add_func ("/application/search-index", test_search_index);
        result = Test.run ();
    }

    try {
        new Subprocess (NONE, "rm", "-rf", dir).wait ();
    } catch (Error e) {
        warning (e.message);
    }
    return result;
}
