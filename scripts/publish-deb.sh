#!/usr/bin/env bash
set -Eeuo pipefail

package="$1"
suite="$2"
: "${VDM_PACKAGES_URL:?Set the VDM registry base URL}"
: "${VDM_PACKAGES_USER:?Set the VDM publisher username}"
: "${VDM_PACKAGES_TOKEN:?Set the VDM publisher token}"

if [[ ! "$VDM_PACKAGES_URL" =~ ^https://[^/?#@]+/?$ ]]; then
    printf 'VDM_PACKAGES_URL must be an HTTPS origin.\n' >&2
    exit 1
fi
case "$suite" in noble|noble-preview|resolute|resolute-preview) ;; *) exit 2 ;; esac

name="$(dpkg-deb -f "$package" Package)"
version="$(dpkg-deb -f "$package" Version)"
architecture="$(dpkg-deb -f "$package" Architecture)"
[[ "$name" == getbible-life && "$architecture" == amd64 ]]
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.~][0-9A-Za-z.~]+)?$ ]]
filename="${name}_${version}_${architecture}.deb"
[[ "${package##*/}" == "${name}_${version}_${suite%-preview}_${architecture}.deb" ]]

pool="${VDM_PACKAGES_URL%/}/api/packages/getBible/debian/pool/${suite}/main"
url="$pool/$filename"
mkdir -p registry-deb
served="registry-deb/$filename"
status="$(curl --silent --show-error --max-time 120 --output "$served" --write-out '%{http_code}' "$url")"
case "$status" in
    200) ;;
    404)
        status="$(curl --silent --show-error --max-time 120 --output /dev/null --write-out '%{http_code}' \
            --user "$VDM_PACKAGES_USER:$VDM_PACKAGES_TOKEN" --upload-file "$package" "$pool/upload")"
        case "$status" in
            201|409) ;;
            *) printf 'VDM upload failed (HTTP %s).\n' "$status" >&2; exit 1 ;;
        esac
        curl --fail --silent --show-error --retry 3 --max-time 120 --output "$served" "$url"
        ;;
    *) printf 'VDM download failed (HTTP %s).\n' "$status" >&2; exit 1 ;;
esac

if ! cmp -s "$package" "$served"; then
    printf 'Registry file differs from the tested DEB at %s.\n' "$url" >&2
    exit 1
fi

{
    printf 'path=%s\n' "$served"
    printf 'url=%s\n' "$url"
    printf 'sha256=%s\n' "$(sha256sum "$served" | cut -d ' ' -f 1)"
} >> "$GITHUB_OUTPUT"
