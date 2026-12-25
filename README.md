# Hostile Neural Networks for Horizon

The **Simulation Chamber → Prediction → Loot Fabricator** loop of Hostile Neural
Networks 6.5.1 (MIT, `Shadows-of-Fire/Hostile-Neural-Networks`), rewritten in
Rust for Horizon. Clean-room rewrite: the upstream Java was read for behaviour
only.

One flat SDK package (mod API `0.2`): the carried blocks, items, models,
textures, lang, menus, recipes and loot tables are the `assets/` and `data/`
here, and the behaviour is the one `impl mod_api::Hooks` in `src/lib.rs`.

- `src/runtime.rs` — the pure rules (model tiers, the chamber's run, the
  fabricator's production, the carried model table), with its 85 tests.
- `src/support.rs` — the glue: each machine's block entity, tick, screen, draw,
  click and menu button as one **Part**, its slots/FE buffer/menu as
  **declarations**, the item components, and the `/hostilenetworks` harness
  commands. 10 tests pin the declarations, the saved-int codecs and the readout
  lines.
- `assets/`, `data/` — the carried content (2 blocks, 5 items, 3 item
  components, 2 menus, 3 recipes, 2 loot tables, the pickaxe tag, the creative
  tab, lang), moved unchanged from the retired bundle's `content/`.

What this slice implements: a Data Model trains through simulated combat into
Predictions (2,000,000 FE buffer, 240-tick inference runs), and the Loot
Fabricator turns a Prediction into the model's real drops (60 ticks, 256 FE a
tick, 16 outputs, a palette on its own screen). **Training mode** is the chamber's other half: a 300-tick run at 1.2× the energy adds one data to the
model and produces no loot, and a self-aware model is refused (`cannot_train`).
65 model tables are carried: the 56 entity models (zombie, skeleton, creeper,
spider, drowned, phantom, slime, cow, squid, pig, breeze, chicken, cod, witch,
glow_squid, mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear,
guardian, elder_guardian, rabbit, blaze, magma_cube, ghast, shulker,
wither_skeleton, wither, enderman, ender_dragon, warden, zombified_piglin,
hoglin, sheep, wraith, fire_beetle, kobold, redcap, stable_ice_core, deer,
death_tome, skeleton_druid, carminite_golem, helmet_crab, snow_queen, lich, hydra, yeti, raven, minotaur, naga, towerwood_borer, troll, winter_wolf) and the nine block models (coal_ore, copper_ore, diamond_ore,
emerald_ore, gold_ore, iron_ore, lapis_ore, nether_quartz_ore, redstone_ore), each
optional upstream row excluded
because its mod is not ported.

Not yet ported: kill-driven model data (upstream upgrades models inside a Deep
Learner, so this needs that item first), blank-model attunement (blocked: the
pin's entity-interaction events carry no player), the remaining 12 of the jar's
77 data-model rows, the Deep Learner, the Data Center and its Queue mode, the
redstone modes and a faithful
custom GUI background. See [`notes.md`](notes.md) for the full gap list, the
deviations, the coverage table and the helper→hook map.

**Local-only** until the maintainer approves publishing (ARCHITECTURE.md §8);
MIT allows derivatives, approval is still required.

- Notes, deviations, gaps and the migration record: [`notes.md`](notes.md)
- Upstream findings and the next slices: [`FINDINGS.md`](FINDINGS.md)
- Jar provenance and every carry patch:
  [`../_shared/carry-work/hostilenetworks/SOURCE.md`](../_shared/carry-work/hostilenetworks/SOURCE.md)
- Evidence (ladder, package checks, the launcher in-game legs):
  [`../_shared/evidence/hostilenetworks/`](../_shared/evidence/hostilenetworks/) and
  [`../_shared/evidence/hostilenetworks-e2e/`](../_shared/evidence/hostilenetworks-e2e/)

Pinned to SDK `ee172b7b26ebc080a62d0914363e5e3c4de68c84` / mixins
`4b21053b491513f3991272cca1898e39889de06c` for game 26.4.1 (launcher 0.2.123).
The slice pipeline is GitHub Actions (`test/github-actions-hostilenetworks` in
`AdLf0208/hostile_neural_networks`) via `ports/tools/gh-slice.sh`:

```sh
bash ports/tools/gh-slice.sh prepare hostilenetworks    # test branch from main + exact slice bytes
bash ports/tools/gh-slice.sh dispatch hostilenetworks   # prints RUN_ID
bash ports/tools/gh-slice.sh watch-bg hostilenetworks <run-id>
bash ports/tools/gh-slice.sh await hostilenetworks <run-id>
bash ports/tools/gh-slice.sh mirror hostilenetworks <run-id>
```

The in-game leg runs inside that hosted workflow (`tools/e2e.sh` on the
branch: ladder, native build, then the harness). Each slice's legs are `PASS` +
`EXIT:0` and `SELFTEST=1` `EXIT:1` under
`../_shared/evidence/github-actions-probes/hostilenetworks/run-<id>/`.
