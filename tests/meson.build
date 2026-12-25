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

# The application and the plug loader, with plugs of the test's own. The library's sources are built in, to reach
# what it keeps to itself.
dbus_daemon = find_program('dbus-daemon', required: false)
if dbus_daemon.found()
    lib = meson.project_source_root() / 'lib'
    src = meson.project_source_root() / 'src'

    application_test = executable(
        'test-application',
        'ApplicationTest.vala',
        lib / 'Styles.vala',
        lib / 'SettingsPage.vala',
        lib / 'PlugsManager.vala',
        lib / 'Plug.vala',
        lib / 'SettingsSidebarRow.vala',
        lib / 'SettingsSidebar.vala',
        src / 'Application.vala',
        src / 'PlugsSearch.vala',
        src / 'CategoryView.vala',
        src / 'GnomeSettings.vala',
        src / 'SearchView.vala',
        src / 'Widgets' / 'CategoryIcon.vala',
        src / 'Widgets' / 'CategoryFlowBox.vala',
        lib_stylesheet_resource,
        stylesheet_resource,
        config_header,
        conf_file,
        include_directories: libswitchboard_dir,
        dependencies: [libswitchboard_deps, config_vapi, marble_core_dep, m_dep],
        build_by_default: false,
    )

    test('application', application_test,
        depends: test_schemas,
        env: {
            'GSETTINGS_BACKEND': 'memory',
            'GSETTINGS_SCHEMA_DIR': meson.project_build_root() / 'data',
        },
    )
endif
