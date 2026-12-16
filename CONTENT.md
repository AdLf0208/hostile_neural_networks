# `assets/` + `data/` — what is carried and where it came from

The package is one flat `hostilenetworks.hmod`: the native code in `src/`
compiles against the pinned SDK, and these two trees travel at the package
root as the mod's content. Provenance and every carry patch are in
[`../_shared/carry-work/hostilenetworks/SOURCE.md`](../_shared/carry-work/hostilenetworks/SOURCE.md);
the family inventory and coverage table live in [`notes.md`](notes.md).

## Carried from the jar (45 files)

| Tree | Files | Contents |
|---|---:|---|
| `assets/hostilenetworks/` | 29 | 2 blockstates, 7 item definitions, 2 block models, 5 item models, 8 block textures, 4 item textures, the lang file |
| `data/hostilenetworks/` | 15 | 2 block declarations, 5 item declarations, 2 menus, the creative tab, 3 recipes, 2 block loot tables |
| `data/minecraft/` | 1 | the `minecraft:mineable/pickaxe` block tag |

## Written by this port, not the jar

- Nothing in these trees is invented: every file is the 0.1.0 carry, unchanged
  by the SDK migration (45 of 45 files diffed against the retired bundle,
  0 differences). Behaviour the jar expresses in Java lives in `src/`
  (`runtime.rs` for the rules, `support.rs` for the glue), not in data.
- `horizon-mod.toml` is the manifest and identity; `Cargo.toml` is the crate.
  Neither is content.
