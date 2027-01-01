#!/usr/bin/env bash
# Usage: test.sh. Tests tree-passed.sh against a fake gh.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
# RUNS: the "<tree> <head>" lines of the runs, or fail. Heads: new contains the previous
# head (old), stale does not, gone is unknown to GitHub.
cat >"$tmp/bin/gh" <<'GH'
#!/usr/bin/env bash
echo "$*" >>"$CALLS"
case $2 in
    repos/o/r/actions/workflows/checks.yml/runs\?status=success*)
        [[ $RUNS != fail ]] || exit 1
        printf '%s\n' "$RUNS" ;;
    repos/o/r/compare/old...new) echo ahead ;;
    repos/o/r/compare/old...stale) echo diverged ;;
    *) exit 1 ;;
esac
GH
chmod +x "$tmp/bin/gh"
export PATH=$tmp/bin:$PATH CALLS=$tmp/calls GITHUB_OUTPUT=$tmp/output
export GITHUB_REPOSITORY=o/r GITHUB_WORKFLOW_REF=o/r/.github/workflows/checks.yml@refs/heads/main

failures=0
# expect <case> <expected output> <expected gh calls> <TREE> <RUNS>
expect() {
    : >"$CALLS"
    : >"$GITHUB_OUTPUT"
    local got
    got=$(TREE=$4 BEFORE=old RUNS=$5 "$here/tree-passed.sh" >/dev/null && cat "$GITHUB_OUTPUT") || got="exit $?"
    got+=" calls=$(wc -l <"$CALLS" | tr -d ' ')"
    if [[ $got == "$2 calls=$3" ]]; then
        echo "ok   ci-tree-passed: $1"
    else
        echo "FAIL ci-tree-passed: $1: expected [$2 calls=$3], got [$got]"
        failures=$((failures + 1))
    fi
}

expect "a tree that passed on an up-to-date branch" passed=true 2 aaa $'bbb new\naaa new'
expect "a new tree" passed=false 1 aaa $'bbb new\nccc new'
expect "part of a hash is no match" passed=false 1 aaa "aaab new"
expect "an older run of the same tree, without main's previous head" passed=false 2 aaa "aaa stale"
expect "an older run, then the pull request's" passed=true 3 aaa $'aaa stale\naaa new'
expect "a head GitHub no longer knows" passed=false 2 aaa "aaa gone"
expect "no run yet" passed=false 1 aaa ""
expect "no tree: another event than a push" passed=false 0 "" "aaa new"
expect "an API that fails" passed=false 1 aaa fail
exit $((failures > 0))
