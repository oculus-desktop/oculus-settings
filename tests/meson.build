# Built only for `meson test`
test('gnome-settings', executable(
    'test-gnome-settings',
    'GnomeSettingsTest.vala',
    meson.project_source_root() / 'src' / 'GnomeSettings.vala',
    dependencies: [glib_dep, gio_dep, gio_unix_dep],
    build_by_default: false,
))

test('widgets', executable(
    'test-widgets',
    'WidgetsTest.vala',
    dependencies: libswitchboard_dep,
    build_by_default: false,
), env: ['GSETTINGS_BACKEND=memory'])
