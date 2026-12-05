#!/usr/bin/env bash
set -Eeuo pipefail

# Build on the target distribution; ABI requirements come from dpkg-shlibdeps.
suite="$1"
source /etc/os-release
[[ "$ID" == ubuntu && "$VERSION_CODENAME" == "$suite" && "$(dpkg --print-architecture)" == amd64 ]]
export SOURCE_DATE_EPOCH
SOURCE_DATE_EPOCH="$(git log -1 --format=%ct)"
mkdir -p dist/ubuntu
case "$suite" in
    noble)
        bash scripts/package-linux.sh
        cp dist/linux/*.tar.gz dist/ubuntu/
        ;;
    resolute)
        bash scripts/build-linux.sh --build-dir build-linux
        ;;
    *) exit 2 ;;
esac
cpack --config build-linux/CPackConfig.cmake -G DEB -B dist/linux
debs=(dist/linux/*.deb)
[[ ${#debs[@]} -eq 1 && -f "${debs[0]}" ]]
deb="${debs[0]}"
bash scripts/test-deb.sh "$deb"
filename="${deb##*/}"
mv "$deb" "dist/ubuntu/${filename%_amd64.deb}_${suite}_amd64.deb"
