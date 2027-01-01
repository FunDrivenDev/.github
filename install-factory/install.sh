#!/usr/bin/env bash
# The step of action.yml: reads factory's formula on the Homebrew tap, downloads the
# Linux archive it names for this machine, checks its sha256, and adds its folder to
# GITHUB_PATH.
set -euo pipefail

case $(uname -s)/$(uname -m) in
    Linux/x86_64) arch=amd64 ;;
    Linux/aarch64) arch=arm64 ;;
    *)
        echo "install-factory: Linux on x86_64 or aarch64 only, not $(uname -s)/$(uname -m)" >&2
        exit 1
        ;;
esac

formula=$(gh api repos/FunDrivenDev/homebrew-tap/contents/Formula/factory.rb -H 'Accept: application/vnd.github.raw')
version=$(sed -n 's/^ *version "\([0-9.]*\)"$/\1/p' <<<"$formula")
archive=factory_${version}_linux_$arch.tar.gz
# The sha256 line follows the url line that names the archive.
sha=$(grep -A1 "_linux_$arch\.tar\.gz\"" <<<"$formula" | sed -n 's/^ *sha256 "\([0-9a-f]*\)"$/\1/p')
[[ -n $version && ${#sha} -eq 64 ]] || {
    echo "install-factory: the tap's formula names no version or no checksum for linux $arch" >&2
    exit 1
}

dir=$RUNNER_TEMP/factory-$version
mkdir -p "$dir"
curl --fail --silent --show-error --location --retry 3 --output "$dir/$archive" \
    "https://github.com/FunDrivenDev/homebrew-tap/releases/download/factory-$version/$archive"
echo "$sha  $dir/$archive" | sha256sum --check --quiet
tar -xzf "$dir/$archive" -C "$dir" factory
echo "$dir" >>"$GITHUB_PATH"
"$dir/factory" --version
