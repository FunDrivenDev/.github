#!/usr/bin/env bash
# Usage: test.sh. Tests install.sh against a fake tap: gh, curl and uname are stubs.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin" "$tmp/pack"
printf '#!/usr/bin/env bash\necho "factory 1.2.3"\n' >"$tmp/pack/factory"
chmod +x "$tmp/pack/factory"
tar -czf "$tmp/archive.tar.gz" -C "$tmp/pack" factory
if command -v sha256sum >/dev/null; then sum=$(sha256sum "$tmp/archive.tar.gz"); else sum=$(shasum -a 256 "$tmp/archive.tar.gz"); fi
sum=${sum%% *}

cat >"$tmp/bin/gh" <<'GH'
#!/usr/bin/env bash
cat "$FORMULA"
GH
cat >"$tmp/bin/uname" <<'UNAME'
#!/usr/bin/env bash
if [[ $1 == -s ]]; then echo "$OS"; else echo "$MACHINE"; fi
UNAME
cat >"$tmp/bin/curl" <<'CURL'
#!/usr/bin/env bash
while [[ $1 != --output ]]; do shift; done
echo "$3" >"$URL"
cp "$ARCHIVE" "$2"
CURL
# macOS has no sha256sum everywhere: the laptop's stands for it.
cat >"$tmp/bin/sha256sum" <<'SUM'
#!/usr/bin/env bash
exec shasum -a 256 --check --quiet
SUM
chmod +x "$tmp"/bin/*
export PATH=$tmp/bin:$PATH ARCHIVE=$tmp/archive.tar.gz URL=$tmp/url FORMULA=$tmp/formula.rb

# formula <amd64's sha256>
formula() {
    cat >"$FORMULA" <<RB
  version "1.2.3"
  on_macos do
      url "https://example.com/factory_#{version}_darwin_amd64.tar.gz"
      sha256 "$(printf 'd%.0s' {1..64})"
  end
  on_linux do
      url "https://example.com/factory_#{version}_linux_arm64.tar.gz"
      sha256 "$(printf 'a%.0s' {1..64})"
      url "https://example.com/factory_#{version}_linux_amd64.tar.gz"
      sha256 "$1"
  end
RB
}

failures=0
# expect <case> <ok|fail> <os> <machine>
expect() {
    export RUNNER_TEMP=$tmp/run-$RANDOM GITHUB_PATH=$tmp/path
    mkdir -p "$RUNNER_TEMP"
    : >"$GITHUB_PATH"
    : >"$URL"
    local got=ok
    OS=$3 MACHINE=$4 "$here/install.sh" >"$tmp/out" 2>&1 || got=fail
    if [[ $got == ok && $("$(cat "$GITHUB_PATH")/factory") != "factory 1.2.3" ]]; then got="no factory on the PATH"; fi
    if [[ $got == fail && -s $GITHUB_PATH ]]; then got="on the PATH all the same"; fi
    if [[ $got == "$2" ]]; then
        echo "ok   install-factory: $1"
    else
        echo "FAIL install-factory: $1: expected $2, got $got: $(cat "$tmp/out")"
        failures=$((failures + 1))
    fi
}

formula "$sum"
expect "the archive the formula names" ok Linux x86_64
grep -qx 'https://github.com/FunDrivenDev/homebrew-tap/releases/download/factory-1.2.3/factory_1.2.3_linux_amd64.tar.gz' "$URL" || {
    echo "FAIL install-factory: it downloads $(cat "$URL")"
    failures=$((failures + 1))
}
expect "a checksum that differs (arm64's)" fail Linux aarch64
expect "a Mac" fail Darwin arm64
formula ""
expect "a formula with no checksum" fail Linux x86_64
exit $((failures > 0))
