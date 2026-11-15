#!/usr/bin/env bash
# BookOS — abre bookos-shell en la carpeta dada (lanzador bookos-terminal.desktop).
set -eu
target="${1:-$PWD}"
[ -d "$target" ] || target="$(dirname "$target")"
cd "$target"
exec bookos-shell
