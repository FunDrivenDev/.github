# just-helpers

The scripts the Justfiles of several repos share, in one bash file with no
dependency but git, just and the usual grep, awk, sed, sort, tr, head and paste. `just-helpers help` lists the commands: `files` picks
the files a recipe's scope covers, `ci-verdict` turns the results of CI's jobs
into one, `check-justfile` refuses a Justfile whose recipes skip the tools
`mise.toml` pins, `check-mise` a mise setup that installs other tools on another
machine, `slot` has a CI job on a shared Mac wait for its turn among the local checks.

## Using it

Pin it in `mise.toml`, by the release's tag, then run `mise lock`:

```toml
"github:FunDrivenDev/.github" = { version = "v0.2.0", asset_pattern = "just-helpers", bin = "just-helpers" }
```

- The lock records the file's checksum: a release whose file changed afterwards
  is refused at install.
- A CI job that installs named tools lists `github:FunDrivenDev/.github` among
  them. The repo is public, so any job can fetch it.
- Export `TOOLCHAIN` from the Justfile: an extended regex of the files whose
  change checks everything.
- In a job on a self-hosted runner, a heavy step runs as
  `mise exec -- just-helpers slot just check`. The wait counts in the job's
  `timeout-minutes`: leave room for it.
- Call `just-helpers files` in an assignment, or once on a line of its own before a
  `< <(just-helpers files …)` or a `[[ -n $(just-helpers files …) ]]`: those two hide its
  failure, and a `just-helpers` that is not installed then reads as "no file in scope".

## Changing it

`just test` runs `just-helpers/test.sh` with the PATH's bash and with `/bin/bash` (3.2
on macOS). `just release vX.Y.Z` prints what a release would do; `just release
vX.Y.Z publish` cuts it from `main`. Each repo then moves by its own pin.
