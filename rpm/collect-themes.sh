#!/usr/bin/env bash
# Build the BookOS theme source tarballs (GTK) into
# ~/rpmbuild/SOURCES.
#
#   bash collect-themes.sh [version]      (default 0.6)
set -euo pipefail

VERSION="${1:-0.6}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"          # …/BookOS
GTK_SRC="$ROOT/BookOS-GTK-Theme"

USER_HOME="${SUDO_USER:+/home/$SUDO_USER}"; USER_HOME="${USER_HOME:-$HOME}"
SOURCES="${RPM_TOPDIR:-$USER_HOME/rpmbuild}/SOURCES"
mkdir -p "$SOURCES"
say(){ printf '  %s\n' "$*"; }

# ── GTK theme: themes/BookOS-*-* ────────────────────────────────────────────
if [ -d "$GTK_SRC/themes" ]; then
    STAGE="$(mktemp -d)/bookos-gtk-theme-${VERSION}"
    mkdir -p "$STAGE/themes"
    cp -r "$GTK_SRC/themes/"* "$STAGE/themes/"
    OUT="$SOURCES/bookos-gtk-theme-${VERSION}.tar.gz"
    tar -C "$(dirname "$STAGE")" -czf "$OUT" "bookos-gtk-theme-${VERSION}"
    rm -rf "$(dirname "$STAGE")"
    say "gtk-theme: $OUT"
else
    echo "  ⚠ no existe $GTK_SRC/themes" >&2
fi

echo "[✓] Tarballs en $SOURCES. Build:"
echo "    rpmbuild -bb $(dirname "$0")/bookos-gtk-theme.spec"
