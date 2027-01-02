# install-factory

A composite action for the CI of the repos whose checks run `factory`: it puts on
the PATH the version Homebrew installs today, from the public archive the tap's
formula names, its checksum verified. It is the latest on purpose, as on the
laptops: a check against factory then follows its releases. Linux runners only.

```yaml
      - uses: FunDrivenDev/.github/install-factory@<the release's commit> # v0.4.0
```

`just test` runs `test.sh`. It is released with `just-helpers`, by the same tag
(`just release publish`).
