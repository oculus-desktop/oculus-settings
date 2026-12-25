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
    assert_cmpuint (shown (page, "Wi-Fi"), CompareOperator.EQ, 1);
    assert_cmpuint (shown (page, "About Wi-Fi"), CompareOperator.EQ, 1);
    assert_nonnull (page.status_switch);
    page.title = "Wireless";
    assert_cmpuint (shown (page, "Wireless"), CompareOperator.EQ, 1);

    var child = new Gtk.Label ("content");
    page.child = child;
    assert_true (page.child == child);
    assert_true (child.is_ancestor (page));

    var bars = all (page, typeof (Gtk.ActionBar));
    var bar = (Gtk.ActionBar) bars[0];
    assert_false (bar.revealed);
    var start = page.add_start_button ("Forget");
    var end = page.add_button ("Apply");
    assert_true (bar.revealed);
    assert_cmpstr (start.label, CompareOperator.EQ, "Forget");
    assert_true (start.is_ancestor (bar));
    assert_true (end.is_ancestor (bar));

    assert_null (new Page ("Sound", null).status_switch);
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
    assert_cmpuint (shown (sidebar, "Wireless"), CompareOperator.EQ, 1);
    assert_cmpuint (shown (sidebar, "Cables"), CompareOperator.EQ, 1);

    sidebar.visible_child_name = "Wired";
    assert_true (stack.visible_child == wired);
    assert_cmpstr (sidebar.visible_child_name, CompareOperator.EQ, "Wired");
    /* The selection follows the stack too */
    stack.visible_child = bluetooth;
    assert_cmpstr (sidebar.visible_child_name, CompareOperator.EQ, "Bluetooth");

    wifi.status = "Connected to Home";
    assert_cmpuint (shown (sidebar, "Connected to Home"), CompareOperator.EQ, 1);

    var lists = all (sidebar, typeof (Gtk.ListBox));
    var row = ((Gtk.ListBox) lists[0]).get_row_at_index (0);
    var images = all (row, typeof (Gtk.Image));
    var status_icon = (Gtk.Image) images[images.length - 1];
    Switchboard.SettingsPage.StatusType[] types = { ERROR, OFFLINE, SUCCESS, WARNING };
    string[] names = { "emblem-error", "emblem-disabled", "emblem-enabled", "emblem-warning" };
    for (var i = 0; i < types.length; i++) {
        wifi.status_type = types[i];
        assert_true (status_icon.icon_name == names[i]);
    }

    wifi.status_type = NONE;
    assert_null (status_icon.icon_name);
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
