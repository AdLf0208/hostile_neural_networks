# `assets/` + `data/` — what is carried and where it came from

The package is one flat `hostilenetworks.hmod`: the native code in `src/`
compiles against the pinned SDK, and these two trees travel at the package
root as the mod's content. Provenance and every carry patch are in
[`../_shared/carry-work/hostilenetworks/SOURCE.md`](../_shared/carry-work/hostilenetworks/SOURCE.md);
the family inventory and coverage table live in [`notes.md`](notes.md).

## Carried from the jar (75 files)

| Tree | Files | Contents |
|---|---:|---|
| `assets/hostilenetworks/` | 35 | 2 blockstates, 9 item definitions, 2 block models, 7 item models, 8 block textures, 6 item textures, the lang file |
| `data/hostilenetworks/` | 39 | 2 block declarations, 7 item declarations, 2 menus, the creative tab, 25 recipes, 2 block loot tables |
| `data/minecraft/` | 1 | the `minecraft:mineable/pickaxe` block tag |

## Written by this port, not the jar

- Nothing in these trees is invented: every file is the 0.1.0 carry, unchanged
  by the SDK migration (45 of 45 files diffed against the retired bundle,
  0 differences). Behaviour the jar expresses in Java lives in `src/`
  (`runtime.rs` for the rules, `support.rs` for the glue), not in data.
- `horizon-mod.toml` is the manifest and identity; `Cargo.toml` is the crate.
  Neither is content.
- 0.2.19 (the snow_golem model row) added no content file: the model table is
  code in `src/runtime.rs` (the fabricator's stack-split fix is `src/support.rs`).
- 0.2.20 (the iron_golem model row) added no content file either: one model
  table row in `src/runtime.rs`.
- 0.2.21 (the evoker model row) added no content file either: one model table
  row in `src/runtime.rs`.
- 0.2.22 (the vindicator model row) added no content file either: one model
  table row in `src/runtime.rs`.
- 0.2.23 (the polar_bear model row) added no content file either: one model
  table row in `src/runtime.rs`.
- 0.2.24 (the guardian model row) added no content file either: one model
  table row in `src/runtime.rs`.
- 0.2.25 (the elder_guardian model row) added no content file either: one
  model table row in `src/runtime.rs`.
- 0.2.26 (the rabbit model row) added no content file either: one model
  table row in `src/runtime.rs`.
- 0.2.27 (the generalized predictions + `living_matter` recipes + the blaze row)
  added the two carried prediction items (`hostilenetworks:nether_prediction`,
  `hostilenetworks:end_prediction`: their jar item models and textures, the
  26.3 item-definition wrappers in `assets/.../items/` and
  `data/.../horizon/item/`, the two lang lines and the creative-tab entries)
  and **22 `living_matter` recipes** whose ingredients this port has - the
  hellish (6), extraterrestrial (3) and overworldian (11) sets plus
  `nether_to_ender.json` and `overworld_to_nether.json`. The 6 twilight recipes
  are not carried: they need `hostilenetworks:twilight_prediction` and
  Twilight Forest items, neither of which exists here. The jar's ingredient
  objects are written in the string form this port's other recipes use; the
  `minecraft:leaves` tag ingredient stays a tag. The blaze model row itself is
  one more `src/runtime.rs` table row.
- 0.2.28 (the magma_cube model row) added no content file either: one model
  table row in `src/runtime.rs`.
- 0.2.29 (the ghast model row) added no content file either: one model
  table row in `src/runtime.rs`.
- 0.2.30 (the shulker model row) added no content file either: one model
  table row in `src/runtime.rs`.
- 0.2.31 (the wither_skeleton model row) added no content file either: one
  model table row in `src/runtime.rs`.
- 0.2.32 (the wither model row) added no content file either: one model table
  row in `src/runtime.rs`.
- 0.2.33 (the enderman model row) added no content file either: one model table
  row in `src/runtime.rs`.
- 0.2.34 (the ender_dragon model row) added no content file either: one model
  table row in `src/runtime.rs`.
- 0.2.35 (the warden model row) added no content file either: one model table
  row in `src/runtime.rs`.
- 0.2.36 (the zombified_piglin model row) added no content file either: one
  model table row in `src/runtime.rs`.
- 0.2.37 (the hoglin model row) added no content file either: one model table
  row in `src/runtime.rs`.
- 0.2.38 (the sheep model row) added no content file either: one model table
  row in `src/runtime.rs`.
- 0.2.39 (the coal_ore block model row) added no content file either: one
  model table row in `src/runtime.rs` (the first block model - the jar's
  `blocks/coal_ore.json`; its deepslate variant, the `not_silk_touch` upgrade
  condition and the `block_data_models_enabled` config gate are recorded in
  `notes.md`, not modelled).
- 0.2.40 (the copper_ore block model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's `blocks/copper_ore.json`; its
  deepslate variant, the `not_silk_touch` upgrade condition and the
  `block_data_models_enabled` config gate are recorded in `notes.md`, not
  modelled).
- 0.2.41 (the diamond_ore block model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's `blocks/diamond_ore.json`; its
  deepslate variant, the `not_silk_touch` upgrade condition and the
  `block_data_models_enabled` config gate are recorded in `notes.md`, not
  modelled).
- 0.2.42 (the emerald_ore block model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's `blocks/emerald_ore.json`; its
  deepslate variant, the `not_silk_touch` upgrade condition and the
  `block_data_models_enabled` config gate are recorded in `notes.md`, not
  modelled).
- 0.2.43 (the gold_ore block model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's `blocks/gold_ore.json`; its
  deepslate and nether variants, the `not_silk_touch` upgrade condition and the
  `block_data_models_enabled` config gate are recorded in `notes.md`, not
  modelled).
- 0.2.44 (the iron_ore block model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's `blocks/iron_ore.json`; its
  deepslate variant, the `not_silk_touch` upgrade condition and the
  `block_data_models_enabled` config gate are recorded in `notes.md`, not
  modelled).
- 0.2.45 (the lapis_ore block model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's `blocks/lapis_ore.json`; its
  deepslate variant, the `not_silk_touch` upgrade condition and the
  `block_data_models_enabled` config gate are recorded in `notes.md`, not
  modelled).
- 0.2.46 (the nether_quartz_ore block model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's `blocks/nether_quartz_ore.json`; the
  JSON declares no variant, and the `not_silk_touch` upgrade condition and the
  `block_data_models_enabled` config gate are recorded in `notes.md`, not modelled).
- 0.2.47 (the redstone_ore block model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's `blocks/redstone_ore.json`; its
  deepslate variant, the `not_silk_touch` upgrade condition and the
  `block_data_models_enabled` config gate are recorded in `notes.md`, not
  modelled).
- 0.2.48 (the wraith model row + the twilight_prediction item carry) added the
  `hostilenetworks:twilight_prediction` item: its jar item model
  (`assets/hostilenetworks/models/item/twilight_prediction.json`) and texture
  (`.../textures/item/twilight_prediction.png`), the 26.3 item-definition wrapper
  (`assets/hostilenetworks/items/twilight_prediction.json`), the item declaration
  (`data/hostilenetworks/horizon/item/twilight_prediction.json`, template
  `minecraft:paper`), the lang line and the creative-tab entry. The wraith model
  row itself is one more `src/runtime.rs` table row (the jar's
  `data_models/twilightforest/wraith.json`; its `neoforge:mod_loaded(twilightforest)`
  condition is recorded in `notes.md`, not modelled).
- 0.2.49 (the fire_beetle model row) added no content file either: one model
  table row in `src/runtime.rs` (the jar's
  `data_models/twilightforest/fire_beetle.json`; its
  `neoforge:mod_loaded(twilightforest)` condition is recorded in `notes.md`,
  not modelled, and the optional `reliquary:catalyzing_gland` row is excluded).
- 0.2.50 (the kobold model row) added no content file either: one model
  table row in `src/runtime.rs` (the jar's
  `data_models/twilightforest/kobold.json`; its
  `neoforge:mod_loaded(twilightforest)` condition is recorded in `notes.md`,
  not modelled, and its three fabricator rows - wheat x32, gold nugget x16,
  candle x8 - are all vanilla items).
- 0.2.51 (the redcap model row) added no content file either: one model
  table row in `src/runtime.rs` (the jar's
  `data_models/twilightforest/redcap.json`; its
  `neoforge:mod_loaded(twilightforest)` condition and its
  `twilightforest:redcap_sapper` variant are recorded in `notes.md`, not
  modelled, and its two fabricator rows - coal x32, iron pickaxe x1 - are
  vanilla items).
- 0.2.52 (the stable_ice_core model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's
  `data_models/twilightforest/stable_ice_core.json`; its
  `neoforge:mod_loaded(twilightforest)` condition and its
  `twilightforest:ice_crystal` / `twilightforest:unstable_ice_core` variants are
  recorded in `notes.md`, not modelled, and its two fabricator rows - snowball
  x32, ice x8 - are vanilla items).
- 0.2.53 (the deer model row) added no content file either: one model table
  row in `src/runtime.rs` (the jar's
  `data_models/twilightforest/deer.json`; its
  `neoforge:mod_loaded(twilightforest)` condition and its `naturalist:deer`
  variant are recorded in `notes.md`, not modelled). Its row 0
  (`twilightforest:raw_venison` x32) is carried as data only - the item does
  not exist in this world, and the in-game leg proves the fabricator writes
  nothing for it; row 1 (leather x24) and the three excluded optional rows are
  recorded in `notes.md`.
- 0.2.54 (the death_tome model row) added no content file either: one model
  table row in `src/runtime.rs` (the jar's
  `twilightforest/death_tome.json`; its `neoforge:mod_loaded(twilightforest)`
  condition is recorded in `notes.md`, not modelled, and it declares no
  variants). Its rows 0-2 (paper x32, book x16, writable book x4) are vanilla
  items; row 3 (`twilightforest:magic_map_focus` x1) is carried as data only -
  the item does not exist in this world, and the in-game leg proves the
  fabricator consumes the prediction writing nothing.
- 0.2.55 (the skeleton_druid model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's
  `twilightforest/skeleton_druid.json`; its `neoforge:mod_loaded(twilightforest)`
  condition is recorded in `notes.md`, not modelled, and it declares no
  variants). Row 0 (`twilightforest:torchberries` x32) is carried as data only
  - the item does not exist in this world, and the in-game leg proves the
  fabricator consumes the prediction writing nothing; rows 1-2 (bone x32,
  skeleton skull x4) are vanilla items and the optional `reliquary:rib_bone`
  row is excluded.
- 0.2.56 (the carminite_golem model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's
  `twilightforest/carminite_golem.json`; its `neoforge:mod_loaded(twilightforest)`
  condition is recorded in `notes.md`, not modelled, and it declares no
  variants). Row 0 (`twilightforest:towerwood` x32) is carried as data only -
  the item does not exist in this world, and the in-game leg proves the
  fabricator consumes the prediction writing nothing; row 1
  (`minecraft:iron_ingot` x16) is a vanilla item.
- 0.2.57 (the helmet_crab model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's
  `twilightforest/helmet_crab.json`; its `neoforge:mod_loaded(twilightforest)`
  condition is recorded in `notes.md`, not modelled, and it declares no
  variants). Row 0 (`twilightforest:armor_shard` x8) is carried as data only -
  the item does not exist in this world, and the in-game leg proves the
  fabricator consumes the prediction writing nothing; row 1 (`minecraft:cod`
  x24) is a vanilla item.
- 0.2.58 (the snow_queen model row) added no content file either: one
  model table row in `src/runtime.rs` (the jar's
  `twilightforest/snow_queen.json`; its `neoforge:mod_loaded(twilightforest)`
  condition is recorded in `notes.md`, not modelled, and it declares no
  variants). Rows 0-1 (`minecraft:snowball` x32, `minecraft:packed_ice` x24)
  are vanilla items; rows 2-3 (`twilightforest:snow_queen_trophy` x4,
  `twilightforest:triple_bow` x1) are carried as data only - the items do not
  exist in this world, and the in-game leg proves the fabricator consumes the
  prediction writing nothing.
- 0.2.59 (the lich model row) added no content file either: one model table
  row in `src/runtime.rs` (the jar's `twilightforest/lich.json`; its
  `neoforge:mod_loaded(twilightforest)` condition is recorded in `notes.md`,
  not modelled, and it declares no variants). Row 1 (`minecraft:ender_pearl`
  x24) and row 2 (`minecraft:bone` x32) are vanilla items; rows 0 and 3-6
  (`twilightforest:lich_trophy` x4, the four scepters x1) are carried as data
  only - the items do not exist in this world, and the in-game leg proves the
  fabricator consumes the prediction writing nothing.
- 0.2.60 (the hydra model row) added no content file either: one model table
  row in `src/runtime.rs` (the jar's `twilightforest/hydra.json`; its
  `neoforge:mod_loaded(twilightforest)` condition is recorded in `notes.md`,
  not modelled, and it declares no variants). All three rows
  (`twilightforest:hydra_trophy` x4, `hydra_chop` x24, `fiery_blood` x16) are
  carried as data only - the items do not exist in this world, and the
  in-game leg proves the fabricator consumes each prediction writing nothing.
- 0.2.61 (the yeti model row) added no content file either: one model table
  row in `src/runtime.rs` (the jar's `twilightforest/yeti.json`; its
  `neoforge:mod_loaded(twilightforest)` condition is recorded in `notes.md`,
  not modelled, and it declares no variants). The one row
  (`twilightforest:arctic_fur` x32) is carried as data only - the item does
  not exist in this world, and the in-game leg proves the fabricator consumes
  the prediction writing nothing.
- 0.2.62 (the raven model row) added no content file either: one model table
  row in `src/runtime.rs` (the jar's `twilightforest/raven.json`; its
  `neoforge:mod_loaded(twilightforest)` condition is recorded in `notes.md`,
  not modelled, and it declares no variants). The one row
  (`twilightforest:raven_feather` x16) is carried as data only - the item does
  not exist in this world, and the in-game leg proves the fabricator consumes
  the prediction writing nothing.
- 0.2.63 (the minotaur model row) added no content file either: one model table
  row in `src/runtime.rs` (the jar's `twilightforest/minotaur.json`; its
  `neoforge:mod_loaded(twilightforest)` condition is recorded in `notes.md`,
  not modelled, and it declares no variants). Both rows
  (`twilightforest:raw_meef` x32, `maze_map_focus` x1) are carried as data
  only - the items do not exist in this world, and the in-game leg proves the
  fabricator consumes each prediction writing nothing.
- 0.2.64 (the naga model row) added no content file either: one model table
  row in `src/runtime.rs` (the jar's `twilightforest/naga.json`; its
  `neoforge:mod_loaded(twilightforest)` condition is recorded in `notes.md`,
  not modelled, and it declares no variants). Both rows
  (`twilightforest:naga_trophy` x4, `naga_scale` x16) are carried as data
  only - the items do not exist in this world, and the in-game leg proves the
  fabricator consumes each prediction writing nothing.
- 0.2.65 (the towerwood_borer model row) added no content file either: one model
  table row in `src/runtime.rs` (the jar's
  `twilightforest/towerwood_borer.json`; its `neoforge:mod_loaded(twilightforest)`
  condition is recorded in `notes.md`, not modelled, and it declares no
  variants). The one row (`twilightforest:borer_essence` x8) is carried as data
  only - the item does not exist in this world, and the in-game leg proves the
  fabricator consumes the prediction writing nothing.
- 0.2.66 (the troll model row) added no content file either: one model table
  row in `src/runtime.rs` (the jar's `twilightforest/troll.json`; its
  `neoforge:mod_loaded(twilightforest)` condition is recorded in `notes.md`, not
  modelled, and it declares no variants). The one row
  (`twilightforest:magic_beans` x4) is carried as data only - the item does not
  exist in this world, and the in-game leg proves the fabricator consumes the
  prediction writing nothing.
- 0.2.67 (the winter_wolf model row) added no content file either: one model
  table row in `src/runtime.rs` (the jar's
  `twilightforest/winter_wolf.json`; its `neoforge:mod_loaded(twilightforest)`
  condition is recorded in `notes.md`, not modelled, and it declares no
  variants). The one row (`twilightforest:arctic_fur` x16) is carried as data
  only - the item does not exist in this world, and the in-game leg proves the
  fabricator consumes the prediction writing nothing.
