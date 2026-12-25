/*
* Copyright 2011-2021 elementary, Inc. (https://elementary.io)
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU Lesser General Public
* License as published by the Free Software Foundation; either
* version 2.1 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA.
*
* Authored by: Avi Romanoff <avi@romanoff.me>
*/

/* Apart from the application, so that the tests can build it with a main of their own */
public static int main (string[] args) {
    if (GLib.Environment.get_variable ("XDG_CURRENT_DESKTOP") != "Pantheon") {
        critical ("System Settings can only be run in a Pantheon desktop session");
        return 1;
    }

    var app = new Switchboard.SwitchboardApp ();
    return app.run (args);
}
