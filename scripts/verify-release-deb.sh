#!/usr/bin/env bash
# Run on the matching Ubuntu amd64 runner. Arguments are the verified registry
# DEB and APT suite. VDM_PACKAGES_URL is the configured registry HTTPS origin.
set -euo pipefail

deb="$(realpath "$1")"
suite="$2"
feed="${VDM_PACKAGES_URL%/}/api/packages/getBible/debian"
name="$(dpkg-deb -f "$deb" Package)"
version="$(dpkg-deb -f "$deb" Version)"
source /etc/os-release
[[ "$ID" == ubuntu && "${suite%-preview}" == "$VERSION_CODENAME" ]]
filename="${name}_${version}_${VERSION_CODENAME}_amd64.deb"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

# Compare the asset actually published by GitHub with the anonymous pool file.
gh release download "$RELEASE_TAG" --repo "$GITHUB_REPOSITORY" --pattern "$filename" --dir "$work/github"
cmp "$work/github/$filename" "$deb"

key="$work/getbible.asc"
curl --fail --show-error --silent --proto '=https' --retry 3 --output "$key" "$feed/repository.key"
fingerprint="$(gpg --batch --with-colons --show-keys "$key" |
    awk -F: '$1=="pub"{primary=1} $1=="fpr" && primary {print $10; primary=0}')"
[[ "$fingerprint" == 588F09B0F298AB9F4C95524905DB97D4B93E1C04 ]] || {
    printf 'Unexpected GetBible APT signing fingerprint: %s\n' "$fingerprint" >&2
    exit 1
}
sudo install -d -m 0755 /etc/apt/keyrings
sudo install -m 0644 "$key" /etc/apt/keyrings/gitea-getbible.asc
source_file=/etc/apt/sources.list.d/getbible.sources
sudo tee "$source_file" >/dev/null <<SOURCE
Types: deb
URIs: $feed
Suites: $suite
Components: main
Architectures: amd64
Signed-By: /etc/apt/keyrings/gitea-getbible.asc
SOURCE

bash .github/scripts/configure-ubuntu-mirror.sh
# Limit the verification download to this signed source. Allow Ubuntu sources
# to provide GTK/WebKit and the remaining dependencies during installation.
apt_source=(-o "Dir::Etc::sourcelist=$source_file" -o Dir::Etc::sourceparts=-)
sudo apt-get "${apt_source[@]}" -o APT::Get::List-Cleanup=0 -o APT::Update::Error-Mode=any update
apt-cache "${apt_source[@]}" policy "$name"
(cd "$work" && apt-get "${apt_source[@]}" download "$name=$version")
downloaded=("$work"/*.deb)
(( ${#downloaded[@]} == 1 ))
cmp "${downloaded[0]}" "$deb"
# If this suite has an older release, test an upgrade from its newest predecessor.
previous=''
versions="$(apt-cache "${apt_source[@]}" madison "$name" | awk '{print $3}')"
for candidate in $versions; do
    if dpkg --compare-versions "$candidate" lt "$version" &&
       { [[ -z "$previous" ]] || dpkg --compare-versions "$candidate" gt "$previous"; }; then
        previous="$candidate"
    fi
done
if [[ -n "$previous" ]]; then
    sudo apt-get install --yes "$name=$previous"
    [[ "$(dpkg-query -W -f='${Version}' "$name")" == "$previous" ]]
    sudo apt-get install --yes --only-upgrade "$name=$version"
    printf 'Upgraded %s from %s to %s through signed APT.\n' "$name" "$previous" "$version" | tee -a "$GITHUB_STEP_SUMMARY"
else
    sudo apt-get install --yes "$name=$version"
fi
[[ "$(dpkg-query -W -f='${Status} ${Version}' "$name")" == "install ok installed $version" ]]
test -x "/usr/bin/$name"
printf 'Verified signed APT installation of %s %s. Registry primary key: %s\n' "$name" "$version" "$fingerprint" | tee -a "$GITHUB_STEP_SUMMARY"
