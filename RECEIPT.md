# Package receipt — hostilenetworks 0.2.17

| field | value |
|---|---|
| version | `0.2.17` |
| file | `hostilenetworks.hmod` |
| bytes | 66941 |
| sha256 | `d39062e7edc220c9bc07b8046be10f868da545eea4f3d4326b8b132232dd2ceb` |
| source | this tree — the port tree is the source that produced the archive |
| game | 26.3 |
| horizon | `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` |
| horizon-mixins | `e59da9094f0c2fdda6c627fe9eff22dec6a906f0` |

## Verification of these exact bytes

- `cargo horizon-mod build` twice, byte-identical (`cmp`); the archive declares
  `0.2.17` inside and carries 54 entries.
- `cargo horizon-mod check hostilenetworks.hmod` exit 0; `cargo horizon-mod fits
  hostilenetworks.hmod --build 7ec3f5b` → `7ec3f5b  made for`, exit 0;
  `verify-sdk-package.py hostilenetworks` passes.
- Hosted pipeline (GitHub Actions run **49901755521** on
  `test/github-actions-hostilenetworks` @ `6e85c03`, mirrored under
  `ports/_shared/evidence/github-actions-probes/hostilenetworks/run-49901755521/`):
  fmt/clippy `EXIT:0`, unit **45 passed** `EXIT:0`, e2e `PASS` + `EXIT:0`,
  inverted `SELFTEST=1` `EXIT:1` naming the observed slots.

The registry record is not part of this receipt: 0.2.16 sits on the open
`horizon-rust/horizon-mods` PR #2620 and 0.2.17 is unused (checked at
2026-12-16T21:04Z); no PR was opened or touched by the slice that built these
bytes.
