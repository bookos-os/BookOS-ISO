#!/usr/bin/env bash
# Assembles bookos-branding-<version>.tar.gz from the scattered asset repos
# into the layout that bookos-branding.spec expects, then drops it in
# ~/rpmbuild/SOURCES so `rpmbuild -bb bookos-branding.spec` works.
#
# Usage:  ./collect-branding.sh [version]   (default 0.6)
set -euo pipefail

VERSION="${1:-0.6}"
# Repo root = two levels up from this script (…/BookOS/BookOS-ISO/rpm → …/BookOS)
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
STAGE="$(mktemp -d)/bookos-branding-${VERSION}"
mkdir -p "$STAGE"/{logos,wallpapers,plymouth-theme,grub-theme,anaconda,fonts}

say(){ printf '  %s\n' "$*"; }
warn(){ printf '  ⚠ %s\n' "$*" >&2; }

echo "[*] Collecting branding assets (v${VERSION}) from $ROOT"

# ── Logos ───────────────────────────────────────────────────────────────
if [ -f "$ROOT/BookOS-Anaconda/pixmaps/bookos-logo.svg" ]; then
    cp "$ROOT/BookOS-Anaconda/pixmaps/bookos-logo.svg" "$STAGE/logos/bookos.svg"
    cp "$ROOT/BookOS-Anaconda/pixmaps/bookos-logo.svg" "$STAGE/logos/bookos-symbolic.svg"
    say "logos: bookos.svg + symbolic (from Anaconda pixmaps)"
else
    warn "no logo found — spec needs logos/bookos.svg, .png, -symbolic.svg"
fi
# PNG: rasterize if a tool exists, else warn (spec installs bookos.png)
if [ -f "$STAGE/logos/bookos.svg" ] && command -v rsvg-convert >/dev/null; then
    rsvg-convert -w 256 -h 256 "$STAGE/logos/bookos.svg" -o "$STAGE/logos/bookos.png"
    say "logos: rasterized bookos.png"
else
    warn "bookos.png NOT generated (install librsvg2-tools or add it by hand)"
fi

# ── Wallpapers ──────────────────────────────────────────────────────────
# Todas las versiones, cada una en <versión>/Wallpapers-<versión>: como en
# macOS, la galería enseña la actual y detrás las anteriores.
WP_DIRS=("$ROOT"/BookOS-Wallpapers/*/Wallpapers-*)
if [ -d "${WP_DIRS[0]}" ]; then
    for d in "${WP_DIRS[@]}"; do
        rel="${d#"$ROOT"/BookOS-Wallpapers/}"
        mkdir -p "$STAGE/wallpapers/$rel"
        cp -r "$d/." "$STAGE/wallpapers/$rel/"
        say "wallpapers: $rel"
    done
else
    warn "no wallpapers dir found"
fi

# ── Plymouth boot splash ────────────────────────────────────────────────
# NOTE: BookOS-Loading-System currently holds a Plasma *splash* (look-and-feel
# QML), which is NOT a Plymouth boot theme. A real Plymouth theme needs a
# bookos.plymouth + bookos.script + images. Until that exists, fall back to a
# minimal two-step theme so the boot doesn't show the Fedora logo.
if [ -f "$ROOT/BookOS-Loading-System/plymouth/bookos.plymouth" ]; then
    cp -r "$ROOT/BookOS-Loading-System/plymouth/." "$STAGE/plymouth-theme/"
    say "plymouth-theme: copied"
else
    warn "NO real Plymouth theme — generating a minimal fallback (logo on bg)"
    cat > "$STAGE/plymouth-theme/bookos.plymouth" <<EOF
[Plymouth Theme]
Name=BookOS
Description=BookOS boot splash
ModuleName=script
[script]
ImageDir=/usr/share/plymouth/themes/bookos
ScriptFile=/usr/share/plymouth/themes/bookos/bookos.script
EOF
    cat > "$STAGE/plymouth-theme/bookos.script" <<'EOF'
Window.SetBackgroundTopColor(0.04, 0.04, 0.05);
Window.SetBackgroundBottomColor(0.04, 0.04, 0.05);
logo.image = Image("logo.png");
logo.sprite = Sprite(logo.image);
logo.sprite.SetX(Window.GetWidth()/2 - logo.image.GetWidth()/2);
logo.sprite.SetY(Window.GetHeight()/2 - logo.image.GetHeight()/2);
EOF
    [ -f "$STAGE/logos/bookos.png" ] && cp "$STAGE/logos/bookos.png" "$STAGE/plymouth-theme/logo.png" || true
fi

# ── Tema de GRUB (menú de arranque) ─────────────────────────────────────
# A diferencia del de Plymouth, aquí NO hay fallback generado: un theme.txt
# improvisado se ve peor que el texto plano de GRUB, y el post-script de
# Anaconda solo pone GRUB_THEME si el fichero existe. Sin BookOS-GRUB, el menú
# queda en texto —correcto, solo que sin diseño— y el %post --erroronfail del
# kickstart aborta el build de la ISO para que nadie lo publique sin querer.
if [ -f "$ROOT/BookOS-GRUB/theme.txt" ]; then
    cp -r "$ROOT/BookOS-GRUB/." "$STAGE/grub-theme/"
    # Los scripts generadores no pintan nada dentro del RPM.
    rm -f "$STAGE/grub-theme/build-assets.py" \
          "$STAGE/grub-theme/build-fonts.sh" \
          "$STAGE/grub-theme/README.md"
    rm -rf "$STAGE/grub-theme/.git" "$STAGE/grub-theme/__pycache__"
    say "grub-theme: copied ($(find "$STAGE/grub-theme" -type f | wc -l) ficheros)"
else
    warn "NO hay tema de GRUB ($ROOT/BookOS-GRUB/theme.txt) — el menú de arranque saldrá en texto plano"
fi

# ── Fuentes (Nunito OFL, sustituye SN Pro) ──────────────────────────────
if [ -d "$ROOT/BookOS-Fonts" ]; then
    cp -r "$ROOT/BookOS-Fonts/." "$STAGE/fonts/"
    say "fonts: Nunito + alias fontconfig SN Pro"
fi

# ── Anaconda installer branding (pixmaps + WebUI CSS) ───────────────────
if [ -d "$ROOT/BookOS-Anaconda" ]; then
    [ -d "$ROOT/BookOS-Anaconda/pixmaps" ]   && cp -r "$ROOT/BookOS-Anaconda/pixmaps"   "$STAGE/anaconda/pixmaps"
    [ -d "$ROOT/BookOS-Anaconda/theme" ]     && cp -r "$ROOT/BookOS-Anaconda/theme"     "$STAGE/anaconda/theme"
    # Las copias de seguridad del CSS se guardan ahí al lado; no son del tema.
    rm -f "$STAGE"/anaconda/theme/*.bak
    # Se regeneran desde Icons/propio en vez de fiarse de la copia de theme/:
    # si alguien cambia un icono y no la refresca, la ISO saldría con el viejo.
    rm -rf "$STAGE/anaconda/theme/iconos"
    python3 "$ROOT/BookOS-Anaconda/scripts/generar-iconos.py" "$STAGE/anaconda/theme/iconos"
    # product.d/bookos.conf drives the installer's btrfs default partitioning
    # AND the official WebUI stylesheet — without it Anaconda falls back to
    # ext4 + plain look.
    if [ -d "$ROOT/BookOS-Anaconda/product.d" ]; then
        cp -r "$ROOT/BookOS-Anaconda/product.d" "$STAGE/anaconda/product.d"
        # Anaconda uses [Product] for the visible installer name. Older
        # checkouts only had the profile/storage sections and inherited
        # "Fedora 44" from the base profile.
        profile="$STAGE/anaconda/product.d/bookos.conf"
        if ! grep -q '^product_name[[:space:]]*=[[:space:]]*BookOS$' "$profile"; then
            sed -i '1i\[Product]\nproduct_name = BookOS\n\n[Base Product]\nproduct_name = Fedora\n' "$profile"
        fi
    fi
    [ -d "$ROOT/BookOS-Anaconda/addon" ]     && cp -r "$ROOT/BookOS-Anaconda/addon"     "$STAGE/anaconda/addon"
    say "anaconda: pixmaps + theme CSS + product.d + addon"
else
    warn "no BookOS-Anaconda dir — installer keeps Fedora look"
fi

# ── Cockpit (administración web de la edición servidor) ─────────────────
# El CSS vive en BookOS-ISO; las imágenes salen del mismo logo que el resto.
# Sin favicon.ico propio, Cockpit serviría el de branding/fedora: busca cada
# fichero por ID y, si falta, por ID_LIKE.
mkdir -p "$STAGE/cockpit"
cp "$ROOT/BookOS-ISO/rpm/cockpit-branding/branding.css" "$STAGE/cockpit/"
if [ -f "$STAGE/logos/bookos.svg" ] && command -v rsvg-convert >/dev/null && command -v magick >/dev/null; then
    # El SVG deja medio lienzo de margen (el icono ocupa 96 de cada 192 px):
    # se recorta para que el logo llene la caja que le da el CSS.
    rsvg-convert -w 768 -h 768 "$STAGE/logos/bookos.svg" -o "$STAGE/cockpit/grande.png"
    magick "$STAGE/cockpit/grande.png" -trim +repage "$STAGE/cockpit/grande.png"
    magick "$STAGE/cockpit/grande.png" -resize 192x192 "$STAGE/cockpit/logo.png"
    magick "$STAGE/cockpit/grande.png" -resize 180x180 "$STAGE/cockpit/apple-touch-icon.png"
    magick "$STAGE/cockpit/grande.png" -define icon:auto-resize=64,32,16 "$STAGE/cockpit/favicon.ico"
    rm "$STAGE/cockpit/grande.png"
    say "cockpit: branding.css + logo, apple-touch-icon y favicon"
else
    warn "cockpit: faltan rsvg-convert o magick; el spec no encontrará logo.png ni favicon.ico"
fi

# ── Pack ────────────────────────────────────────────────────────────────
# Resolve the real user's home even under sudo, so the tarball lands where the
# non-root `rpmbuild` reads from (not /root/rpmbuild/SOURCES).
USER_HOME="${SUDO_USER:+/home/$SUDO_USER}"
OUT="${RPM_TOPDIR:-${USER_HOME:-$HOME}/rpmbuild}/SOURCES/bookos-branding-${VERSION}.tar.gz"
mkdir -p "$(dirname "$OUT")"
tar -C "$(dirname "$STAGE")" -czf "$OUT" "bookos-branding-${VERSION}"
rm -rf "$(dirname "$STAGE")"
echo "[✓] $OUT"
echo "    Build:  rpmbuild -bb $ROOT/BookOS-ISO/rpm/bookos-branding.spec"
