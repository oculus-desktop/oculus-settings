po_extra_dir = join_paths(meson.source_root(), 'po', 'extra')

install_data(
    'settings.gschema.xml',
    install_dir: get_option('datadir') / 'glib-2.0' / 'schemas',
    rename: meson.project_name() + '.gschema.xml'
)

configure_file(
    input: 'settings.service.in',
    output: meson.project_name() + '.service',
    configuration: conf_data,
    install_dir: get_option('datadir') / 'dbus-1' / 'services',
    install: true
)

# Lets apps that ask for GNOME Settings start us (see src/GnomeSettings.vala)
configure_file(
    input: 'gnome-settings.service.in',
    output: 'org.gnome.Settings.service',
    configuration: conf_data,
    install_dir: get_option('datadir') / 'dbus-1' / 'services',
    install: true
)

# Activation by the name System Settings had before it was renamed
configure_file(
    input: 'old-name.service.in',
    output: 'com.oculusdesktop.settings.service', # orbylis-keep
    configuration: conf_data,
    install_dir: get_option('datadir') / 'dbus-1' / 'services',
    install: true
)

i18n.merge_file(
    input: 'settings.desktop.in',
    output: meson.project_name() + '.desktop',
    po_dir: po_extra_dir,
    type: 'desktop',
    install: true,
    install_dir: get_option('datadir') / 'applications'
)

i18n.merge_file(
    input: 'settings.metainfo.xml.in',
    output: meson.project_name() + '.metainfo.xml',
    po_dir: po_extra_dir,
    type: 'xml',
    install: true,
    install_dir: get_option('datadir') / 'metainfo',
)

icon_sizes = ['24', '32', '48', '64', '128']

foreach i : icon_sizes
    install_data(
        join_paths('icons', i + '.svg'),
        install_dir: join_paths(get_option('datadir'), 'icons', 'hicolor', i + 'x' + i, 'apps'),
        rename: meson.project_name() + '.svg'
    )
    install_data(
        join_paths('icons', i + '.svg'),
        install_dir: join_paths(get_option('datadir'), 'icons', 'hicolor', i + 'x' + i + '@2', 'apps'),
        rename: meson.project_name() + '.svg'
    )
endforeach

# For the tests
test_schemas = gnome.compile_schemas(
    build_by_default: false,
    depend_files: 'settings.gschema.xml',
)

subdir('styles')
