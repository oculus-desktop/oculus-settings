lib_stylesheet = custom_target(
    'Switchboard.scss',
    input: 'Index.scss',
    output: 'Switchboard.css',
    command: [
        find_program('sassc'),
        '-a', '-M', '-t', 'compact',
        '-I', meson.project_source_root() / 'data' / 'styles',
        '@INPUT@',
        '@OUTPUT@',
    ]
)

lib_stylesheet_resource = gnome.compile_resources(
    'switchboard-styles-resource',
    'styles.gresource.xml',
    source_dir: meson.current_build_dir(),
    c_name: 'switchboard_styles',
    dependencies: lib_stylesheet
)
