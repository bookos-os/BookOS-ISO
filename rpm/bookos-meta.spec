Name:           bookos-meta
Version:        0.7.1
Release:        3%{?dist}
Summary:        BookOS umbrella package — pulls the full BookOS stack
License:        LicenseRef-BookOS
URL:            https://bookos.es/
BuildArch:      noarch

# Los recursos tienen versiones propias. El manifiesto de construcción fija
# los RPM concretos de la ISO; igualar aquí sus versiones impedía instalar el
# tema de sonidos 0.6.5 junto al metapaquete 0.7.1.
Requires:       bookos-branding      >= 0.7.0-3
Requires:       bookos-icons         >= 0.6.1-4
Requires:       bookos-gtk-theme     >= 0.7.0
Requires:       bookos-sounds        >= 0.7.0
Requires:       bookos-cursors       >= 0.7.1-2
# Asociaciones de archivos y entorno de las aplicaciones.
Requires:       bookos-desktop-integration >= 0.6.1-8
Requires:       bookos-desktop >= 0.2.4
Requires:       bookos-greeter >= 0.2.4

# ── Apps: con versión propia, solo necesitan un mínimo (no atadas al salto) ──
# Los mínimos distinguen las implementaciones GPUI de sus versiones Tauri anteriores.
Requires:       bookos-settings   >= 0.7.0-2
Requires:       bookos-store      >= 0.7.0
Requires:       bookos-calc       >= 0.7.0
Requires:       bookos-clock      >= 0.7.0
Requires:       bookos-notepad    >= 0.7.0-2
Requires:       bookos-shell      >= 0.7.0
Requires:       bookos-player     >= 0.8.0
Requires:       bookos-new        >= 0.7.0-2
Requires:       bookos-explorer   >= 0.7.0-2
Requires:       bookos-welcome    >= 1.1.0
Requires:       bookos-system-monitor >= 0.2.0
Requires:       bookos-fonts >= 0.1.1
Requires:       bookos-audio >= 0.2.0-2
Requires:       bookos-viewer >= 0.7.0
Requires:       bookos-voicerecorder >= 0.7.0
Requires:       bookos-calendar >= 0.2.0
Requires:       bookos-camera >= 0.1.1
Requires:       bookos-connect >= 0.1.0-2
Requires:       bookos-lumina >= 0.1.1
Requires:       bookos-teclas >= 0.1.0-2
Requires:       bookos-browser >= 0.7.1-2
Requires:       bookos-keyring
# Plasma ya no forma parte de BookOS: el escritorio es bookos-desktop. Los
# paquetes que solo configuraban Plasma se retiran en las actualizaciones.
Obsoletes:      bookos-widgets < 0.6.2
Obsoletes:      bookos-look-and-feel < 0.6.2
Obsoletes:      bookos-desktop-defaults < 0.6.2
# Solo coloreaba apps Qt de KDE; Partition Manager se queda con el tema Breeze.
Obsoletes:      bookos-plasma-theme < 0.6.1-3
Requires:       firefox
Requires:       kde-partitionmanager

%description
Umbrella package for the BookOS desktop. Installing or upgrading bookos-meta
brings the rest of the BookOS stack to the matching release version.

This RPM contains no files — it only defines Requires.

%files
# (empty)

%changelog
* Thu Dec 24 2026 BookOS <packages@bookos.es> - 0.7.1-3
- Mínimos al día con el escritorio 0.2.4, el tema GTK 0.7.0 y las versiones
  actuales de todas las aplicaciones.

* Sun Nov 15 2026 BookOS <packages@bookos.es> - 0.7.1-2
- Fuera bookos-plasma-theme (colores y Kvantum de las apps Qt de KDE). Se
  marca obsoleto para que se retire. Partition Manager se queda, con Breeze.

* Mon Oct 26 2026 BookOS <packages@bookos.es> - 0.7.1-1
- Todas las aplicaciones propias, escritorio actual y acceso con greetd.
- Los recursos conservan sus versiones propias; sonidos exige el tema actual.

* Tue Oct 20 2026 BookOS <packages@bookos.es> - 0.6.1-7
- Arrastra bookos-desktop-recovery, que sale de bookos-desktop.

* Fri Oct 09 2026 BookOS <packages@bookos.es> - 0.6.1-6
- Arrastra bookos-sounds, el tema de sonido propio.

* Thu Sep 24 2026 BookOS <josrebe333@gmail.com> - 0.6.1-5
- Fuera Plasma: sin plasma-workspace, bookos-widgets, bookos-look-and-feel
  ni bookos-desktop-defaults; los tres últimos se marcan como obsoletos.

* %(LC_ALL=C date "+%a %b %d %Y") BookOS <packages@bookos.es> - 0.6.1-2
- Rebuild from current spec: drop bogus bookos-clock>=1.0.0 / bookos-libfprint
  deps (stale rpm) that made 0.6.1-1 uninstallable and blocked widget upgrades.

* %(LC_ALL=C date "+%a %b %d %Y") BookOS <packages@bookos.es> - 0.6.1-1
- 0.6.1: corrected panel layout (live capture, no dev paths), widgets reliably
  installed, signed repos (gpgcheck), Spanish installer + assorted fixes.

* Fri Jun 19 2026 BookOS <packages@bookos.es> - 0.6-1
- 0.6: widgets pinned into the release set (macOS-style cohesive upgrade)
