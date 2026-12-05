#!/usr/bin/env bash
set -euo pipefail

# Keep the runner's suites, components and signing key. Validate the indexes
# and a package through APT itself before installing a mirror configuration.
sources=/etc/apt/sources.list.d/ubuntu.sources
network_options=(-o Acquire::Retries=2 -o Acquire::http::Timeout=15 -o Acquire::https::Timeout=15)
if [[ ! -f "$sources" ]]; then
    sudo apt-get "${network_options[@]}" -o APT::Update::Error-Mode=any update
    exit
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
candidate="$work/ubuntu.sources"
# Limit the probe to Ubuntu, while retaining cached lists for other sources.
ubuntu_options=(
    "${network_options[@]}"
    -o "Dir::Etc::sourcelist=$candidate"
    -o Dir::Etc::sourceparts=-
    -o APT::Get::List-Cleanup=false
)
for mirror in \
    https://mirror.math.princeton.edu/pub/ubuntu \
    https://archive.ubuntu.com/ubuntu \
    https://mirrors.kernel.org/ubuntu; do
    sed "s|^URIs:.*|URIs: $mirror|" "$sources" > "$candidate"
    if sudo apt-get "${ubuntu_options[@]}" -o APT::Update::Error-Mode=any update &&
        (cd "$work" && apt-get "${ubuntu_options[@]}" download libglx0); then
        sudo install -m 0644 "$candidate" "$sources"
        printf 'Using verified Ubuntu package mirror %s\n' "$mirror"
        # Refresh the runner's other configured repositories as usual.
        sudo apt-get "${network_options[@]}" update
        exit
    fi
    printf 'Ubuntu package mirror failed APT verification: %s\n' "$mirror" >&2
done

printf 'No Ubuntu package mirror passed its index and download checks.\n' >&2
exit 1
