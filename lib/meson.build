config_vapi = meson.get_compiler('vala').find_library('config', dirs: meson.current_source_dir())

config_data = configuration_data()
config_data.set_quoted('PLUGS_DIR', plugs_dir)
config_data.set_quoted('LIB_DIR', get_option('libdir'))

config_header = configure_file(
    configuration: config_data,
    output: 'config.h'
)

libswitchboard_deps = [
    adwaita_dep,
    glib_dep,
    gio_dep,
    gio_unix_dep,
    gmodule_dep,
    gee_dep,
    granite_dep,
    gtk_dep,
    marble_dep,
]

subdir('styles')

libswitchboard_lib = library('orbylissettings',
    lib_stylesheet_resource,
    'Styles.vala',
    'SettingsPage.vala',
    'PlugsManager.vala',
    'Plug.vala',
    'SettingsSidebarRow.vala',
    'SettingsSidebar.vala',
    config_header,
    dependencies: [libswitchboard_deps, config_vapi],
    vala_header: 'orbylissettings.h',
    soversion: '27.0',
    version: '27.0',
    install: true,
    install_dir: [true, join_paths(get_option('includedir'), 'orbylissettings'), true]
)

pkg.generate(
    filebase: 'orbylissettings',
    name: 'Orbylis Settings',
    description: 'Switchboard Settings API',
    version: meson.project_version(),
    subdirs: 'orbylissettings',
    variables: ['plugsdir=${libdir}/orbylissettings'],
    libraries: libswitchboard_lib,
    requires: libswitchboard_deps
)

install_data(
    'orbylissettings.deps',
    install_dir: join_paths(get_option('datadir'), 'vala', 'vapi')
)

libswitchboard_dir = include_directories('.')
libswitchboard_dep = declare_dependency(
    link_with: libswitchboard_lib,
    dependencies: [libswitchboard_deps, config_vapi],
    include_directories: libswitchboard_dir
)
