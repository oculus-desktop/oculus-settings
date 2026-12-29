
# The repository, which the source archive is named after
%global repo oculus-settings

Name:           orbylis-settings
Version:        27.0
Release:        %autorelease -b 12
Summary:        System Settings and the library its pages plug into
License:        LGPL-2.1-or-later AND GPL-2.0-or-later
URL:            https://github.com/oculus-desktop/oculus-settings
# This spec lives in the source repository; the archive is "git archive" of the released commit
Source0:        %{repo}-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  xorg-x11-server-Xvfb
BuildRequires:  dbus-daemon
BuildRequires:  gcc
BuildRequires:  vala
BuildRequires:  gettext
BuildRequires:  desktop-file-utils
BuildRequires:  libappstream-glib
BuildRequires:  sassc
BuildRequires:  git
BuildRequires:  pkgconfig(gee-0.8)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(gio-unix-2.0)
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gmodule-2.0)
BuildRequires:  pkgconfig(granite-9)
BuildRequires:  pkgconfig(marble-core-1)
BuildRequires:  pkgconfig(marble-9)
BuildRequires:  pkgconfig(gtk4)
BuildRequires:  pkgconfig(libadwaita-1)

Requires:       %{name}-libs%{?_isa} = %{version}-%{release}
# Renamed from oculus-settings
Provides:       oculus-settings = %{version}-%{release}
Provides:       oculus-settings%{?_isa} = %{version}-%{release}
Obsoletes:      oculus-settings < 27.0-100

%description
System Settings of Oculus Desktop. Each page is a plug, loaded from a shared
directory.

It originated at elementary OS (https://github.com/elementary/settings) and is
now maintained by Oculus Desktop.

%package libs
Summary:        Library that hosts settings pages (plugs)

# Renamed from oculus-switchboard
Provides:       oculus-switchboard = %{version}-%{release}
Provides:       oculus-switchboard%{?_isa} = %{version}-%{release}
Obsoletes:      oculus-switchboard < 27.0-100

%description libs
The Switchboard library: what settings plugs are built against, and what System
Settings or another program loads them with.

%package devel
Summary:        Development files for %{name}-libs
Requires:       %{name}-libs%{?_isa} = %{version}-%{release}

# Renamed from oculus-switchboard-devel
Provides:       oculus-switchboard-devel = %{version}-%{release}
Provides:       oculus-switchboard-devel%{?_isa} = %{version}-%{release}
Obsoletes:      oculus-switchboard-devel < 27.0-100

%description devel
Headers, Vala bindings and pkg-config file for writing settings plugs and hosts.

%prep
%autosetup -n %{repo}-%{version}

%build
%meson -Dexample=false
%meson_build

%install
%meson_install
# The command people's saved shortcuts may still name
ln -s org.orbylis.settings %{buildroot}%{_bindir}/com.oculusdesktop.settings  # orbylis-keep
%find_lang org.orbylis.settings
# Plugs install into subdirectories of this
mkdir -p %{buildroot}%{_libdir}/orbylissettings

%check
# as the repositories' CI runs them: a virtual X display, no accessibility bus, software rendering
export LANG=C.UTF-8 NO_AT_BRIDGE=1 GTK_A11Y=none GSK_RENDERER=cairo GSETTINGS_BACKEND=memory GDK_BACKEND=x11
export XDG_RUNTIME_DIR="$(mktemp -d)"
xvfb-run -a -s '-screen 0 1280x800x24' dbus-run-session -- meson test -C %{_vpath_builddir} --print-errorlogs --timeout-multiplier 3

%files -f org.orbylis.settings.lang
%license COPYING
%{_bindir}/org.orbylis.settings
%{_bindir}/com.oculusdesktop.settings
%{_datadir}/applications/org.orbylis.settings.desktop
%{_datadir}/dbus-1/services/org.orbylis.settings.service
%{_datadir}/dbus-1/services/com.oculusdesktop.settings.service
%{_datadir}/dbus-1/services/org.gnome.Settings.service
%{_datadir}/glib-2.0/schemas/org.orbylis.settings.gschema.xml
%{_datadir}/icons/hicolor/*/apps/org.orbylis.settings.svg
%{_datadir}/metainfo/org.orbylis.settings.metainfo.xml

%files libs
%license COPYING
%{_libdir}/liborbylissettings.so.27.0
%dir %{_libdir}/orbylissettings

%files devel
%{_includedir}/orbylissettings/
%{_libdir}/liborbylissettings.so
%{_libdir}/pkgconfig/orbylissettings.pc
%{_datadir}/vala/vapi/orbylissettings.vapi
%{_datadir}/vala/vapi/orbylissettings.deps

%changelog
%autochangelog
