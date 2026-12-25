#!/usr/bin/env bash
# Usage: test.sh [bash]. Tests just-helpers/just-helpers, run by the given bash (the first on the
# PATH by default), in throwaway repos under a temp dir.
set -euo pipefail

tool=$(cd "$(dirname "$0")" && pwd)/just-helpers
shell=$(command -v "${1:-bash}")
# A git hook exports GIT_DIR and the like: clear them, or git would act on the real repo.
# shellcheck disable=SC2046
unset $(git rev-parse --local-env-vars)
tmp=$(mktemp -d)
repo=$(mktemp -d)
trap 'rm -rf "$tmp" "$repo"' EXIT
# No global git config, so no hook and no identity from the machine.
export HOME=$tmp XDG_CONFIG_HOME=$tmp/.config GIT_CONFIG_NOSYSTEM=1 LC_ALL=C
unset CHECKS_BASE TOOLCHAIN

failures=0
# verdict <case> <expected> <got>
verdict() {
    if [[ $3 == "$2" ]]; then
        echo "ok   $1"
    else
        echo "FAIL $1: expected [$2], got [$3]"
        failures=$((failures + 1))
    fi
}
# files <case> <expected> <scope> [pattern]: the files printed, on one line.
files() {
    local name=$1 want=$2
    shift 2
    verdict "files: $name" "$want" "$("$shell" "$tool" files "$@" | sort | tr '\n' ' ')"
}
# status <case> <expected> <argument>...: the exit status.
status() {
    local name=$1 want=$2 got=0
    shift 2
    "$shell" "$tool" "$@" >"$tmp/out" 2>&1 || got=$?
    verdict "$name" "$want" "$got"
}

cd "$repo"
git init -q -b main
git config user.name test
git config user.email test@example.com
export TOOLCHAIN='^(mise\.toml|justfile)$'
mkdir src
echo a >src/app.go
echo r >README.md
echo t >mise.toml
echo o >old.go
echo k >kept.go
echo ignored.log >.gitignore
git add -A
git commit -qm init
git update-ref refs/remotes/origin/main HEAD
git switch -qc topic
every="kept.go new.go old.go src/app.go "

files "changed, no change: nothing" "" changed
files "staged, nothing staged: nothing" "" staged
echo u >untracked.go
echo i >ignored.log
files "all lists tracked and untracked files, not ignored ones" \
    ".gitignore README.md kept.go mise.toml old.go src/app.go untracked.go " all
files "a pattern narrows the files" "kept.go old.go src/app.go untracked.go " all '\.go$'
files "a pattern may start with a dash" "" all '-x'
rm untracked.go

echo c >café.go
files "a non-ASCII path is listed as is" "café.go kept.go old.go src/app.go " all '\.go$'
rm café.go
echo s >'a file.go'
files "a path with a space is one line" "a file.go kept.go old.go src/app.go " all '\.go$'
rm 'a file.go'
echo q >'a"quote.go'
echo q >'back\slash.go'
files "quotes and backslashes are listed as they are" \
    'a"quote.go back\slash.go kept.go old.go src/app.go ' all '\.go$'
rm 'a"quote.go' 'back\slash.go'

echo r2 >>README.md
git commit -qam docs
files "changed, docs only: no code file" "" changed '\.go$'
files "changed, docs only: the doc" "README.md " changed

echo a2 >>src/app.go
echo n >new.go
files "changed counts uncommitted and untracked files" "README.md new.go src/app.go " changed
files "changed, code: the changed code files" "new.go src/app.go " changed '\.go$'
git add src/app.go
files "staged lists the index alone" "src/app.go " staged

echo t2 >>mise.toml
files "changed, toolchain: every file" "$every" changed '\.go$'
TOOLCHAIN='' files "changed, no TOOLCHAIN set: the changed files" "new.go src/app.go " changed '\.go$'
git add mise.toml
files "staged, toolchain: the index alone" "mise.toml src/app.go " staged
git reset -q mise.toml
git checkout -q mise.toml
CHECKS_BASE=missing files "changed with no merge-base: every file" "$every" changed '\.go$'
CHECKS_BASE=HEAD files "CHECKS_BASE moves the base" "new.go src/app.go " changed

git rm -q old.go
files "staged, a deletion: the index alone" "src/app.go " staged
git commit -qm delete
files "changed, a deletion: every file left" "kept.go new.go src/app.go " changed '\.go$'
git update-ref refs/remotes/origin/main HEAD
git mv kept.go moved.go
files "staged, a rename: the new name alone" "moved.go " staged
files "changed, a rename: every file" "moved.go new.go src/app.go " changed '\.go$'

got=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
    "$shell" "$tool" files all | { read -r _; } || got=$?
done
verdict "files: a reader that stops at the first line gets a success" 0 "$got"
got=0
"$shell" "$tool" files all >&- 2>/dev/null || got=$?
verdict "files: a list that cannot be written fails" 1 "$got"
cd src
status "files: a folder below the root is a wrong call" 2 files changed
cd ..

status "files: an unknown scope is a wrong call" 2 files nope
status "files: no scope is a wrong call" 2 files
status "files: a third argument is a wrong call" 2 files all . x
status "files: a bad pattern is a wrong call, not an empty list" 2 files all '('
TOOLCHAIN='(' status "files: a bad TOOLCHAIN is a wrong call" 2 files changed
mkdir "$tmp/plain"
cd "$tmp/plain"
got=0
GIT_CEILING_DIRECTORIES=$tmp "$shell" "$tool" files all >/dev/null 2>&1 || got=$?
verdict "files: outside a repo it fails" yes "$([[ $got -ne 0 ]] && echo yes || echo no)"

status "ci-verdict: success and skipped pass" 0 ci-verdict success skipped
verdict "ci-verdict: it says so" "every needed check passed (success skipped)" "$(<"$tmp/out")"
status "ci-verdict: a failure fails" 1 ci-verdict success failure
verdict "ci-verdict: it names the result" "a needed check ended in: failure" "$(<"$tmp/out")"
status "ci-verdict: a cancelled job fails" 1 ci-verdict cancelled success
status "ci-verdict: no result is a wrong call" 2 ci-verdict

mise='set shell := ["mise", "exec", "--", "bash", "-euo", "pipefail", "-c"]'
# justfile <case> <expected> <body>: check-justfile's exit status on that file.
justfile() {
    printf '%s\n' "$3" >"$tmp/plain/test.just"
    status "check-justfile: $1" "$2" check-justfile test.just
}
justfile "the mise shell passes" 0 "$mise"$'\n\ntest:\n    cargo test'
justfile "a recipe named script passes" 0 "$mise"$'\n\nscript:\n    cargo test'
justfile "no shell line fails" 1 $'test:\n    cargo test'
justfile "a bash shell fails" 1 $'set shell := ["bash", "-euo", "pipefail", "-c"]\n\ntest:\n    cargo test'
justfile "a shebang recipe fails" 1 "$mise"$'\n\ntest:\n    #!/usr/bin/env bash\n    cargo test'
justfile "a [script] recipe fails" 1 "$mise"$'\n\n[script]\ntest:\n    cargo test'
justfile "a [script(...)] recipe fails" 1 "$mise"$'\n\n[script("python3")]\ntest:\n    print(1)'
justfile "[script] behind another attribute fails" 1 "$mise"$'\n\n[private, script]\ntest:\n    cargo test'
justfile "the word script in a string passes" 0 \
    "$mise"$'\n\n[doc("Run the script that seeds it")]\n[confirm("Run the script (y/n)?")]\ntest:\n    cargo test'
justfile "a shell test on the word script passes" 0 "$mise"$'\n\ntest kind:\n    [[ {{kind}} != script ]] || cargo test'
justfile "[script] behind a string fails" 1 "$mise"$'\n\n[doc("it\'s \\"it\\""), script]\ntest:\n    cargo test'
justfile "[script: ...] fails" 1 "$mise"$'\n\n[script: "python3"]\ntest:\n    print(1)'
justfile "[script] in a list over several lines fails" 1 \
    "$mise"$'\n\n[\n  private,\n  script("python3")\n]\ntest:\n    print(1)'
justfile "the word script in a comment passes" 0 "$mise"$'\n\n[private] # the script\ntest:\n    cargo test'
justfile "a string over several lines passes" 0 \
    "$mise"$'\n\n[confirm("""\n  Run the script [y/N]? # 1\n  """)]\ntest:\n    cargo test'
justfile "[script] behind a string over several lines fails" 1 \
    "$mise"$'\n\n[confirm("""\n  Sure [y/N]? # 1\n  """), script]\ntest:\n    cargo test'
justfile "default-script fails" 1 "$mise"$'\nset default-script\n\ntest:\n    cargo test'
justfile "default-script := false passes" 0 "$mise"$'\nset default-script := false\n\ntest:\n    cargo test'
JUST_DUMP_FORMAT=json justfile "another dump format in the environment passes" 0 "$mise"$'\n\ntest:\n    cargo test'
justfile "a file just cannot read fails" 1 "$mise"$'\n\ntest\n    cargo test'
status "check-justfile: no justfile is a wrong call" 2 check-justfile
printf '%s\n' "$mise" >justfile
status "check-justfile: it finds the justfile of the folder" 0 check-justfile

status "help prints the usage" 0 help
verdict "help: every command is named" 3 "$(grep -cE '^  just-helpers (files|ci-verdict|check-justfile) ' "$tmp/out")"
status "no command is a wrong call" 2
status "an unknown command is a wrong call" 2 nope

((failures == 0)) || {
    echo "$failures failed" >&2
    exit 1
}
