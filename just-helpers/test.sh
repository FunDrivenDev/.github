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

# good <dir>: a repo that passes, for each case to break in one place.
good() {
    mkdir -p "$1/.github/workflows"
    cat >"$1/mise.toml" <<'EOF'
[tools]
just = "1.59.0"
hk = "2.12.0"
"npm:typescript" = "7.0.2"

[settings]
lockfile = true
lockfile_platforms = ["macos-arm64", "linux-x64", "linux-arm64"]
EOF
    cat >"$1/mise.lock" <<'EOF'
lockfile_version = 4

[[tools.just]]
version = "1.59.0"

[[tools.hk]]
version = "2.12.0"

[[tools."npm:typescript"]]
version = "7.0.2"
EOF
    printf '[tools]\nnode = "26.15.0"\n' >"$1/mise.runtime.toml"
    printf 'lockfile_version = 4\n\n[[tools.node]]\nversion = "26.15.0"\n' >"$1/mise.runtime.lock"
    printf 'env = ["runtime"]\n' >"$1/.miserc.toml"
    printf 'init:\n    mise install --locked\n' >"$1/Justfile"
    printf 'amends "package://github.com/jdx/hk/releases/download/v2.12.0/hk@2.12.0#/Config.pkl"\n' >"$1/hk.pkl"
    cat >"$1/.github/workflows/ci.yml" <<'EOF'
env:
  MISE_EXEC_AUTO_INSTALL: "false"
jobs:
  check:
    steps:
      - uses: jdx/mise-action@d5574b52816a478f9d4e6529a3f6ff17a8a36785 # v5.2.8
        with:
          version: 2026.11.9
EOF
}
# mise_setup <pass|fail> <case> [command that changes the repo, run inside it]
mise_setup() {
    local want=0 dir="$tmp/mise/$2"
    [[ $1 == pass ]] || want=1
    good "$dir"
    if (($# > 2)); then (cd "$dir" && eval "$3"); fi
    status "check-mise: $2" "$want" check-mise "$dir"
}
mise_setup pass good
mise_setup fail no-mise-toml 'rm mise.toml'
mise_setup fail runtime-in-tooling 'printf "%s\n" "[tools]" "go = \"1.27.5\"" "just = \"1.59.0\"" "[settings]" "lockfile = true" "lockfile_platforms = [\"macos-arm64\"]" >mise.toml'
mise_setup fail tool-in-runtime 'printf "%s\n" "[tools]" "node = \"26.15.0\"" "jq = \"1.8.2\"" >mise.runtime.toml'
mise_setup fail runtime-not-loaded 'rm .miserc.toml'
mise_setup fail no-lockfile-setting 'sed -i.bak "/^lockfile = true/d" mise.toml'
mise_setup fail no-platforms 'sed -i.bak "/^lockfile_platforms/d" mise.toml'
mise_setup fail no-lock 'rm mise.lock'
mise_setup fail no-runtime-lock 'rm mise.runtime.lock'
mise_setup fail tool-not-locked 'sed -i.bak "/tools.hk/,/^$/d" mise.lock'
mise_setup fail init-unlocked 'printf "init:\n    mise install\n" >Justfile'
mise_setup fail init-unlocked-beside-copy 'printf "init:\n    mise install\n" >Justfile; mkdir scripts; printf "# runs mise install --locked: init does\nfail \"mise install --locked\"\n" >scripts/check-mise.sh'
verdict "check-mise: init-unlocked-beside-copy names the breach" 1 "$(grep -c 'runs mise install --locked: init does' "$tmp/out")"
mise_setup pass no-justfile 'rm Justfile'
mise_setup fail ci-no-mise-version 'sed -i.bak "/version: 2026/d" .github/workflows/ci.yml'
mise_setup fail ci-mise-too-old 'sed -i.bak "s/2026.11.9/2026.10.3/" .github/workflows/ci.yml'
mise_setup pass ci-old-mise-old-lock 'sed -i.bak "s/2026.11.9/2026.10.3/" .github/workflows/ci.yml; sed -i.bak "s/lockfile_version = 4/lockfile_version = 3/" mise.lock mise.runtime.lock'
mise_setup fail ci-auto-install 'sed -i.bak "/MISE_EXEC_AUTO_INSTALL/d" .github/workflows/ci.yml'
mise_setup fail hk-apart 'sed -i.bak "s/2\.12\.0/2.5.0/g" hk.pkl'
mise_setup pass no-workflow 'rm -r .github'
mise_setup fail two-platforms 'sed -i.bak "s/, \"linux-arm64\"//" mise.toml'
mise_setup pass init-in-script 'mkdir scripts; printf "mise install --locked\n" >scripts/init.sh; printf "init:\n    scripts/init.sh\n" >Justfile'
mise_setup pass commented-lines 'sed -i.bak "s/^\[tools\]$/[tools] # tooling/; s/^lockfile = true$/lockfile = true # always/" mise.toml'
mise_setup fail runtime-under-commented-header 'sed -i.bak "s/^\[tools\]$/[tools] # tooling/" mise.toml; printf "%s\n" "" "[tools.python]" "version = \"3.15.2\"" >>mise.toml'
mise_setup fail runtime-core-prefix 'sed -i.bak "s/^just = .*/\"core:node\" = \"26.15.0\"/" mise.toml'
mise_setup pass dotted-settings 'printf "%s\n" "settings.lockfile = true" "settings.lockfile_platforms = [\"macos-arm64\", \"linux-x64\", \"linux-arm64\"]" "[tools]" "just = \"1.59.0\"" "hk = \"2.12.0\"" "\"npm:typescript\" = \"7.0.2\"" >mise.toml'
mise_setup pass commented-step 'printf "%s\n" "      # - uses: jdx/mise-action@0000000000000000000000000000000000000000" >>.github/workflows/ci.yml'
mise_setup fail second-job-auto-install 'printf "%s\n" "jobs:" "  a:" "    env:" "      MISE_EXEC_AUTO_INSTALL: \"false\"" "    steps:" "      - uses: jdx/mise-action@d5574b52816a478f9d4e6529a3f6ff17a8a36785" "        with:" "          version: 2026.11.9" "  b:" "    steps:" "      - uses: jdx/mise-action@d5574b52816a478f9d4e6529a3f6ff17a8a36785" "        with:" "          version: 2026.11.9" >.github/workflows/ci.yml'
mise_setup pass job-env-each-job 'printf "%s\n" "jobs:" "  a:" "    env:" "      MISE_EXEC_AUTO_INSTALL: \"false\"" "    steps:" "      - uses: jdx/mise-action@d5574b52816a478f9d4e6529a3f6ff17a8a36785" "        with:" "          version: 2026.11.9" "  b:" "    env:" "      MISE_EXEC_AUTO_INSTALL: \"false\"" "    steps:" "      - uses: jdx/mise-action@d5574b52816a478f9d4e6529a3f6ff17a8a36785" "        with:" "          version: 2026.11.9" >.github/workflows/ci.yml'
mise_setup fail step-env-only 'printf "%s\n" "jobs:" "  a:" "    steps:" "      - uses: jdx/mise-action@d5574b52816a478f9d4e6529a3f6ff17a8a36785" "        with:" "          version: 2026.11.9" "        env:" "          MISE_EXEC_AUTO_INSTALL: \"false\"" "      - run: just check" >.github/workflows/ci.yml'
mise_setup pass top-env-four-spaces-single-quoted 'printf "%s\n" "env:" "    MISE_EXEC_AUTO_INSTALL: '"'"'false'"'"'" "jobs:" "    a:" "        steps:" "            - uses: jdx/mise-action@d5574b52816a478f9d4e6529a3f6ff17a8a36785" "              with:" "                  version: 2026.11.9" "    b:" "        steps:" "            - uses: jdx/mise-action@d5574b52816a478f9d4e6529a3f6ff17a8a36785" "              with:" "                  version: 2026.11.9" >.github/workflows/ci.yml'
mise_setup fail version-on-another-step 'printf "%s\n" "env:" "  MISE_EXEC_AUTO_INSTALL: \"false\"" "jobs:" "  a:" "    steps:" "      - uses: actions/setup-thing@0000000000000000000000000000000000000000" "        with:" "          version: 2026.11.9" "      - uses: jdx/mise-action@d5574b52816a478f9d4e6529a3f6ff17a8a36785" >.github/workflows/ci.yml'
mise_setup pass install-mid-line 'printf "init:\n    if true; then mise trust && mise install --locked; fi\n" >Justfile'
mise_setup fail platform-in-comment 'sed -i.bak '"'"'s/, "linux-arm64"\]/] # "linux-arm64" later/'"'"' mise.toml'
mise_setup pass platforms-multi-line 'sed -i.bak '"'"'s/^lockfile_platforms = .*/lockfile_platforms = [\n  "macos-arm64", # the laptop\n  "linux-x64",\n  "linux-arm64",\n]/'"'"' mise.toml'
mise_setup fail platforms-extra 'sed -i.bak '"'"'s/"linux-arm64"\]/"linux-arm64", "windows-x64"]/'"'"' mise.toml'
mise_setup pass lock-tracked 'git init -q . && git add -A'
mise_setup fail lock-untracked 'git init -q . && git add -A && git rm -q --cached mise.lock'
mise_setup fail sidecars-untracked 'mkdir -p .mise/locks/npm-typescript && touch .mise/locks/npm-typescript/aube-lock.yaml && git init -q . && git add -A && git rm -q -r --cached .mise'
cd "$tmp/mise/good"
status "check-mise: the current folder by default" 0 check-mise
cd "$tmp/plain"
status "check-mise: a missing folder is a wrong call" 2 check-mise "$tmp/none"
status "check-mise: a second argument is a wrong call" 2 check-mise "$tmp/mise/good" x

# slot <case> <expected output> <variable=value>...: what a command that prints its words
# gives, factory being a stand-in that says how it was called.
mkdir "$tmp/bin"
# shellcheck disable=SC2016
printf '%s\n' '#!/bin/sh' 'echo "factory($GATE_SLOTS_CONFIG) $*"' >"$tmp/bin/factory"
chmod +x "$tmp/bin/factory"
echo '[slot]' >"$tmp/slots.toml"
slot() {
    local name=$1 want=$2
    shift 2
    verdict "slot: $name" "$want" \
        "$(env -u GITHUB_ACTIONS PATH="$tmp/bin:$PATH" "$@" "$shell" "$tool" slot echo a 'b c')"
}
slot "a job on a shared Mac takes a slot" "factory($tmp/slots.toml) slot run -- echo a b c" \
    GITHUB_ACTIONS=true GATE_SLOTS_CONFIG="$tmp/slots.toml"
slot "a job anywhere else runs at once" "a b c" GITHUB_ACTIONS=true GATE_SLOTS_CONFIG="$tmp/none.toml"
slot "outside CI it runs at once" "a b c" GATE_SLOTS_CONFIG="$tmp/slots.toml"
GATE_SLOTS_CONFIG=$tmp/none.toml status "slot: the command's own status" 7 slot sh -c 'exit 7'
GATE_SLOTS_CONFIG=$tmp/none.toml status "slot: one argument is a shell line" 3 slot 'true && exit 3'
status "slot: no command is a wrong call" 2 slot

status "help prints the usage" 0 help
verdict "help: every command is named" 5 "$(grep -cE '^  just-helpers (files|ci-verdict|check-justfile|check-mise|slot) ' "$tmp/out")"
status "no command is a wrong call" 2
status "an unknown command is a wrong call" 2 nope

((failures == 0)) || {
    echo "$failures failed" >&2
    exit 1
}
