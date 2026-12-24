#!/usr/bin/env bash
# Run inside a disposable Fedora 44 container with the source family at /sources
# and a writable, isolated output directory at /work. Does not install a target OS.
set -euo pipefail
export RPM_TOPDIR=/work/rpmbuild
export CARGO_HOME=/work/cargo
export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-4}"
mkdir -p "$RPM_TOPDIR"/{SOURCES,RPMS,SRPMS,BUILD,BUILDROOT,SPECS} /work/repo
rm -rf "$RPM_TOPDIR/RPMS" "$RPM_TOPDIR/BUILD" "$RPM_TOPDIR/BUILDROOT"
project=/sources/BookOS-ISO
# Cada Source0 es <nombre>-<versión>.tar.gz con la versión de SU spec, y no
# tienen por qué coincidir (0.6.2: branding sube, integración sigue en 0.6.1).
spec_version() { awk '/^Version:/ {print $2; exit}' "$project/rpm/$1.spec"; }
bash "$project/rpm/collect-branding.sh" "$(spec_version bookos-branding)"
integration="bookos-desktop-integration-$(spec_version bookos-desktop-integration)"
tar --transform "s,^\.,$integration," \
    -czf "$RPM_TOPDIR/SOURCES/$integration.tar.gz" \
    -C "$project/rpm/bookos-desktop-integration" .
desktop="bookos-desktop-$(spec_version bookos-desktop)"
rm -rf /work/desktop-src /work/cage-srpm
mkdir -p /work/desktop-src /work/cage-srpm
tar --exclude='./target' --exclude='./.git' --exclude='./.claude' \
    -C /sources/bookos-desktop -cf - . | tar -C /work/desktop-src -xf -
dnf download --source --destdir=/work/cage-srpm cage
(cd /work/cage-srpm && rpm2cpio cage-*.src.rpm | cpio -idm --quiet)
mapfile -t archivos_cage < <(find /work/cage-srpm -maxdepth 1 -name 'cage-*.tar.*' ! -name '*.sig')
[ "${#archivos_cage[@]}" = 1 ] || { echo 'No se encontró una única fuente de Cage' >&2; exit 1; }
mkdir /work/desktop-src/bookos-cage
tar -xf "${archivos_cage[0]}" --strip-components=1 -C /work/desktop-src/bookos-cage
patch -d /work/desktop-src/bookos-cage -p1 < /sources/bookos-desktop/session/greeter/cage/bookos-entrada.patch
tar --transform "s,^\.,$desktop," -czf "$RPM_TOPDIR/SOURCES/$desktop.tar.gz" \
    -C /work/desktop-src .
cp "$project/rpm/RPM-GPG-KEY-bookos" "$project/rpm/bookos.repo" "$RPM_TOPDIR/SOURCES/"
python3 "$project/iso/collect-visuals.py" /sources "$RPM_TOPDIR/SOURCES"
cursors="bookos-cursors-$(spec_version bookos-cursors)"
tar --exclude='./build' --exclude='./.git' --transform "s,^\.,$cursors," \
    -czf "$RPM_TOPDIR/SOURCES/$cursors.tar.gz" -C /sources/BookOS-Cursor .
# Temas, huella, audio y asistente: antes se tomaban ya construidos del
# servidor. Desde que se vació (2026-09-24) todo sale de aquí, del código, para
# que la ISO se pueda rehacer desde cero y lo probado sea lo que se publica.
bash "$project/rpm/collect-themes.sh" "$(spec_version bookos-gtk-theme)"
bash "$project/rpm/collect-galaxybook-fixes.sh" "$(spec_version bookos-galaxybook-audio)"
libfprint="libfprint-bookos-$(spec_version libfprint-bookos)"
tar --exclude='./build' --exclude='./.git' --transform "s,^\.,$libfprint," \
    -czf "$RPM_TOPDIR/SOURCES/$libfprint.tar.gz" -C /sources/libfprint-fmv-etu906axx-e-fix4Book5Pro .
# Solo el tema ya generado: los .wav de nuevos/ y viejos/ pesan 20 veces más y
# no van al paquete. tema/ lo deja elegir.py, que necesita su venv con
# pedalboard; por eso se empaqueta hecho en vez de generarlo aquí.
sounds="bookos-sounds-$(spec_version bookos-sounds)"
[ -f /sources/bookos-sounds/tema/index.theme ] || {
    echo "falta bookos-sounds/tema: ejecuta elegir.py en bookos-sounds" >&2
    exit 1
}
tar --transform "s,^\.,$sounds," -czf "$RPM_TOPDIR/SOURCES/$sounds.tar.gz" \
    -C /sources/bookos-sounds ./tema
ytmusicapi="ytmusicapi-$(spec_version bookos-ytmusicapi)-py3-none-any.whl"
curl -fsSL --retry 3 -o "$RPM_TOPDIR/SOURCES/$ytmusicapi" \
    "https://files.pythonhosted.org/packages/py3/y/ytmusicapi/$ytmusicapi"
echo "f65db840907a43ca23b29bd563951a1e390fbe2089d7aa4ddbe2043824b2acd9  $RPM_TOPDIR/SOURCES/$ytmusicapi" \
    | sha256sum -c -
welcome_spec=/sources/BookOS-Welcome/data/bookos-welcome.spec
welcome="bookos-welcome-$(awk '/^Version:/ {print $2; exit}' "$welcome_spec")"
tar --exclude='./build' --exclude='./.git' --transform "s,^\.,$welcome," \
    -czf "$RPM_TOPDIR/SOURCES/$welcome.tar.gz" -C /sources/BookOS-Welcome .
specs=()
for package in bookos-branding bookos-desktop-integration bookos-desktop bookos-meta bookos-keyring bookos-icons \
               bookos-gtk-theme bookos-sounds bookos-cursors bookos-galaxybook-audio libfprint-bookos \
               bookos-ytmusicapi; do
    specs+=("$project/rpm/$package.spec")
done
# Welcome enlaza Qt con versión de símbolo (Qt_6.11…). Se compila contra el Qt
# del repo base: el compose de la ISO resolvió con Qt 6.10 aunque este
# contenedor tenía 6.11 de updates, y abortó con «nada proporciona
# libQt6Core.so.6(Qt_6.11)» (2026-09-25). Contra 6.10 funciona en ambos casos.
dnf -y builddep --repo=fedora "$welcome_spec"
dnf -y builddep "${specs[@]}"
specs+=("$welcome_spec")
for spec in "${specs[@]}"; do
    rpmbuild --define "_topdir $RPM_TOPDIR" -bb "$spec"
done
# Los debuginfo no van a la ISO ni al repo publicado.
find "$RPM_TOPDIR/RPMS" -name '*-debug*.rpm' -delete
for nuevo in "$RPM_TOPDIR"/RPMS/*/*.rpm; do
    nombre=$(rpm -qp --qf '%{NAME}' "$nuevo")
    for anterior in /work/repo/*.rpm; do
        [ -e "$anterior" ] || continue
        if [ "$(rpm -qp --qf '%{NAME}' "$anterior")" = "$nombre" ]; then rm -f -- "$anterior"; fi
    done
    cp "$nuevo" /work/repo/
done
python3 "$project/iso/app-catalog.py" verify /work/repo
createrepo_c /work/repo
python3 "$project/iso/profile.py" --check
mapfile -t packages < <(python3 - "$project/iso" <<'PY'
import sys
import json
sys.path.insert(0, sys.argv[1])
import profile
h = profile.validate(profile.render())
with open('/work/repo/bookos-apps.json') as manifest:
    versions = {entry['name']: entry['nevra'] for entry in json.load(manifest)}
print(*(versions.get(name, name) for name in h.packages.packageList), sep="\n")
print(*("@" + g.name for g in h.packages.groupList), sep="\n")
PY
)
mapfile -t exclusions < <(python3 - "$project/iso" <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
import profile
print(*("--exclude=" + p for p in profile.validate(profile.render()).packages.excludedList), sep="\n")
PY
)
# Assumeno resolves the real Fedora dependency transaction but installs nothing.
# Local packages are unsigned build candidates, so signature validation is a
# separate check before publication; production systems keep GPG enforcement.
#
# El installroot se borra antes de resolver. dnf cachea los metadatos de los
# repos DENTRO de él (var/cache/libdnf5/bookos-candidate-*), y /work sobrevive
# entre ejecuciones: sin esto, tras recompilar un RPM la resolución sigue viendo
# el índice viejo y elige la versión anterior. Pasó de verdad — un branding
# recién construido se resolvía a la release anterior sin avisar de nada.
rm -rf /work/target
set +e
dnf --releasever=44 --installroot=/work/target --use-host-config \
    --setopt=install_weak_deps=False --setopt=logdir=/work/logs \
    --repofrompath=bookos-candidate,file:///work/repo \
    "${exclusions[@]}" --assumeno install "${packages[@]}" > /work/dependency-resolution.log 2>&1
status=$?
set -e
cat /work/dependency-resolution.log
if [ "$status" -ne 0 ] && ! grep -Eq 'Operation aborted|Is this ok.*N' /work/dependency-resolution.log; then
    exit "$status"
fi
if grep -Eq '^ (konsole|openssh-server|plasma-discover|plasma-workspace|sddm|dolphin|kwin|kwrite|kcalc|kmail|kontact|elisa-player|dragon)[[:space:]]' /work/dependency-resolution.log; then
    echo 'Se ha resuelto un escritorio o aplicación sustituidos por BookOS' >&2
    exit 1
fi
# Dos paquetes con la misma ruta y distinto contenido rompen la transacción de
# rpm, y anaconda solo dice "The transaction process has ended with errors": son
# ~30 minutos de build para un error que no señala el fichero. Se comprueba aquí,
# donde ya está resuelta la transacción de verdad.
# Solo los paquetes de BookOS: son los que publicamos nosotros, y comparar
# digests exige el RPM entero — bajar los 1285 serían 1,5 GiB por comprobación.
# Se piden por NEVRA exacta, no por nombre: pedirlos por nombre trae la ÚLTIMA
# del repo, que no tiene por qué ser la que la transacción eligió (una dependencia
# puede fijar una anterior). Comprobar unos RPM distintos de los que se van a
# instalar da un "sin conflictos" falso, que es peor que no comprobar nada.
# Columnas de la tabla de dnf: nombre arch epoch:version-release repo tamaño.
# Se exige arch en $2 y epoch en $3 para no confundir una fila de la tabla con
# las barras de progreso de los repos, que también empiezan por " bookos-"
# (" bookos-apps  100% | 281.8 KiB/s | ...") y producían NEVRAs inventadas.
mapfile -t bookos_packages < <(
    awk '/^ (bookos-|book-os-|libfprint-bookos)/ &&
         $2 ~ /^(noarch|x86_64|i686)$/ && $3 ~ /^[0-9]+:/ {
             evr = $3; sub(/^[0-9]+:/, "", evr); print $1 "-" evr "." $2
         }' /work/dependency-resolution.log | sort -u
)
if [ "${#bookos_packages[@]}" -eq 0 ]; then
    echo 'No BookOS package in the resolved transaction; the log format changed' >&2
    exit 1
fi
# Se vacía en cada pasada: /work sobrevive entre ejecuciones, y un RPM de una
# resolución anterior aquí dentro hace que se comparen dos versiones del mismo
# paquete y salga un conflicto que ya no existe.
rm -rf /work/conflict-check
mkdir -p /work/conflict-check
dnf --releasever=44 --use-host-config --setopt=logdir=/work/logs \
    --repofrompath=bookos-candidate,file:///work/repo \
    download --destdir=/work/conflict-check "${bookos_packages[@]}"
python3 "$project/iso/check-file-conflicts.py" /work/conflict-check
# Keep the resolved transaction (repository and size included) beside the RPMs.
echo 'Candidate RPMs built; dependency transaction resolved without installing.'
