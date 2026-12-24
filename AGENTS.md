# Working on this port (SDK package, mod API 0.2)

> **Build/test is hosted only:** use `ports/tools/gh-slice.sh` (`test/github-actions-<mod>`);
> the workflow runs fmt/clippy/test, package x2 + check/fits + e2e and uploads `hmod-package-<runid>`;
> `mirror` deploys the `.hmod`. Do not run local cargo/build/test/e2e; see `../_shared/github-actions-pipeline.md`.

This is a flat Horizon `.hmod` package: `horizon-mod.toml` + `Cargo.toml` +
`src/lib.rs` (the one `impl mod_api::Hooks`) + `src/runtime.rs` (the pure rules,
byte-identical to the retired `.hnmod` bundle's copy, tests included) +
`assets/` + `data/`. The SDK is fetched into `.horizon/sdk/` (gitignored) and
never packed.

## Rules

- **`src/runtime.rs` holds every gameplay rule and its tests.** A slice may extend it (test first,
  then the rule: `Tier::is_max`/`CannotTrain` in 0.2.3), but a rule never moves into the glue. The
  byte-identity `cmp` against the retired `.hnmod` bundle is **historical**: it held for 0.2.0 and
  ended with the 0.2.1 review fixes.

- The glue is one Part per machine (block entity, tick, screen, draw, click,
  menu button) plus declarations (container, energy, block entity type). Do not
  reintroduce per-hook files.

- Local-only until the maintainer approves publishing (ARCHITECTURE.md §8).
