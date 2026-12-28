
Name:           oculus-settings
Version:        27.0
Release:        %autorelease -b 12
Summary:        System Settings and the library its pages plug into
License:        LGPL-2.1-or-later AND GPL-2.0-or-later
URL:            https://github.com/oculus-desktop/oculus-settings
# This spec lives in the source repository; the archive is "git archive" of the released commit
Source0:        %{name}-%{version}.tar.gz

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
BuildRequires:  pkgconfig(granite-7)
BuildRequires:  pkgconfig(marble-core-1)
BuildRequires:  pkgconfig(marble-7)
BuildRequires:  pkgconfig(gtk4)
BuildRequires:  pkgconfig(libadwaita-1)

Requires:       oculus-switchboard%{?_isa} = %{version}-%{release}

%description
System Settings of Oculus Desktop. Each page is a plug, loaded from a shared
directory.

It originated at elementary OS (https://github.com/elementary/settings) and is
now maintained by Oculus Desktop.

%package -n oculus-switchboard
Summary:        Library that hosts settings pages (plugs)

%description -n oculus-switchboard
The Switchboard library: what settings plugs are built against, and what System
Settings or another program loads them with.

%package -n oculus-switchboard-devel
Summary:        Development files for oculus-switchboard
Requires:       oculus-switchboard%{?_isa} = %{version}-%{release}

%description -n oculus-switchboard-devel
Headers, Vala bindings and pkg-config file for writing settings plugs and hosts.

%prep
%autosetup

%build
%meson -Dexample=false
%meson_build

%install
%meson_install
%find_lang com.oculusdesktop.settings
# Plugs install into subdirectories of this
mkdir -p %{buildroot}%{_libdir}/switchboard-3

%check
# as the repositories' CI runs them: a virtual X display, no accessibility bus, software rendering
export LANG=C.UTF-8 NO_AT_BRIDGE=1 GTK_A11Y=none GSK_RENDERER=cairo GSETTINGS_BACKEND=memory GDK_BACKEND=x11
export XDG_RUNTIME_DIR="$(mktemp -d)"
xvfb-run -a -s '-screen 0 1280x800x24' dbus-run-session -- meson test -C %{_vpath_builddir} --print-errorlogs --timeout-multiplier 3

%files -f com.oculusdesktop.settings.lang
%license COPYING
%{_bindir}/com.oculusdesktop.settings
%{_datadir}/applications/com.oculusdesktop.settings.desktop
%{_datadir}/dbus-1/services/com.oculusdesktop.settings.service
%{_datadir}/dbus-1/services/org.gnome.Settings.service
%{_datadir}/glib-2.0/schemas/com.oculusdesktop.settings.gschema.xml
%{_datadir}/icons/hicolor/*/apps/com.oculusdesktop.settings.svg
%{_datadir}/metainfo/com.oculusdesktop.settings.metainfo.xml

%files -n oculus-switchboard
%license COPYING
%{_libdir}/libswitchboard-3.so.*
%dir %{_libdir}/switchboard-3

%files -n oculus-switchboard-devel
%{_includedir}/switchboard-3/
%{_libdir}/libswitchboard-3.so
%{_libdir}/pkgconfig/switchboard-3.pc
%{_datadir}/vala/vapi/switchboard-3.vapi
%{_datadir}/vala/vapi/switchboard-3.deps

%changelog
%autochangelog
