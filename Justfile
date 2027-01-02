# The only entry point for checking this repo.
#
# A scope picks the files a recipe looks at:
#   all      every tracked and untracked file (the default)
#   changed  files that differ from origin/main, committed or not; every file
#            when the toolchain itself changed
#   staged   files in the git index
# just-helpers/just-helpers picks them: the tool this repo releases runs its own checks.

set shell := ["mise", "exec", "--", "bash", "-euo", "pipefail", "-c"]

# A change to one of these files makes the changed scope check every file.

export TOOLCHAIN := '^(mise(\.runtime)?\.(toml|lock)|\.miserc\.toml|Justfile|hk\.pkl|\.rumdl\.toml|_typos\.toml|just-helpers/.*|ci-tree-passed/.*|install-factory/.*|scripts/.*|\.github/workflows/.*)$'

# List the recipes.
default:
    @just --list --unsorted

# Once per clone: install the pinned tools and the git hooks.
init:
    mise install --locked
    hk install

# Format the Markdown files in scope.
fmt scope="all":
    @scripts/fmt.sh {{ quote(scope) }}

# Redraw the banner, start button and avatar from design/images.py, then the avatar PNG.
images:
    python3 design/images.py
    resvg --width 1024 --height 1024 logos/fdd.svg logos/fdd.png

# Lint the files in scope: Markdown, spelling, the shell scripts, the workflows, and every SVG must parse; then the mise setup.
lint scope="all":
    just-helpers/just-helpers check-justfile
    scripts/lint.sh {{ quote(scope) }}

# Test the actions and just-helpers, each when it is in scope, just-helpers under the PATH's bash and macOS's own.
test scope="all":
    @scripts/test.sh {{ quote(scope) }}

# Lint, then test.
check scope="all": (lint scope) (test scope)

# Print the version main's commits call for since the last tag (next), or tag main with it and publish just-helpers as release.toml declares it (publish; safe to run again): factory change release.
release mode="next":
    @case {{ quote(mode) }} in next) factory change release --dry-run ;; publish) factory change release ;; *) echo "unknown mode: next or publish" >&2; exit 2 ;; esac

# Audit for secrets and personal data in the whole history, then for unsafe workflows.
audit:
    gitleaks git --config .gitleaks.toml --redact --no-banner --log-level warn .
    zizmor --quiet .

# CI: the one verdict from the jobs' results; skipped passes, failed or cancelled fails.
ci-verdict *results:
    @just-helpers/just-helpers ci-verdict {{ results }}
