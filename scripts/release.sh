#!/usr/bin/env bash
# Usage: release.sh <vX.Y.Z> [dry-run|publish]. Releases just-helpers/just-helpers as it is on
# main: tags main's head and attaches the file, unchanged, as the release's one
# asset. The tag also versions the actions (ci-tree-passed, install-factory),
# which other repos pin by its commit. dry-run (the default) runs the guards and
# prints the release command.
# The version is the caller's: a breaking change of a command (its arguments,
# its output, its exit status) bumps the major.
set -euo pipefail

version=$1
mode=${2:-dry-run}
[[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "release.sh: '$version' is no vX.Y.Z version" >&2
    exit 2
}
[[ $mode == dry-run || $mode == publish ]] || {
    echo "release.sh: unknown mode '$mode': dry-run or publish" >&2
    exit 2
}

git fetch --quiet --tags origin main
head=$(git rev-parse HEAD)
[[ -z $(git status --porcelain) && $head == "$(git rev-parse origin/main)" ]] || {
    echo "release.sh: a release is cut from a clean checkout of origin/main" >&2
    exit 1
}
if git rev-parse --verify --quiet "refs/tags/$version" >/dev/null; then
    echo "release.sh: $version exists already: a published version never changes, pick the next one" >&2
    exit 1
fi
scripts/test.sh all >/dev/null

release=(gh release create "$version" just-helpers/just-helpers --repo FunDrivenDev/.github
    --target "$head" --title "just-helpers $version" --generate-notes)
if [[ $mode == dry-run ]]; then
    printf 'would run:'
    printf ' %q' "${release[@]}"
    printf '\n'
else
    "${release[@]}"
fi
