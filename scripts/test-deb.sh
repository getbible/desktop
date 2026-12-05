#!/usr/bin/env bash
set -Eeuo pipefail

root_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${root_dir}/generated/app.env"

package="$(realpath -- "$1")"
[[ "$(dpkg-deb -f "$package" Package)" == "$WEBAPP_SLUG" ]]
[[ "$(dpkg-deb -f "$package" Version)" == "${WEBAPP_VERSION//-/~}" ]]
[[ "$(dpkg-deb -f "$package" Architecture)" == amd64 ]]
depends="$(dpkg-deb -f "$package" Depends)"
[[ "$depends" == *libgtk-3-0* && "$depends" == *libwebkit2gtk-4.1-0* ]]

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
export XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache"
export WEBKIT_DISABLE_COMPOSITING_MODE=1

# Rehearse a first upgrade using the same payload with an earlier version.
dpkg-deb -R "$package" "$work/previous"
sed -i 's/^Version:.*/Version: 0~upgrade-test/' "$work/previous/DEBIAN/control"
dpkg --compare-versions '0~upgrade-test' lt "${WEBAPP_VERSION//-/~}"
dpkg-deb --root-owner-group --build "$work/previous" "$work/previous.deb"
sudo apt-get install --yes "$work/previous.deb"

grep -Fx "Exec=${WEBAPP_SLUG}" "/usr/share/applications/${WEBAPP_ID}.desktop"
test -r "/usr/share/icons/hicolor/256x256/apps/${WEBAPP_ID}.png"

# Launch the installed app and wait for its WebKit profile directory.
dbus-run-session -- xvfb-run -a bash -euc '
    "$1" &
    app=$!
    trap '\''kill "$app" 2>/dev/null || true; wait "$app" 2>/dev/null || true'\'' EXIT
    for ((i = 0; i < 30; i++)); do
        kill -0 "$app"
        [[ ! -d "$2" ]] || exit 0
        sleep 1
    done
    printf "WebKit profile did not initialise\n" >&2
    exit 1
' _ "/usr/bin/${WEBAPP_SLUG}" "$XDG_DATA_HOME/$WEBAPP_ID"

profile_fixture="$XDG_DATA_HOME/$WEBAPP_ID/upgrade-fixture"
printf 'Existing profile data\n' > "$profile_fixture"
sha256sum "$profile_fixture" > "$work/profile.sha256"
sudo apt-get install --yes "$package"
[[ "$(dpkg-query -W -f='${Version}' "$WEBAPP_SLUG")" == "${WEBAPP_VERSION//-/~}" ]]
sha256sum --check "$work/profile.sha256"
sudo apt-get remove --yes "$WEBAPP_SLUG"
sha256sum --check "$work/profile.sha256"
