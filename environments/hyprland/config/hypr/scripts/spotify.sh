#!/usr/bin/env bash
set -euo pipefail

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/spotify-launcher"
mkdir -p "$cache_dir"
exec 9>"${XDG_RUNTIME_DIR:-$cache_dir}/spotify-spicetify.lock"
flock 9

if ! pgrep -u "$UID" -x spotify >/dev/null; then
    spotify_path="${XDG_DATA_HOME:-$HOME/.local/share}/spotify-launcher/install/usr/share/spotify"
    patched_config="$spotify_path/Apps/xpui/spicetify-config.json"
    log="$cache_dir/spicetify.log"

    # Let the launcher update the client before checking whether its patch survived.
    spotify-launcher --no-exec --download-attempts 1 >"$log" 2>&1 || true
    if [[ -f "$spotify_path/Apps/xpui.spa" && ! -f "$patched_config" ]]; then
        if ! spicetify backup apply --no-restart >>"$log" 2>&1 || [[ ! -f "$patched_config" ]]; then
            notify-send -a Spotify 'Spicetify could not be applied' "Spotify will open. See $log for details." || true
        fi
    fi
fi

exec spotify-launcher --skip-update "$@" 9>&-
