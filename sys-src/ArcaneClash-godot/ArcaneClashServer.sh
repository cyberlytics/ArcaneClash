#!/bin/sh
echo -ne '\033c\033]0;Arcane Clash\a'
base_path="$(dirname "$(realpath "$0")")"
"$base_path/ArcaneClashServer.x86_64" "$@"
