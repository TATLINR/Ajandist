%global debug_package %{nil}

Name:           ajandist
Version:        %{?_version}%{!?_version:0.1.0}
Release:        1%{?dist}
Summary:        Dated planner with styled writing, drawings and reminders
License:        MIT
URL:            https://github.com/TATLINR/Ajandist

Requires:       qt6-qtbase
Requires:       qt6-qtbase-gui
Requires:       qt6-qtdeclarative
Requires:       qt6-qtmultimedia
Requires:       qt6-qtsvg
Requires:       qt6-qtimageformats

%description
Ajandist is a dated desktop planner with styled writing, freehand drawing,
stickers, note cards, habit tracking, yearly log, and desktop reminders.

%build
mkdir -p "%{_srcroot}/build"
cd "%{_srcroot}/build"
QMAKE="$(command -v qmake6 || command -v qmake-qt6)"
"$QMAKE" "%{_srcroot}/ajandist.pro" "APP_VERSION=%{version}"
make -j"$(nproc)"

%install
rm -rf %{buildroot}
install -Dm755 "%{_srcroot}/build/ajandist" "%{buildroot}%{_bindir}/ajandist"
install -Dm644 "%{_srcroot}/pkgbuild/ajandist.desktop" "%{buildroot}%{_datadir}/applications/ajandist.desktop"
install -Dm644 "%{_srcroot}/pkgbuild/ajandist.png" "%{buildroot}%{_datadir}/icons/hicolor/1024x1024/apps/ajandist.png"
for size in 32 48 64 128 256; do
  install -Dm644 "%{_srcroot}/pkgbuild/icons/ajandist-${size}.png" \
    "%{buildroot}%{_datadir}/icons/hicolor/${size}x${size}/apps/ajandist.png"
done
install -Dm644 "%{_srcroot}/LICENSE" "%{buildroot}%{_datadir}/licenses/%{name}/LICENSE"
for license in "%{_srcroot}"/src/fonts/OFL-*.txt; do
  install -Dm644 "$license" "%{buildroot}%{_datadir}/licenses/%{name}/fonts/$(basename "$license")"
done

%files
%license %{_datadir}/licenses/%{name}/LICENSE
%license %{_datadir}/licenses/%{name}/fonts/OFL-*.txt
%{_bindir}/ajandist
%{_datadir}/applications/ajandist.desktop
%{_datadir}/icons/hicolor/*/apps/ajandist.png
