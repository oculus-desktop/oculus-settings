/*
 * SPDX-License-Identifier: LGPL-2.1-or-later
 * SPDX-FileCopyrightText: 2026 Oculus Desktop Project
 */

/* The pages and sidebar every settings plug is built from */

class Page : Switchboard.SettingsPage {
    public Page (string title, string? header, bool activatable = false) {
        Object (title: title, header: header, description: "About " + title, activatable: activatable,
                icon: new ThemedIcon ("preferences-other"));
    }
}

void collect (Gtk.Widget widget, Type type, GenericArray<Gtk.Widget> found) {
    if (widget.get_type ().is_a (type)) {
        found.add (widget);
    }

    for (var child = widget.get_first_child (); child != null; child = child.get_next_sibling ()) {
        collect (child, type, found);
    }
}

GenericArray<Gtk.Widget> all (Gtk.Widget root, Type type) {
    var found = new GenericArray<Gtk.Widget> ();
    collect (root, type, found);
    return found;
}

uint shown (Gtk.Widget root, string text) {
    uint count = 0;
    var labels = all (root, typeof (Gtk.Label));
    foreach (var label in labels.data) {
        if (((Gtk.Label) label).label == text) {
            count++;
        }
    }

    return count;
}

void test_page () {
    var page = new Page ("Wi-Fi", null, true);
    assert (shown (page, "Wi-Fi") == 1 && shown (page, "About Wi-Fi") == 1);
    assert (page.status_switch != null);
    page.title = "Wireless";
    assert (shown (page, "Wireless") == 1);

    var child = new Gtk.Label ("content");
    page.child = child;
    assert (page.child == child && child.is_ancestor (page));

    var bars = all (page, typeof (Gtk.ActionBar));
    var bar = (Gtk.ActionBar) bars[0];
    assert (!bar.revealed);
    var start = page.add_start_button ("Forget");
    var end = page.add_button ("Apply");
    assert (bar.revealed && start.label == "Forget" && start.is_ancestor (bar) && end.is_ancestor (bar));

    assert (new Page ("Sound", null).status_switch == null);
}

void test_sidebar () {
    var stack = new Gtk.Stack ();
    var wifi = new Page ("Wi-Fi", "Wireless");
    var bluetooth = new Page ("Bluetooth", "Wireless");
    var wired = new Page ("Wired", "Cables");
    stack.add_named (wifi, "wifi");
    stack.add_named (bluetooth, "bluetooth");
    stack.add_named (wired, "wired");
    var sidebar = new Switchboard.SettingsSidebar (stack);

    /* One heading for the two pages that share it */
    assert (shown (sidebar, "Wireless") == 1 && shown (sidebar, "Cables") == 1);

    sidebar.visible_child_name = "Wired";
    assert (stack.visible_child == wired && sidebar.visible_child_name == "Wired");
    /* The selection follows the stack too */
    stack.visible_child = bluetooth;
    assert (sidebar.visible_child_name == "Bluetooth");

    wifi.status = "Connected to Home";
    assert (shown (sidebar, "Connected to Home") == 1);

    var lists = all (sidebar, typeof (Gtk.ListBox));
    var row = ((Gtk.ListBox) lists[0]).get_row_at_index (0);
    var images = all (row, typeof (Gtk.Image));
    var status_icon = (Gtk.Image) images[images.length - 1];
    Switchboard.SettingsPage.StatusType[] types = { ERROR, OFFLINE, SUCCESS, WARNING };
    string[] names = { "emblem-error", "emblem-disabled", "emblem-enabled", "emblem-warning" };
    for (var i = 0; i < types.length; i++) {
        wifi.status_type = types[i];
        assert (status_icon.icon_name == names[i]);
    }

    wifi.status_type = NONE;
    assert (status_icon.icon_name == null);
}

int main (string[] args) {
    Test.init (ref args);
    Log.set_always_fatal (LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_CRITICAL);
    if (!Gtk.init_check ()) {
        return 77;
    }

    Test.add_func ("/widgets/page", test_page);
    Test.add_func ("/widgets/sidebar", test_sidebar);
    return Test.run ();
}
