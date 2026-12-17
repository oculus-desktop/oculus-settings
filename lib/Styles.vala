/*
 * SPDX-FileCopyrightText: 2026 Oculus Desktop Project
 * SPDX-License-Identifier: LGPL-2.1-or-later
 */

namespace Switchboard {
    private static bool styles_loaded = false;

    /* Called by the library's widgets, so that they look right in any program that hosts plugs */
    internal void load_styles () {
        unowned var display = Gdk.Display.get_default ();
        if (styles_loaded || display == null) {
            return;
        }

        styles_loaded = true;
        var provider = new Gtk.CssProvider ();
        provider.load_from_resource ("/com/oculusdesktop/switchboard/Switchboard.css");
        Gtk.StyleContext.add_provider_for_display (display, provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
    }
}
