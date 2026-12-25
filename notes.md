# Hostile Neural Networks → Horizon (slice 1: simulation → prediction → loot)

Ported from **Hostile Neural Networks 6.5.1** (`Shadows-of-Fire/Hostile-Neural-Networks`,
branch `1.21`, commit `787bced`, Minecraft 1.21.1 NeoForge), MIT, read for
behaviour only. The jar is the exact ATM10 file, fetched by the pack's own
SHA-1 (`5e5db7d3…31b4`); provenance and every carry patch are in
[`ports/_shared/carry-work/hostilenetworks/SOURCE.md`](../_shared/carry-work/hostilenetworks/SOURCE.md).
Upstream findings, the tier table and the next slices are in
[`FINDINGS.md`](FINDINGS.md).

**Format (2026-11-21):** one flat SDK package, `hostilenetworks.hmod` **0.2.3** (`api = "0.2"`), for
SDK **`0a875da`** / mixins `e59da90` (re-pinned from `0b14f8a` by the campaign repin). The `.hnmod`
container is retired; see [`## Migration to the SDK format`](#migration-to-the-sdk-format)
for the file map, the helper→hook table, the measured ladder and the traps.
Everything below the migration section that names `mixins/`, injections or
`tools/horizon.py` describes the **retired 0.1.0 bundle**, kept as history and
as evidence.

**Class + tier:** `content` · `machines` (ledger row `hostilenetworks`, source
map row 222). The approach from the pin's `docs/modpacks.md` §5 is the
**machines** shape: carried content (blocks, items, models, recipes, loot) plus
a native half with **block entities, item slots, menus/screens and FE in the
block entity's saved compound** — not a plain content block. Upstream's own
`saveAdditional`/`serverTick` is the model for the state machine.

**Licence:** MIT → **rank 0**. LOCAL-ONLY until the maintainer approves
publishing (ARCHITECTURE.md §8); MIT allows derivatives, approval is still
required. Ported now because it is a workable P0 machine core mod at the top
licence rank with no unported required parent (its `placebo` dependency is a
library this rewrite does not need).

## Slice 1 — what this delivers

The **Simulation Chamber → Prediction → Loot Fabricator** loop, with a Data
Model:

- `hostilenetworks:sim_chamber` — 4 slots (model, input, base drop, prediction),
  a 2,000,000 FE buffer, a menu type with 6 data slots, and the run rules below.
- `hostilenetworks:loot_fabricator` — 17 slots (prediction + 16 outputs), a
  1,000,000 FE buffer, a menu type with 5 data slots, and the palette that picks
  the drop row.
- `hostilenetworks:data_model` — the model (zombie) plus `data` and
  `iterations`, in three registered item components.
- `hostilenetworks:prediction` — carries the model it came from.
- `hostilenetworks:prediction_matrix`, `hostilenetworks:blank_data_model`,
  `hostilenetworks:overworld_prediction` — the model input, the framework and the
  chamber's base drop.
- One model's table: `hostilenetworks:zombie` (sim cost 128, matrix input,
  overworld prediction, four fabricator rows).

## Slice 2 — training mode upgrades the model (0.2.3, 2026-11-21)

**Gap 6** of the list below ("Training mode's model-data upgrades"): the mode switch already
existed and reset the run, but a completed training run still produced the inference loot and never
touched the model's data. 0.2.3 implements the other half of upstream's
`SimChamberTileEntity.serverTick` (read for behaviour, `227bced`→`787bced` era source):

- a finished **training** run adds **one** data to the model in slot 0 (`canUpgrade` →
  `currentModel.setData(getData() + 1)`, i.e. +1 per run, not the kill `data_gained`), adds **no**
  base drop and **no** prediction, and still counts one iteration;
- training is **refused** for a self-aware model (`ModelTier.isMax`) before the output/energy
  gates, with a new `FailureState.CANNOT_TRAIN` → `fail cannot_train`;
- the start gate order is upstream's: input → redstone → cannot-train → output → energy.

Unit tests (red first, `ports/_shared/evidence/hostilenetworks/sdk-test-red-training.log`):

| test | before the fix |
|---|---|
| `training_upgrades_the_model_and_produces_no_loot` | `left: Finish { base_drop: Some(overworld_prediction), predictions: 3, data_gained: 0, … }` |
| `a_self_aware_model_cannot_start_a_training_run` | `left: Start { runtime: 300, predictions: 1 } right: Idle(CannotTrain)` |
| `training_needs_its_input_before_the_tier_gate` | guard for the gate order (passes before and after) |

The runtime change also renamed the pure `Item` struct to **`ItemCount`**: `fits --build 0b14f8a`
scanned it as the SDK's `Item` and false-failed (`the type Item can no longer be built with a
literal`), the local-type collision recorded in HANDOVER §9d item 14. With the rename the same
`fits` run answers `0b14f8a  fits` (exit 0) and the pin run still answers `0a875da  made for`.

In game (`ports/_shared/evidence/hostilenetworks-e2e/e2e-launcher.log`): a basic zombie model at 20
data, the mode switched by the screen's own mode line, one Prediction Matrix and 1,000,000 FE →
after 300 ticks the readout is `… FE, runtime 0, predictions 0, mode training, fail input, tier
basic, data 21, slots [data_model x1]`, the base-drop and prediction slots are empty, and the
energy fell from 1,969,408 to 1,923,362 — exactly 299 × 154 FE (the finishing tick takes none).
`control 5` then puts a self-aware model (1254 data) into the same training chamber with an input:
`fail cannot_train`, `runtime 0`, the input is not consumed and the energy is unchanged. `NEGATIVE=1`
flips the data assertion and exits 1 (`training upgraded the model to 21, so the assertion is alive`).

### Coverage — the families the package ships

| family | status | evidence / phase |
|---|---|---|
| block | tested | both machines placed and read back (phases 1–5); a survival pickaxe break drops them (phase 9) |
| block_entity | tested | saved `energy`/`runtime`/`mode`/`fail`/`model` read back by `/hostilenetworks info`; the run and the fabrication are tick-driven |
| item | tested | five items given and read back, an unknown id refused (phase 8); the inventory's sixth entry, `data_model_base`, is a **model file**, not an item (see below) |
| loot_table | tested | survival pickaxe break: `sim_chamber 0→1`, `loot_fabricator 0→1`; the vanilla stone→cobblestone break is the differential |
| recipe:minecraft:crafting_shaped | tested | `tools/craft_check.py`: each of the three outputs' id + count, the stack in the inventory, ingredients consumed, plus comparator-alone and missing-clay controls |
| multiblock | not ported | the package ships none; the Data Center is gap 5 (7×7 shell, IO ports, 25-sim controller) |

### Coverage — other families (documented, not in the artefact inventory)

- **`item`'s sixth inventory entry, `hostilenetworks:data_model_base`**: **not an item** — a carried item
  model (`assets/hostilenetworks/models/item/data_model_base.json`), the framework texture the model
  item is drawn with; the `item` row above covers the five real items.
- **Item components** (`data_model`, `data`, `iterations`): **tested** — the typed model, data 20 → 21
  (training) and the iteration count survive chamber → player → fabricator.
- **Menu / screen** (4 and 17 slots): **tested** — `ctl screen` slot counts, the mode-line click and
  the fabricator palette click.
- **Tag `minecraft:mineable/pickaxe`**: **tested** — the pickaxe break drops both machines (membership
  itself is not readable through `ctl`).
- **Command family** (`info`, `energy`, `modelset`, `take`, `put`, `fab`): **tested** — every readout is
  parsed; an unknown machine position answers `No machine at that position.`
- **Creative tab**: **not ported** — carried data; `ctl` has no creative-tab read.
- **Lang / models / textures**: **tested (load only)** — the game loads them and all items render; the
  e2e asserts ids and states, not pixels.
- **Kill/break model data (gap 1)**: **not ported** — upstream upgrades models **inside a Deep Learner**
  only (`HostileEvents.forEachLearner`), so it needs gap 4's item container first.
- **Blank-model attunement (gap 2)**: **blocked(no-player-handle-on-entity-interact)** — the pin's
  `entity_interact_specific` / `item_interact_mob` events carry no player (`surface.json` arguments:
  entity, kind, stack, location), so the held stack cannot be rewritten.
- **The other 29 models (gap 3)**: **not ported** — one table row per model plus block-model variants.
- **Deep Learner + Fabrication Directive (gap 4)**: **not ported** — needs an item container, a menu
  and a HUD.
- **Queue mode, redstone modes (gap 5)**: **not ported** — a later slice.
- **Generalized predictions + `living_matter` (gap 7)**: **not ported** — the four prediction items and
  their conversion recipes.
- **GUI textures, model-rendering item (gap 8)**: **not ported** — client renderer and art; no renderer
  claim is made.

### Slice 2 ladder and artifact (0.2.3, pin `0a875da`)

| step | command | result |
|---|---|---|
| repin | `[native] horizon` → `0a875da…`, `.horizon/sdk` deleted so the tool refetches | `SDK 0a875da (build 0a875da91dbb0fdcb7ba8c42c11341aa229af51a) in ./.horizon/sdk` |
| tests | `cargo test --offline` (in a `build-slot.sh` lease, `BUILD_LOCAL=1`) | **31 passed, 0 failed** (`sdk-test.log`) |
| clippy | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`sdk-clippy.log`) |
| fmt | `cargo fmt --check` | `FMT_EXIT:0` (`sdk-fmt.log`) |
| build 1 | `rm -f Cargo.lock && cargo horizon-mod build` | 64,607 B, sha256 `8843ad11…c432` |
| build 2 | the same again | `CMP:identical`, no `Cargo.lock` packed |
| check | `cargo horizon-mod check hostilenetworks.hmod` | `CHECK_EXIT:0`; `hostilenetworks 0.2.3 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)` (`sdk-check.log`) |
| fits, pin | `cargo horizon-mod fits … --build 0a875da` | `0a875da  made for`, `FITS_EXIT:0` (`sdk-fits.log`) |
| fits, other | `cargo horizon-mod fits … --build 0b14f8a` | `0b14f8a  fits`, `FITS_OTHER_EXIT:0` (`sdk-fits-other.log`) |
| gate | `python3 ports/tools/verify-sdk-package.py hostilenetworks` | **1/1** |
| in game | `launcher-game.sh build hostilenetworks` then one leased `tools/e2e.sh` | `Compiling hostilenetworks (1 of 1)`, `PASS` + `EXIT:0` |
| control | the same Nightly built **without** the package | `FAIL: the fabricator is minecraft:air` + `EXIT:1` |
| selftest | `SELFTEST=1` | `FAIL: expected 1 x hostilenetworks:overworld_prediction …` + `EXIT:1` |
| counterfactual | `NEGATIVE=1` | `FAIL: NEGATIVE: training upgraded the model to 21` + `EXIT:1` |
| logs | `python3 ports/tools/check-e2e-logs.py hostilenetworks-e2e --strict` | `logs=4  ok=4` |

Artifact: **64,607 B**, sha256 `8843ad1134f20f53917ad45fc873348b1cdf65cc4a260442ca09d65ee603c432`,
declared version **0.2.3**, **54 entries**, no `Cargo.lock`. Every `sdk-*.log` in
`ports/_shared/evidence/hostilenetworks/` prints the size and sha256 it ran against.

`src/runtime.rs` is no longer byte-identical to the retired bundle: the 0.2.1 review fixes changed
it first, and this slice adds `is_max`, the `CannotTrain` variant, the training finish rule and the
`Item` → `ItemCount` rename. The port `AGENTS.md`'s "runtime never changes" line describes the
migration, not later slices; `runtime.rs` stays the only home of gameplay rules and keeps its tests.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

## Behaviour, upstream vs this port

| Area | Upstream | This port |
|---|---|---|
| run length | `BASE_RUNTIME 300 / speed 1.25` = 240 ticks (inference) | `Mode::runtime` = `300 * 4 / 5` |
| energy per tick | `model.simCost()` (inference), `ceil(cost × 1.2)` (training) | `Mode::cost`, same rounding |
| finishing tick | the `--runtime == 0` branch returns before spending | `ChamberAction::Finish` carries no energy cost |
| start gate | input → redstone → training allowed → output room → energy | same order (`FailState` names the first failure) |
| faulty model | `can_sim == false` → `FAULTY`, runtime 0 | `Tier::Faulty`, same |
| prediction roll | `floor(accuracy) + (rand < frac)` | `roll_predictions(accuracy, sample)`; glued to `world.random` |
| accuracy | tier accuracy + lead × progress (continuous) | `accuracy_at`, same formula |
| prediction stacking | `isSameItemSameComponents` | the slot check compares the item **and** the model component |
| tier cut-offs | 0/6/54/354/1254 | `Tier::required_data` + `tier_for` |
| chamber slots | model, input, base out, prediction out (0..3) | same; container `inputs [0,1]`, `outputs [2,3]` |
| fabricator | 60 ticks × 256 FE, consume one prediction, 16 outputs | `FAB_RUNTIME`/`FAB_POWER_COST`, same |
| fabricator selection | per-model map, Fixed and Queue modes | one `selection` + `selModel` pair (Fixed only) |
| break | drops the whole inventory | the engine's mod-container removal drops `items`; energy is lost (as upstream) |
| redstone | three modes, default `IGNORED` | always `IGNORED` (gap 5: the mode buttons are not wired) |
| training mode | `+1 data` per finished run, no loot, refused at the max tier | same since 0.2.3 (`FailState::CannotTrain`) |
| `data_gained` (kills) | model data grows on kills/blocks | **not in this slice** (gap 1; needs the Deep Learner) |

The FE buffer is the pin's `native_block_entity_energy` (API 142): the amount is
the block entity's saved int `energy`, so it survives a save and the machine's
own tick reads and spends it. Nothing else on this pack inserts FE into it (no
energy network), which is why the harness command below exists.

## Hooks (0.1.0 bundle: 12 hooks — 13 injections with the embedded-content HEAD — all stamped at that pin)

| Hook (API) | Helper | What it does |
|---|---|---|
| `component_types` (65) | `component_types.rs` | Register `hostilenetworks:data_model`, `:data`, `:iterations`. |
| `block_entity` (15) | `block_entity.rs` | Give both machines a block entity. |
| `block_entity_ticks` (15) | `block_entity_ticks.rs` | They tick. |
| `block_entity_container` (16/17) | `block_entity_container.rs` | 4 / 17 slots, faces, inputs, outputs, menu type. |
| `block_entity_energy` (142) | `block_entity_energy.rs` | 2,000,000 / 1,000,000 FE, fill-only, all faces. |
| `block_entity_tick` (17) | `block_entity_tick.rs` | The run and the fabrication. |
| `screen` (19) | `screen.rs` | Slot layouts (176×166 / 176×186). |
| `screen_draw` (19) | `screen_draw.rs` | FE, progress, mode, failure, the drop palette. |
| `screen_click` (20) | `screen_click.rs` | Palette row → menu button; chamber mode line → button 100. |
| `menu_button` (20) | `menu_button.rs` | Applies the selection / the mode switch on the server. |
| `register_commands` (8) | `register_commands.rs` | `/hostilenetworks …` (harness). |
| `perform_command` (8) | `perform_command.rs` | Its bodies. |

No `destroy_block`/`loot_drops` hook is needed: the pin drops a mod
container's slots on removal (`spill::remove_entity`, `PreRemove::Contents`),
which is what upstream's `onRemove` does. No `state_for_placement` either: the
barrel template places the block facing the placer, as upstream's
`getHorizontalDirection().getOpposite()` does.

## Harness additions (recorded, not gameplay)

A headless scenario cannot work a screen's slots, type a component by hand or
charge a battery, so the mod adds one command family. All of it is op level 2
except `model give`/`model held` (any player) and is documented here as a test
surface:

| Command | Why |
|---|---|
| `/hostilenetworks info <x> <y> <z>` | Prints the machine's FE, runtime, predictions, mode, failure, model, tier, data and slots (and the fabricator's selection). |
| `/hostilenetworks energy <x> <y> <z> <amount>` | Adds FE (the only way to charge a machine with no energy network). |
| `/hostilenetworks model give <model> <data>` | Gives a typed Data Model (the slice has no attunement yet). |
| `/hostilenetworks model held <model> <data>` | Retypes the held Data Model. |
| `/hostilenetworks model set <x> <y> <z> <slot> <model> <data>` | Types a model already in a machine slot. |
| `/hostilenetworks fab <x> <y> <z> <drop>` | Sets the fabricator's selection without the palette click. |
| `/hostilenetworks take <x> <y> <z> <slot>` / `put …` | Moves a stack between a machine slot and the player (a menu drag without the click model). |

## Deliberate deviations

- The **Data Model's item model is the framework texture**, not a rendered mob
  (`builtin/entity` + a Java `BlockEntityWithoutLevelRenderer` upstream); the
  item's name is the plain `item.hostilenetworks.data_model` text (no `%s Data
  Model` argument, since the pin's item names are not parameterised).
- Model tables are **built in** (`runtime::MODELS`), not data-pack files: the
  pin has no registry for a mod's own data type. One model (zombie) is carried.
- The fabricator keeps **one selection** (`selection` + `selModel`) instead of
  upstream's per-model map; Queue mode and the Fixed/Queue button are gaps.
- The screen text is drawn as plain GUI text over the default panel; the
  carried GUI textures (`sim_chamber.png`, `loot_fabricator.png`) are **not**
  used (no `own_background` painter yet).
- The palette's hit test offers **four rows** (the carried model's table
  length) so a click works even if the menu's data slots have not reached the
  client; the labels still come from the data slots and the server rejects a row
  the model does not have.
- Redstone control is `IGNORED` only; training mode is implemented (0.2.3: +1 data per run, no
  loot, `cannot_train` at the top tier) with its 300-tick / 1.2× cost.
- The `occludes` block field the pin's docs describe is a *pending* schema field
  at this commit (`cargo horizon-mod build` rejects it), so the machines use
  the barrel template's default occlusion.

## Gaps (next slices)

> **0.2.3 adds the measured blockers to this list.** Gap 1 cannot be done alone: upstream's
> `HostileEvents.forEachLearner` upgrades models **inside a Deep Learner**, so it is gap 1 + gap 4.
> Gap 2 is `blocked(no-player-handle-on-entity-interact)`: the pin's `entity_interact_specific`
> and `item_interact_mob` events name the entity, the kind and the held stack but **no player**
> (`ports/_shared/sdk/0a875da/surface.json`), so a mod cannot rewrite the held stack.

1. Kill/break model upgrades (`data_gained`, the `living_death`/`mob_killed` hook, the
   **Deep Learner** scan) — needs gap 4's item container first; the killed/blocks model map is
   the same loop as gap 3.
2. Blank-model attunement (`rightClickToAttune`) and the Model Framework's use —
   `blocked(no-player-handle-on-entity-interact)` at `0a875da` (see the note above).
3. The other 48 entity and 10 block models, their optional drops and the
   silk-touch `upgrade_conditions` (landed so far: zombie, skeleton in 0.2.4,
   creeper in 0.2.5, spider in 0.2.6, drowned in 0.2.7, phantom in 0.2.8,
   slime in 0.2.9, cow in 0.2.10, squid in 0.2.11, pig in 0.2.12, breeze in
   0.2.13).
4. Deep Learner (curio, menu, HUD) and Fabrication Directive.
5. Data Center multiblock + Queue mode + redstone modes.
6. ~~Training mode's model-data upgrades~~ — **done in 0.2.3** (see Slice 2 above).
7. The generalized predictions and the `living_matter` recipes.
8. The chamber/fabricator GUI textures and the model-rendering item.

## Review fixes (2026-11-18)

The reviewer's source review of PR #1254 (`var/review-all/1254-hostilenetworks.md`) left two
findings; both are fixed in **0.2.1** (`63643 B`, sha256 `c76c0996af962e3d702c40760855aba385e82f954a4aec0e3339377a8f295522`).

- **`src/support.rs:1123` — the level-0 `info` command read machine contents at arbitrary loaded
  coordinates.** The readout is gated on the ordinary interaction rules: an operator reads any
  machine, a player only one within `runtime::READ_REACH` (6 blocks), any other non-operator source
  nothing. Test: `runtime::tests::only_an_operator_or_a_nearby_player_reads_a_machine`.
- **`src/support.rs:1350` — `take` cleared a slot before confirming a recipient, and the slot
  helpers accepted foreign mod containers.** `take` refuses without a recipient and without an own
  slot (`runtime::take_allowed`), `machine_slot`/`write_machine_slot` first prove the block is one of
  this mod's machines and that the slot index is in that machine's slot count. Test:
  `runtime::tests::a_slot_command_needs_a_recipient_and_an_own_slot`.

The in-game leg also exposed two command-surface defects (fixed here, not reviewer items): the
`model give|held|set` usages shared a `model` prefix that the dispatcher collapsed, and a `word`
argument could not carry the namespaced id (`hostilenetworks:zombie`). They are now
`modelgive|modelheld|modelset`, with the model as a trailing `text` argument.

**In-game leg:** `ports/tools/launcher-game.sh run hostilenetworks` → `PASS` + `E2E EXIT:0`, control
`FAIL: the fabricator is minecraft:air (did the package load?)` + `EXIT:1`, recorded in
`ports/_shared/evidence/hostilenetworks-e2e/`.

## Verification (0.1.0, retired `.hnmod` format — historical)

## Embedded content — one `.hnmod` deliverable (2026-11-10)

The content half now travels **inside** the native bundle (the AE2 pattern, proved
on `charginggadgets`): the built `content/hostilenetworks.hmod` is carried at
`mixins/hostilenetworks/data/hostilenetworks-content.hmod`; `embedded_content.rs` writes it to
`.horizon-cache/` at start and appends it to the dev list from one `content_root`
HEAD injection (`cancellable = true`; bindings `root`, `enabled`, `dev`). One
installed `.hnmod` installs both halves, so the split content+code blocker is
gone. `tools/package.py` packs `data/` and refuses a copy that differs from
`content/hostilenetworks.hmod`.

Verification (2026-11-10, pin `1d63e0a`, Minecraft 26.3):
- **ladder**: `cargo fmt --check`, `clippy --all-targets -- -D warnings` (0
  warnings), `cargo test` **16 passed / 0 failed**, `horizon.py stage / check / test /
  build` all `cargo_exit: 0` (embedded tests included).
- **artifacts**: `content/hostilenetworks.hmod` **28,237 B**, SHA-256 `4d89e61796557ac73aa29afaadf01072469238cfde5278e8625fa20a5379e737`,
  **46** entries; `hostilenetworks-0.1.0.hnmod` **37,986 B**, SHA-256 `96efe6ac6011e5ccc7cc84f63e3246e5a9b179be0fad1e9508cf2f55162eff80`, **18**
  entries (rebuilt locally from these sources with `tools/package.py`; a second
  run is byte-identical and `horizon-mod check --kind native-mod` passes);
  `mixins/hostilenetworks/data/hostilenetworks-content.hmod` is byte-identical to the built `.hmod`.
- **e2e with no `--dev-mod`** (`EMBEDDED=1`): `PASS` + `EXIT:0`; the run printed
  `embedded content: 28237 B, identical to content/hostilenetworks.hmod`.
- **control** (`e2e-control.log`, `.horizon-cache` made unusable): the sample id
  is unknown, `PASS` + `EXIT:0` - the content really comes from the bundle.
- **fail leg** (`NEGATIVE=1`): `FAIL` + `EXIT:1`.
- `check-e2e-logs.py hostilenetworks --strict` green (all logs end `EXIT:<n>`);
  `upstream_ready.py hostilenetworks` -> `READY`, exit 0.

The compile ladder ran on the second build machine; the in-game legs ran locally.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Layout of the evidence: every log is in
`ports/_shared/evidence/hostilenetworks/`.

### Runtime (TDD, red then green)

| Step | Command | Result |
|---|---|---|
| red | `cargo test --locked --offline` with the five decision functions stubbed | **FAILED, 3 passed / 13 failed, exit 101** (`runtime-tests-red.log`, `not implemented: chamber_action` …) |
| green | the same tests against the implementation | **16 passed, 0 failed, exit 0** (`runtime-tests-green.log`) |
| fmt | `cargo fmt --all --check` | exit 0 (`fmt.log`) |
| clippy | `cargo clippy --all-targets --locked --offline -- -D warnings` | exit 0, **0 warnings** (`runtime-clippy.log`) |

The 16 tests pin: the tier cut-offs, only-faulty-cannot-sim, continuous accuracy
(20 data → 9.96 %), the prediction roll's fraction, the two modes' runtimes and
costs, every start gate, the mid-run drain and the finishing tick's free tick,
the pause states, the fabricator's 60/256 rule, its selection validity, output
room, and the zombie row's values.

### Ladder at the campaign pin `1d63e0a` (final sources)

| Step | Command | Result |
|---|---|---|
| stage | `horizon.py stage --horizon …/pins/horizon-1d63e0a` (`HORIZON_MIXINS=…/horizon-mixins-5a64af9`) | `stage_changed: true`, 12 injections, 2 modules |
| check | `horizon.py check` | **`cargo_exit: 0`**, `ladder-check.log` has **0 warnings** |
| embedded tests | `horizon.py test` (`--lib game::hostilenetworks::tests`) | **16 passed, 0 failed, 1240 filtered out** (`ladder-test.log`) |
| fast build | `horizon.py build` | **`cargo_exit: 0`**, 383.5 s, 0 warnings (`ladder-build.log`) |

### In-game e2e (`tools/e2e.sh`, one slot invocation with a rebuild)

`PASS`, **`EXIT:0`** (`e2e.log`). Quoted from the passing run:

```
== control 1: no model in the chamber ==
readout: Simulation Chamber: 0 FE, runtime 0, predictions 0, mode inference, fail model, model -, tier faulty, data 0, slots []
== put a zombie Data Model into slot 0 and type it ==
Slot 0: Zombie Data Model, 20 data
readout: Simulation Chamber: 0 FE, runtime 0, predictions 0, mode inference, fail input, model hostilenetworks:zombie, tier basic, data 20, slots [hostilenetworks:data_model x1]
== control 2: a model and an input, but no energy ==
readout: Simulation Chamber: 0 FE, runtime 0, predictions 0, mode inference, fail energy, model hostilenetworks:zombie, tier basic, data 20, slots [hostilenetworks:data_model x1, hostilenetworks:prediction_matrix x1]
== a self-aware model (accuracy 1.0) so the run always yields a prediction ==
readout: Simulation Chamber: 0 FE, runtime 0, predictions 0, mode inference, fail energy, model hostilenetworks:zombie, tier self_aware, data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:prediction_matrix x1]
== charge the chamber and run one simulation ==
Energy: 2000000 FE
mid-run: Simulation Chamber: 1991936 FE, runtime 177, predictions 1, mode inference, fail none, model hostilenetworks:zombie, tier self_aware, data 1254, slots [hostilenetworks:data_model x1]
after the run: Simulation Chamber: 1969408 FE, runtime 0, predictions 1, mode inference, fail input, model hostilenetworks:zombie, tier self_aware, data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x1, hostilenetworks:prediction x1]
  has(16,101,0) hostilenetworks:overworld_prediction x1: ok
  has(16,101,0) hostilenetworks:prediction x1: ok
  has(16,101,0) hostilenetworks:prediction_matrix x0: ok
== the chamber opens its 4-slot menu ==
menu slots: 4
after the mode click: training
after the second mode click: inference
== carry the prediction to the Loot Fabricator ==
  has(16,101,4) hostilenetworks:prediction x1: ok
== control 3: a charged fabricator with no selection produces nothing ==
readout: Loot Fabricator: 1000000 FE, runtime 0, selection -1, fail input, slots [hostilenetworks:prediction x1]
  has(16,101,4) minecraft:rotten_flesh x0: ok
== click palette row 2 (iron ingot x8) on the fabricator's own screen ==
fabricator menu slots: 17
prediction components: {"hostilenetworks:data_model":"hostilenetworks:zombie"}
gui size: [427.0,240.0]
slot-300 bounds: [187.0,47.0,16.0,16.0]
== each palette row selects its drop ==
  click at 135,98 -> 0
  click at 135,108 -> 1
  click at 135,118 -> 2
  click at 135,128 -> 3
== and row 2 selects iron ingot x8 ==
  click at 135,108 -> 1
== fabricate one iron ingot drop ==
after fabricating: Loot Fabricator: 972096 FE, runtime 0, selection -1, fail model, slots [minecraft:iron_ingot x8]
  has(16,101,0) minecraft:iron_ingot x8: ok
  has(16,101,0) hostilenetworks:prediction x0: ok
== control 4: a wrong item (a Prediction Matrix) in the prediction slot ==
readout: Loot Fabricator: 972096 FE, runtime 0, selection -1, fail model, slots [hostilenetworks:prediction_matrix x1, minecraft:iron_ingot x8]
  has(16,101,0) minecraft:rotten_flesh x0: ok
  has(16,101,0) hostilenetworks:prediction_matrix x1: ok
PASS: the chamber ran a zombie simulation with FE (no model / no energy controls held), produced a base drop and a typed prediction, and the fabricator turned that prediction into iron ingot x8 through its own palette click (no-selection and wrong-item controls held); a plain barrel is not a machine
```

What that transcript proves, and how each claim could fail:

- **FE cost is exactly 239 × 128**: `2,000,000 − 239 × 128 = 1,969,408`, and the
  mid-run energy equals `2,000,000 − (240 − runtime) × 128` — an arithmetic
  identity against the reported runtime, not a loose bound.
- **The four controls hold**: no model (`fail model`), a model with no energy
  (`fail energy`, nothing produced), a charged fabricator with no selection
  (`selection -1`, `runtime 0`, no output), and a wrong item in the prediction
  slot (a Prediction Matrix: `fail model`, nothing produced, the matrix kept).
- **Menus**: 4 and 17 slots at the mod screen; the prediction's components show
  `hostilenetworks:data_model: hostilenetworks:zombie` on the client, so the
  item kept its model across the chamber → player → fabricator move.
- **The palette is the machine's own code**: a synthetic press at four panel
  rows selects 0, 1, 2, 3 in turn, and row 2 then fabricates iron ingot ×8 and
  consumes the prediction.

Controls that make the scenario fail-capable:

| Run | Command | Result |
|---|---|---|
| negative | `NEGATIVE=1 tools/e2e.sh` | **exit 1**: `FAIL: expected 1 x hostilenetworks:overworld_prediction …; got 0` (the chamber really did not produce loot) — `negative.log` |
| counterfactual | `COUNTERFACTUAL=1 tools/e2e.sh` | **PASS, exit 0**: the same setup on a plain barrel answers `No machine at that position.` (`counterfactual.log`) |

### Packages

| Artifact | Size | SHA-256 | Entries |
|---|---:|---|---:|
| `content/hostilenetworks.hmod` | **28,237 B** | `4d89e61796557ac73aa29afaadf01072469238cfde5278e8625fa20a5379e737` | 46 |
| `hostilenetworks-0.1.0.hnmod` | 37,986 B | `96efe6ac6011e5ccc7cc84f63e3246e5a9b179be0fad1e9508cf2f55162eff80` | 18 |

`.hmod` load check (`tools/hmod-load.sh`, shared unmodded game for the pin,
`--dev-mod`): **PASS** — both machines register and all three items exist
(`hmod-load.log`). Negative control, the same game **without** `--dev-mod`:
`Unknown block type 'hostilenetworks:sim_chamber'` and
`unknown item hostilenetworks:data_model`, so the check is not vacuous.

### Mode B + AE2 embedding (2026-11-10) — one listable artifact, re-verified

Pin unchanged (`1d63e0a5…` / `5a64af93…`, schema 6, `game.rs`
`64813cf4…f80f`). The session rebuilt the port from its current sources and
applied the **AE2 embedding pattern** so one `.hnmod` installs the content and
the code (the registry keeps one file per project): `mixins/hostilenetworks/data/hostilenetworks-content.hmod`
is the built `content/hostilenetworks.hmod` byte for byte, `mixins/hostilenetworks/embedded_content.rs`
compiles it in with `native_data!`, and the `embedded-content` `[[injection]]`
(`target = "horizon_client::game::mods::content_root"`, `kind = "HEAD"`,
`cancellable = true`, bindings `root`/`enabled`/`dev`) writes it to the game's
`.horizon-cache` and appends it to the dev-mod list. `tools/package.py` refuses
an embedded copy that differs from the built hmod.

All compile/e2e steps ran through `ports/tools/build-slot.sh` with
`CARGO_INCREMENTAL=0`; the ladder is the shared `tools/ladder-embed.sh`
(hmod build → embed → hnmod → fmt → clippy → test → stage/check/test/build),
evidence `ports/_shared/evidence/hostilenetworks/ladder-*`.

| Step | Result |
|---|---|
| `cargo fmt --all --check` / clippy `-D warnings` | exit 0, **0 warnings** |
| `cargo test --locked --offline` | **16 passed**, 0 failed |
| `horizon.py stage/check/test/build` | `cargo_exit: 0` in every step |
| `content/hostilenetworks.hmod` | **28,237 B**, `4d89e617…e737`, **46 entries**, "no code: content only" |
| `hostilenetworks.hnmod` (single artifact, carries the content) | **37,986 B**, `96efe6ac…ff80`, **18 entries** |
| e2e (with `EMBEDDED=1`, the shipped shape) | default **PASS + `EXIT:0`** / counterfactual **PASS + `EXIT:0`** / negative **FAIL + `EXIT:1`** |
| `check-e2e-logs.py hostilenetworks --strict` | green (`logs=… ok=…`, exit 0) |
| `upstream_ready.py --copyleft hostilenetworks` | **READY**, exit 0 |

Fail-capability: the selftest/negative legs flip a real assertion and exit
non-zero; the embedded shape is the one the artifact ships (no `--dev-mod`), and
the e2e checks the bundle wrote its content out (or the loader reports
`content from 1 mod(s)` when the game consumes the file).

## Review repairs (PR #604)

1. Staging is the orchestrator's (horizon-mods#686).
2. *"The upstream link in the entry is a relative `Shadows-of-Fire/Hostile-Neural-Networks`"*
   — the entry links the absolute GitHub URL and credits Shadows_of_Fire.
3. *"`hostilenetworks model give` and `model held` use unrestricted
   `NativeCommand::new`, whereas other mutating commands use `NativeCommand::op(…, 2)`"*
   — both are now operator-only (level 2); only `info` is open to players.
4. *"`loot_fabricator.json` declares only two data slots, but `fabricator_tick`
   emits five and `on_screen_draw` reads model index at 2 and energy at 3/4"* —
   the menu declares **five** data slots.
5. *"Neither outer bundle nor embedded content includes upstream MIT
   license/copyright notices"* — `mixins/hostilenetworks/LICENSE` and
   `NOTICE.md` (with the upstream copyright) travel inside the `.hnmod`, and
   both sit at the embedded content archive's root.

### Verification after the repairs

- Artifact: `hostilenetworks-0.1.0.hnmod`, 40,808 B, SHA-256 `f5e2f1b49062f87d40e0ff57e0ac03421b9772e588c7ce7fe1b9fb74b2cd431e` (rebuilt twice, identical bytes; `tools/package.py`; the embedded content equals `content/hostilenetworks.hmod`).
- `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings` and `cargo test --locked --offline`: clean, 16 passed; the embedded run (`python3 tools/horizon.py test --horizon ports/_shared/pins/horizon-1d63e0a`) is 16 passed, 0 failed (`target/horizon-test.log`).
- `build-slot.sh e2e --job … --port ports/hostilenetworks -- tools/e2e.sh`: PASS, log `ports/_shared/evidence/hostilenetworks/e2e-repair.log` ends `EXIT:0` (`check-e2e-logs.py hostilenetworks --strict` exit 0).
- `python3 ports/tools/upstream_ready.py hostilenetworks` and `check-skills.py --notes ports/hostilenetworks`: exit 0.

## Migration to the SDK format

*Version **0.2.0**, first publication. Migrated 2026-11-18 from the retired `.hnmod` container
(Horizon's mod-API merge #16941, launcher ≥ 0.2.70; PR #17992 cleans up the old files) to the flat
SDK package at nightly **`0b14f8acfd97fa2c750e42795249dcc981178ca4`** / mixins
**`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`**, `package_format` 6, `content_api` "0.2", for game
26.3. Recipe followed: `ports/imfast/notes.md` → "Migration to the SDK format" (the original
12-step recipe), with `ports/enderstorage/notes.md` (containers, screens, block entities) and
`ports/naturesaura/notes.md` (Parts, `Registrar` declarations) as the second and third references.*

**One flat `hostilenetworks.hmod` now carries the code *and* the content.** `src/runtime.rs` is
**byte-identical** to the retired file (sha256 `4f00bd874d5fcd1ddaf50fa0e83a22a66111c4e65510beb7e8cf6625cc3fa723`,
23,819 B) — `cmp` against the retired copy and `unzip -p hostilenetworks.hmod src/runtime.rs | sha256sum`
against the same file. Only the glue, the manifest and the packaging are new.

### What moved, and where the retired tree is

The whole retired layout is kept as evidence in
`ports/_shared/evidence/hostilenetworks/retired-hnmod-0.1.0/` and was **moved before the first
build** (`cargo horizon-mod build` refuses a root holding retired package paths).

| 0.1.0 path | Now | Evidence copy |
|---|---|---|
| `mixins/hostilenetworks/runtime.rs` | `src/runtime.rs`, copied with `cp`, `cmp`-checked | `retired-hnmod-0.1.0/mixins/hostilenetworks/runtime.rs` |
| `mixins/hostilenetworks/support.rs` (1,079 lines) | `src/support.rs` (the glue: Parts, declarations, commands) + `src/lib.rs` (the one `Hooks`) | `retired-hnmod-0.1.0/mixins/hostilenetworks/support.rs` |
| `mixins/hostilenetworks/horizon-mixin.toml` (2 `[[module]]`, 13 `[[injection]]`) | no plan: typed `Hooks`/Part methods and `Registrar` declarations | `retired-hnmod-0.1.0/mixins/` |
| 13 per-hook `.rs` helpers | methods of the Parts, the two `Hooks` and `Registrar` calls; no per-hook files | `retired-hnmod-0.1.0/mixins/hostilenetworks/*.rs` |
| `mixins/hostilenetworks/data/hostilenetworks-content.hmod` + `embedded_content.rs` (AE2 pattern) | **gone**: the package carries `assets/` and `data/` itself | `retired-hnmod-0.1.0/mixins/` |
| `content/` (`horizon-mod.toml`, `assets/`, `data/`, its `hostilenetworks.hmod`, `target/`) | package root: `assets/`, `data/`; the old content manifest merged into the root one | `retired-hnmod-0.1.0/content/` |
| `hostilenetworks-0.1.0.hnmod` (40,808 B) | `hostilenetworks.hmod` (62,111 B, native + content) | `retired-hnmod-0.1.0/hostilenetworks-0.1.0.hnmod` |
| `compatibility.json`, `rust-toolchain.toml` | `[native]` in `horizon-mod.toml`; the pinned commit and the launcher decide the toolchain | `retired-hnmod-0.1.0/` |
| `tools/horizon.py`, `package.py`, `test_stage.py`, `test_template.py`, `add-notices.py`, `audit/`, `hmod-load.sh`, `ladder-embed.sh`, `__pycache__`, `.github/workflows/ci.yml` | deleted: staging, `.hnmod` packaging and the template CI belong to the retired format | `retired-hnmod-0.1.0/tools/`, `retired-hnmod-0.1.0/.github/` |
| `AGENTS.md` (the retired format's repo instructions), `VALIDATION.md` (0.1.0 ladder) | rewritten for the SDK package; the old files are evidence | `retired-hnmod-0.1.0/` |
| `Cargo.lock` | deleted, never packed (it changes the artifact) | not kept |

**Kept unchanged:** `tools/e2e.sh` (rewritten only where the launch has to name a launcher-built
game — its scenario and assertions are format-independent, see the gaps), `notes.md`,
`FINDINGS.md`, `LICENSE`, `LICENSE-NOTICE.md`.

### Carried content: 45 files, unchanged

`content/assets/` → `assets/` and `content/data/` → `data/`, copied with `cp -a`; every file was
diffed against the retired copy (sha256 of all 45: **0 differences**, same path set). 29 files under
`assets/hostilenetworks/` (2 blockstates, 6 item definitions, 6 models, 11 textures incl. 2
`.mcmeta`, lang), 16 under `data/` (2 blocks, 5 items, 2 menus, 1 creative tab, 3 recipes, 2 loot
tables, the `minecraft:mineable/pickaxe` tag). The old `content/horizon-mod.toml` (id, name,
version, api, side, capabilities) merged into the root manifest.

### File map (0.2.0)

| Path | What it is |
|---|---|
| `horizon-mod.toml` | the only manifest and identity: `id = "hostilenetworks"`, `version = "0.2.0"`, `api = "0.2"`, `side = "both"`, `capabilities = ["registries"]`, `[native]` pinned to `0b14f8a`/`e59da90` |
| `Cargo.toml` | one crate, `edition = "2024"`; its only dependency is `horizon-mod-api` from `.horizon/sdk/` |
| `src/lib.rs` | the one `#[mod_api::horizon_mod] impl Hooks`: `register`, `component_types`, `register_commands`, `run_mod_command` |
| `src/support.rs` | the glue: two `BlockEntityPart`s, four declarations, item components, screens, the eight command bodies. 10 tests |
| `src/runtime.rs` | the pure rules and their 16 tests, **byte-identical** |
| `assets/`, `data/` | the carried content (45 files, unchanged) |
| `LICENSE`, `LICENSE-NOTICE.md`, `README.md` | inside the package |
| `tools/e2e.sh` | the in-game scenario (needs a launcher-built game) |
| `hostilenetworks.hmod` | the deliverable |

### Helper → hook table

Each former injection is now a typed method, a Part method or a declaration; the helper file is gone.

| 0.1.0 injection (hook, API) | 0.2.0 |
|---|---|
| `embedded-content` (`content_root` HEAD, AE2 pattern) | **none** — one `.hmod` carries code and content |
| `component-types` (`component_types` 65) | `Hooks::component_types` → `support::component_ids()` (3 ids) |
| `block-entity` (`block_entity` 15, returned the initial compound) | `BlockEntityPart::block_entity` on both Parts → `Some(Compound::new())` |
| `block-entity-ticks` (15) | `BlockEntityPart::block_entity_ticks` → `event.ticks = true` |
| `block-entity-container` (16/17, built a `ModContainer`) | `Registrar::block_container` with `chamber_container()` / `fabricator_container()` |
| `block-entity-energy` (142, built a `ModEnergyBuffer`) | `Registrar::block_energy` with `chamber_battery()` / `fabricator_battery()` |
| `block-entity-tick` (17, `game`/`pos`/`entity`) | `BlockEntityPart::block_entity_tick` on `ChamberPart` / `FabricatorPart` (dispatch is by block entity type now, so each Part owns one machine and no `is_chamber` test is needed) |
| `screen` (19) | `BlockEntityPart::screen` → `Some(chamber_screen())` / `Some(fabricator_screen())` |
| `screen-draw` (19) | `BlockEntityPart::screen_draw` → `event.draw.text(…)` from `event.data` |
| `screen-click` (20) | `BlockEntityPart::screen_click` → `Option<i32>` menu button |
| `menu-button` (20) | `BlockEntityPart::menu_button` → `event.context.id`, `event.entity` |
| `register-commands` (8) | `Hooks::register_commands` → `support::declare_commands` (same 8 usages) |
| `perform-command` (8, string words) | `Hooks::run_mod_command` with typed arguments: `<pos:block_pos>` → `BlockArgumentValue::BlockPos([i32;3])`, `<amount:integer>`/`<slot:integer>`/`<drop:integer>`/`<data:integer>` → `Integer`, `<model:word>` → `String`; `Flow::Cancel` = handled |
| `[[module]] runtime` | `pub mod runtime;` — an ordinary Rust module |
| `[[module]] state` (support) | `pub mod support;` |

**Readout text is byte-identical to 0.1.0** (`Simulation Chamber: … FE, runtime …, predictions …,
mode …, fail …, model …, tier …, data …, slots […]` / `Loot Fabricator: … FE, runtime …,
selection …, fail …, slots […]`), so the existing in-game assertions still match; the glue tests pin
both exact lines.

What changed in the *plumbing* (not the rules): `game.world.random.next_float()` →
`LevelRef::with_random(host, |r| r.next_float())` on the level in place; `game.native_block_entity_sync`
→ `host.block_entity_sync`; `game.native_component`/`native_set_component` →
`ItemResource::value` / `ItemStack::apply_components`; `game.native_with_mod_block_entity` →
`host.block_entity(level, pos)` handles (`item_slot`/`set_item_slot` inside `host.transaction`,
`merge_data`); `game.held()`/`native_give_stack` → `player.inventory_slots`/`set_inventory_slot`
with the same "same-item slot with room, then the lowest empty slot" order.

### The ladder (all inside `build-slot.sh` leases, `CARGO_INCREMENTAL=0`, no `--target-dir`)

There is no staging step and no staged tree for an SDK package: the crate is built in place against
`.horizon/sdk/`. Every step ran with `BUILD_LOCAL=1` (the slot runner as the lease, the SDK ladder
driven directly; the automatic forward has no copy of `.horizon/sdk`).

| Step | Command | Result |
|---|---|---|
| runtime first (before any glue) | `cargo test --offline` | **16 passed**, 0 failed — `evidence/hostilenetworks/sdk-test-runtime.log` |
| glue red | the same, with the glue's functions stubbed | **16 passed / 10 failed** (`not yet implemented`) — `sdk-test-glue-red.log` |
| tests | `cargo test --offline` on the final sources | **26 passed**, 0 failed (16 `runtime::`, 10 `support::`) — `sdk-test.log` |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, **0 warnings** — `sdk-clippy.log` |
| format | `cargo fmt --check` (**not** `--all`) | `FMT_EXIT:0` — `sdk-fmt.log`; `cmp src/runtime.rs` against the retired copy still clean after `cargo fmt` |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `SDK 0b14f8a … in ./.horizon/sdk`, `Built ./target/horizon-mod/hostilenetworks.hmod` — `sdk-build.log` |
| second build | the same again, lock removed | **identical bytes** (`cmp` clean), sha256 `dfeeb23f…9ba7c` — `sdk-build-second.log` |
| registry check | `cargo horizon-mod check hostilenetworks.hmod` | see below, **CHECK_EXIT:0** — `sdk-check.log` |
| machine form | `cargo horizon-mod check … --json` | `{"ok":true,…,"kind":"native-mod","size":62111,"version":"0.2.0"}` — `sdk-check-json.log` |
| fits the pinned build | `cargo horizon-mod fits hostilenetworks.hmod --build nightly` | `Hostile Neural Networks:` / `0b14f8a  made for`, **FITS_EXIT:0** — `sdk-fits.log` |
| what it uses | `cargo horizon-mod check … --uses` | 337 entries — `sdk-uses.log`, `sdk-uses-from-package.json`, `sdk-uses-summary.txt` |
| runtime untouched | `unzip -p hostilenetworks.hmod src/runtime.rs \| sha256sum` | `4f00bd87…a723` = the retired file, byte for byte |

`check` output, verbatim:

```
hostilenetworks 0.2.0 (native-mod, format native-1/0b14f8acfd97fa2c750e42795249dcc981178ca4/e59da9094f0c2fdda6c627fe9eff22dec6a906f0, for 26.3)
  62111 bytes, SHA-256 dfeeb23f39b8dd1c5047042b2425c7f3ec3d258b41659ce8df215a18c097ba7c, unsigned
  native source: unsandboxed; not executed by the registry check. Compile and test against the exact pinned Horizon and Mixins revisions before review.
```

`fits` output, verbatim:

```
Hostile Neural Networks:
0b14f8a  made for
```

### The package

- **62,111 B**, sha256 `dfeeb23f39b8dd1c5047042b2425c7f3ec3d258b41659ce8df215a18c097ba7c`, **54 entries**.
- Layout: 6 root entries (`horizon-mod.toml`, `Cargo.toml`, `LICENSE`, `LICENSE-NOTICE.md`,
  `README.md`, `uses.json`), 29 under `assets/`, 16 under `data/`, 3 under `src/` (`lib.rs`,
  `runtime.rs`, `support.rs`).
- **No `Cargo.lock`** in the archive; `LICENSE` and `LICENSE-NOTICE.md` are inside it.
- Reproducible: the second build is byte-identical (`cmp` clean).

`uses.json` (337 entries) is the migration's best summary: 10 hook families
(`block_entity`, `block_entity_ticks`, `block_entity_tick`, `screen`, `screen_draw`, `screen_click`,
`menu_button`, `component_types`, `register_commands`, `run_mod_command`), 7 `BlockEntityPart`
methods, 4 `Registrar` declarations (`block_key`, `item_key`, `block_container`, `block_energy`),
the `registries` capability, both macros, 25 traits and 157 types. Full breakdown in
`sdk-uses-summary.txt`.

### Manifest mapping

- `[mod] id` → `id` (also the resource namespace), `[mod] version` → `0.2.0` (the port's version, not
  upstream's 6.5.1), `[mod] priority = 100` → gone (ordering is `#[listener(priority = …)]`; nothing
  here needs it).
- `[compatibility] horizon_revision` / the bundle's mixins revision → `[native] horizon` /
  `[native] mixins`, **exact 40-hex** (`0b14f8acfd97fa2c750e42795249dcc981178ca4` /
  `e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; the mixins commit moved from the old `5a64af93`).
- `api = "0.2"`, `side = "both"` (an integrated server belongs to the client installation, so single
  player and a LAN host keep the machines), `capabilities = ["registries"]` — the schema's one shared
  value, used here because the content declares blocks, items and menus.
- No `license`/`homepage`/`issues` fields: the schema refuses them and `build` strips them; the
  licence travels as `LICENSE` + `LICENSE-NOTICE.md` inside the package.

### Traps this migration cost (beyond the recipe's)

1. **A block on a vanilla template gets a mod block entity type named after the block.** The retired
   `block_entity` hook gave any block id an entity; here the type must be *declared* and attached,
   and `.blocks(&["sim_chamber"])` names `hostilenetworks:sim_chamber` (a bare name is this mod's).
   One Part per machine is therefore the natural shape: `block_entity_tick` and `menu_button`
   dispatch by **entity type**, while `block_entity`, `block_entity_ticks`, `screen*` dispatch by
   **block** — a single Part on both types would have needed an id test in every tick.
2. **`Tag::Int` binds by value from `ItemResource::value`.** `value()` returns `Option<Tag>`
   (owned), so `Some(Tag::Int(v)) => v`, while `Tag::get(&str)` returns `Option<&Tag>` and the same
   pattern needs `*v`. Mixing them is two `E0614`s.
3. **`DimensionKey::id(host)` is the handle, not `host.dimension_key_id(key)`.** The latter is a
   backend read; `/hostilenetworks …` resolves its level with
   `invocation.dimension.id(&*host)` → `host.level(&id)`, so `execute in <dim> run …` reads the right
   level.
4. **`host.transaction(…)` needs the `HostTransaction` trait in scope** (`no method named
   'transaction'`), and `BlockEntityRef::set_item_slot` only exists inside it.
5. **`cargo test` writes `Cargo.lock`, and a packed lock changes the artifact.** Removed immediately
   before each `cargo horizon-mod build`; `.gitignore` carries `/Cargo.lock`.
6. **`cargo fmt` must not touch `runtime.rs`.** It did not (the retired file was already rustfmt
   output), but the `cmp` is run after every format pass regardless.
7. **`build-slot.sh run` reports the exit of the last pipeline element.** A `cargo test | tee` leg
   returned `RUNNER_EXIT:0` on a red run until the wrapped command was given `set -o pipefail` and
   printed `CARGO_EXIT:${PIPESTATUS[0]}`; every ladder claim above quotes that value, not the
   runner's.

### Behaviour that changed with the format (deliberate)

- **The embedded-content workaround is gone.** 0.1.0 wrote its content `.hmod` to `.horizon-cache/`
  and appended it to the dev list because the registry keeps one file per project. The flat package
  carries `assets/` + `data/`, so that injection, its static `native_data!` blob and its control leg
  are deleted. The 0.1.0 control (`EMBEDDED=1` vs `.horizon-cache` made unusable) is therefore
  historical.
- **Block dispatch is by entity type in the tick.** Observable only as: a Part cannot be accidentally
  shared between the two machines. The saved keys, slot indices, energy amounts and readout text are
  unchanged, so an existing world keeps its machines' state.
- **The random draw goes through the level's own stream** (`LevelRef::with_random`), which is what
  `level.random.nextFloat()` wrote back in Java; a copy would have desynced the level's stream.
- **Model, data and iterations are written by rewriting the stack** (`apply_components`) rather than
  mutating a component in place. Same components, same ids; the stack is replaced in its slot.

### Gaps after the migration

Everything in the 0.1.0 feature gap list above still stands (kill-driven model data, attunement, the
other 58 entity and 10 block models, the Deep Learner, the Data Center, Queue mode, the redstone
modes, training-mode data upgrades, the GUI background and the model-rendering item). Added or
confirmed by this format:

1. **No 0.2.0 in-game run.** The e2e needs a game the launcher built with this package
   (`horizon-launcher native-build ports/hostilenetworks --instance <i> --trust-native-code`) and a
   `horizon-ctl` of the same build; neither is installed in this environment and the campaign's
   shared binaries are pinned at `1d63e0a5`/`41f822b6`, not `0b14f8a`. `tools/e2e.sh` is updated for
   a launcher-built game (`GAME=`, optional `CONTROL_GAME=`, `SELFTEST=1` intact) and its assertions
   are unchanged; the 0.1.0 runs in `ports/_shared/evidence/hostilenetworks/` remain the behaviour's
   evidence for a `runtime.rs` that did not change. **No in-game claim is made for 0.2.0.**
2. **The barrel template's block entity is assumed replaced by the declared one.** 0.1.0's
   `block_entity` hook gave the block a mod entity at the pin; the SDK declares a type for the block
   instead. That the declared type (rather than a template-provided vanilla block entity) is the one
   the world creates is exactly what the missing in-game run would prove.
3. **`Registrar::block_container` replaces the hook's container declaration**, so the 4/17 slots and
   their menu ids are declared the same way, but whether the vanilla barrel's own container path
   interferes is likewise unproven here (the 0.1.0 run answered no).
4. **No logger.** A failed slot write or a refused component write is silent; the readout command is
   the only diagnostic (the SDK exports no `log` crate and a native mod may not add one).

`## Upstream defects fixed`: none found in this migration. The carried recipes, tags, loot tables
and model table are the 0.1.0 ones, unchanged (the 0.1.0 defects section, if any, still applies).

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

### Changelog for the first publication (0.2.0)

> **0.2.0 — first publication as an SDK `.hmod`.** Horizon's mod-API merge (launcher ≥ 0.2.70)
> retired the `.hnmod` container, so this is the first version of Hostile Neural Networks for
> Horizon published in the current format: one flat `hostilenetworks.hmod` carrying the code *and*
> the carried content (2 blocks, 5 items, 3 item components, 2 menus, 3 recipes, 2 loot tables, the
> pickaxe tag, the creative tab, lang, models and textures), `api = "0.2"`, `[native]` pinned to
> nightly `0b14f8acfd97fa2c750e42795249dcc981178ca4` and mixins
> `e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, for game 26.3. The retired bundle's twelve hook helpers
> became two block entity Parts (`block_entity`, `block_entity_ticks`, `block_entity_tick`, `screen`,
> `screen_draw`, `screen_click`, `menu_button`) plus four declarations (two containers, two FE
> buffers), `component_types` for the three item components, and the typed
> `register_commands`/`run_mod_command` pair (8 usages, unchanged text); the embedded-content
> injection is gone because the package carries its content itself. `src/runtime.rs` and its 16
> tests are unchanged, byte for byte; the glue adds 10 tests. Implements the Simulation Chamber →
> Prediction → Loot Fabricator loop with the zombie model. Not yet: kill-driven model data,
> attunement, the other 68 models, the Deep Learner, the Data Center, Queue mode, redstone modes and
> the custom GUI background. No in-game run is claimed for this version — the launcher is not
> installed here (the 0.1.0 runs remain the behaviour's evidence).

### Changelog 0.2.3 (2026-11-21)

> **0.2.3 — training mode is real, and the package is re-pinned.** (0.2.2 was a local intermediate, never published: it stamped an explicit `hostilenetworks:data` 0 on a model after an **inference** run, which upstream never does; 0.2.3 gates the data write on `data_gained > 0`.) Training mode now implements
> the other half of `SimChamberTileEntity.serverTick`: a finished 300-tick / 1.2×-energy run adds
> one data to the model in slot 0, adds **no** base drop and **no** prediction, and still counts an
> iteration; a self-aware model is refused with the new `FailureState.CANNOT_TRAIN`
> (`fail cannot_train`) before the output/energy gates, in upstream's gate order (input → redstone
> → cannot-train → output → energy). 0.2.1's training run wrongly produced the inference loot and
> left the model's data untouched. Re-pinned from `0b14f8a` to the campaign pin **`0a875da`**
> (mixins unchanged, `package_format` 6, `content_api` 0.2), and the pure `Item` struct renamed
> `ItemCount` so `fits --build 0b14f8a` stops matching it to the SDK's `Item` and false-failing.
> 31 unit tests. In game: a basic model went 20 → 21 data with no loot and exactly 299 × 154 FE
> spent, a self-aware model answered `cannot_train` without consuming its input or its energy, all
> three carried recipes crafted and consumed their ingredients, every carried item was given and
> read back with an unknown id refused, and both machines dropped themselves to a survival
> pickaxe; control `EXIT:1`, `SELFTEST=1` `EXIT:1`, `NEGATIVE=1` `EXIT:1`.

## Slice 3 — re-cut at `7ec3f5b` + skeleton model (0.2.4, 2026-12-15)

Gate (evidence `ports/_shared/evidence/hostilenetworks-repop/gate.log`): notes.md carried **no**
`## Slice 15 - witch model row (0.2.16, 2026-12-16)

Gate (evidence `ports/_shared/evidence/hostilenetworks-witch/gate.log`): Gap 3
continued from the notes-tail `## Next slice` quoted in the gate log; cod
(Slice 14) precedent quoted there. Upstream witch cites, re-derived this run from
the jar (`ports/_shared/licence-cache/HostileNeuralNetworks-1.21.1-6.5.1.jar`,
`data/hostilenetworks/data_models/witch.json`): L2 entity `minecraft:witch`,
L3 variants `[]`, L8 `sim_cost` 256, L9-11 input
`hostilenetworks:prediction_matrix`, L12-14 base drop
`hostilenetworks:overworld_prediction`, L16-45 fabricator rows in table order
redstone x16, glowstone_dust x16, sugar x32, stick x32, spider_eye x16 and
**glass_bottle x16** (L38-40) - a sixth non-optional row that the dispatch
shorthand and the notes-tail summary listed as five; the jar is the authority -
then L42-44 `reliquary:witch_hat` optional x2, excluded (Reliquary is not
ported, as with the earlier optionals). Landed MODELS table cited in the gate
(`src/runtime.rs` COD L446, the `MODELS` slice L456, cod test L1215): witch is
one more const plus one slice entry. Pin surfaces at `7ec3f5b`: no SDK
registry surface needed (built-in table); the simulation, fabrication, FE and
readout routes are the zombie-through-cod-proven harness commands; no symbol
absent. Gap 1 stays `blocked(no-deep-learner-item-container)` and gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. Merge state checked
before the bump: PR #2620 (Update hostilenetworks 0.2.15) is OPEN with mergedAt
null, registry main lists head 0.2.13 (sha256 `672b1a8b...`) under owners
AdLf0208, and a `gh pr list` search for "hostilenetworks 0.2.16" answered `[]` -
so 0.2.16 was unused everywhere and valid to bump to. Manifest already named
pin `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, mixins unchanged, delivered
0.2.15 package 66,540 B sha256 `ff32dcfa...` re-measured at the gate. Licence
MIT rank 0 (licence-gate exit 0); dispatch-gate exit 0 (OURS on main, Update
route).

TDD record: RED run **49861951318** on GitHub (route: `ROUTE_BACKEND=github`,
full kind, rationale `full: spend-Circle-first remaining 373409 > 25% of
400000 (GH core 98%); circle preflight -> GH: stale .circleci/config.yml on
test/github-actions-hostilenetworks`; `ROUTE_DECISION backend=github
kind=full`): fmt EXIT:0, baseline **43 passed**, the designed unit failure
`the_witch_model_carries_upstreams_table ... FAILED` (`witch is carried`,
runtime.rs:1232), unit EXIT:101, and its e2e job failed in the new phase the
same way (`FAIL: the witch model did not land: ... model
hostilenetworks:cod ...` + EXIT:1).

GREEN attempt 1 ran on CircleCI (workflow **19bed6ff-17dc-46c4-8e74-f68c3c0901e3**,
`ROUTE_DECISION backend=circle kind=full`, remaining 372862 > 25% of 400000,
GH core 89%): its ladder job was green - fmt/clippy EXIT:0, **44 passed**
including `the_witch_model_carries_upstreams_table` - but its e2e job died
before the harness in the template's Pin-facts step: `/bin/bash: line 20:
E2E_HOME: unbound variable` (e2e job_number 19, 43 s). That is a
`template-circle.yml` defect, not this port; recorded here and re-dispatched on
GitHub with `GHSLICE_BACKEND=github` (`ROUTE_DECISION backend=github kind=full`,
`ROUTE_RATIONALE=forced by GHSLICE_BACKEND=github`). A duplicate Circle
pipeline opened by a mis-parsed `--backend` argument
(`eb2f0f9b-0af4-45d0-a5fd-e24578b64aad`) was cancelled immediately (API 202).
GREEN attempt 2, run **49867052141** on GitHub, failed only in the new
screenshot step this slice adds for the vision gate: after the survival
loot-table phase `ctl tp` + `ctl interact` did not open the chamber menu
(`FAIL: the chamber did not open a menu for the screenshot`) while every witch
assertion had already passed. Root cause: the tp/interact is unreliable in that
post-loot survival state; the frame capture was moved into the menu phase where
the chamber screen is provably open (`menu slots: 4` is asserted there) and the
fragile late block was removed. GREEN final run **49875664284** on GitHub
(`ROUTE_DECISION backend=github kind=full`,
`ROUTE_RATIONALE=forced by GHSLICE_BACKEND=github`): conclusion success,
fmt/clippy EXIT:0, **44 passed**, e2e PASS + `EXIT:0` - witch readout exact:
`witch model set: Simulation Chamber: 1518018 FE, runtime 0, predictions 1,
mode inference, fail input, model hostilenetworks:witch, tier self_aware,
data 1254` and `1456834 FE` after run 1 / `1395650 FE` after run 2 (-61184
each, i.e. -239 x 256 exactly); row 0 fabricated redstone x16 with
`minecraft:glowstone_dust x0: ok`, then row 5 fabricated glass_bottle x16 while
redstone stayed x16 and every earlier fabricator output was unchanged (final
slots `[minecraft:iron_ingot x8, minecraft:bone x24, minecraft:gunpowder x32,
minecraft:string x32, minecraft:rotten_flesh x64, minecraft:copper_ingot x8,
minecraft:phantom_membrane x8, minecraft:slime_ball x32,
minecraft:slime_block x3, minecraft:beef x32, minecraft:leather x24,
minecraft:ink_sac x32, minecraft:porkchop x32, minecraft:breeze_rod x16,
minecraft:redstone x16, minecraft:glass_bottle x16]`, both predictions
consumed); the held-stack discipline held twice (`Put hostilenetworks:prediction
x1 in slot 0` after explicit `ctl select hostilenetworks:prediction`); every
earlier headline leg stayed green in the same run. SELFTEST leg: `FAIL:
expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + EXIT:1, naming the observed slots.
Mirrored logs: `ports/_shared/evidence/github-actions-probes/hostilenetworks/`
`run-49875664284/` (RED mirror as `run-49861951318`; the failed GH attempt as
`run-49867052141`; the Circle workflow logs as
`run-19bed6ff-17dc-46c4-8e74-f68c3c0901e3`).

Visual: screenshots read-open 1 frame(s), sha256 57064939f4ae6b3c65158859071721c39b3ba6280a63b88ac89948f84e5887b0, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` (96,709 B, from the `e2e-shots-49875664284`
artifact): the chamber's own screen rendered - the default panel, the four slot
boxes with their items, and the drawn FE/progress/mode/model text lines -
matching the parsed `menu slots: 4` assertion of the same leg. Read-open by the
agent, then deleted locally; the manifest and this hash line are the text
record.

CI: backend=github (ROUTE_DECISION backend=github kind=full override=GHSLICE_BACKEND); first tried circle -> failed: E2E_HOME: unbound variable (pipeline 19bed6ff-17dc-46c4-8e74-f68c3c0901e3); fallback github

Package: built twice with bare `cargo horizon-mod build`, byte-identical (cmp
clean), deployed to the port root: **66,765 B**, sha256
`6979442f5886ecee4f3c850d4d208a4ad4ba16ad52c6e534e87b2c2b31918e12`,
version-inside 0.2.16 at `7ec3f5b`, 54 entries, `cargo horizon-mod check`
exit 0, `fits` answers `7ec3f5b  made for`.

Coverage delta: gap-3 family row "other models" - witch tested (unit table
test + e2e phase 22 above) beside zombie, skeleton, creeper, spider, drowned,
phantom, slime, cow, squid, pig, breeze, chicken and cod; the other 45 entity
and 10 block models remain not ported. Gap 1 and gap 2 rows unchanged as
quoted in the gate. No upstream defect found in this row (the notes-tail
five-row shorthand was incomplete, not the jar).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.16 (2026-12-16)

> **0.2.16 - the witch model.** Gains a fourteenth data model,
> hostilenetworks:witch (sim cost 256 FE/t, Prediction Matrix input,
> overworld prediction base drop; fabricator rows redstone x16,
> glowstone_dust x16, sugar x32, stick x32, spider_eye x16 and
> glass_bottle x16 - the optional reliquary:witch_hat row is left out, as
> with the zombie). 44 unit tests; in game a self-aware witch model ran the
> full loop twice (FE fell by exactly 239 x 256 each run, its predictions
> fabricated redstone x16 on row 0 and glass_bottle x16 on row 5 with
> redstone still x16 and the zombie, skeleton, creeper, spider, drowned,
> phantom, slime, cow, squid, pig, breeze, chicken and cod outputs
> unchanged) beside every earlier leg, with the inverted SELFTEST leg
> failing as required. The harness also captures one read-open screenshot
> of the chamber screen (visual-evidence gate). Still not ported:
> kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 45
> entity and 10 block models, the Deep Learner, the Data Center, Queue and
> redstone modes.

## Next slice

Gap 3 continues: the next entity model row from the Gaps list line
"3. The other 45 entity and 10 block models, their optional drops and the silk-touch
`upgrade_conditions`." - take the next clean row (**glow_squid**, the direct sibling of
the landed squid, from the jar `data/hostilenetworks/data_models/glow_squid.json`:
`sim_cost` 32, input `prediction_matrix`, base drop `overworld_prediction`, one
non-optional fabricator row `minecraft:glow_ink_sac` x32; re-derive all values from the
jar at the gate, do not copy blindly). Tier fit: `machines` - one built-in table row in
`runtime.rs` (`MODELS`), no new content, same chamber/fabricator assertions (sim_cost 32,
so FE falls by 239 x 32 = 7648 per run). In-game assertion: a self-aware glow_squid model
(`modelset ... 1254 hostilenetworks:glow_squid`, readout exact including `model
hostilenetworks:glow_squid, tier self_aware, data 1254`) runs inference (FE -239 x 32
exactly), its prediction with selection row 0 fabricates glow_ink_sac x32, and the
zombie, skeleton, creeper, spider, drowned, phantom, slime, cow, squid, pig, breeze,
chicken, cod and witch headline outputs stay unchanged; SELFTEST inversion still
`EXIT:1` naming the observed slots.

## Slice - glow_squid model row (0.2.17, 2026-12-16)

Gap 3 continues (the "other 45 entity and 10 block models" line): the fifteenth model,
`hostilenetworks:glow_squid`, the direct sibling of the landed squid. Carried: `sim_cost`
32, Prediction Matrix input, `overworld_prediction` base drop x1, one fabricator row
`minecraft:glow_ink_sac` x32. The optional `croptopia:glowing_calamari` row is left out
(Croptopia is not ported), as with the zombie and the squid; `variants` is empty upstream,
so the main row is the whole model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/glow_squid.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
entity `minecraft:glow_squid`, `variants: []`, `sim_cost` 32, input
`hostilenetworks:prediction_matrix`, `base_drop` `hostilenetworks:overworld_prediction` x1,
fabricator rows `croptopia:glowing_calamari` x32 optional then `minecraft:glow_ink_sac` x32.
Gate evidence `../_shared/evidence/hostilenetworks-glow_squid/gate.log`: notes-tail goal
quoted, jar JSON lines 1-28, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already
ported - a continuation slice), manifest 0.2.16 at the gate, delivered package 66,765 B
sha256 `6979442f…8e12`, registry PR #2620 `OPEN` `mergedAt: null` (`Update hostilenetworks
0.2.16`, branch `submit/hostilenetworks-0.2.14`), main entry head 0.2.13
(`672b1a8b…8912`), and 0.2.17 unused.

What changed:
- `src/runtime.rs`: the `GLOW_SQUID` const and its `MODELS` entry, plus the table test
  `the_glow_squid_model_carries_upstreams_table` (name "Glow Squid", sim_cost 32, matrix
  input, overworld base drop, exactly one fab row `glow_ink_sac` x32 and no second row).
- `tools/e2e.sh`: phase 23 - a self-aware glow_squid model set (1254 data), one inference
  run asserted at exactly -239 x 32 FE, the prediction carried with the held-stack
  discipline, row 0 fabricated `glow_ink_sac` x32 with every earlier output asserted
  unchanged (the two witch rows redstone/glass_bottle are moved to the inventory first
  because the 4x4 output grid is full).
- `horizon-mod.toml`: 0.2.16 -> 0.2.17. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then one GREEN):
- RED run **49891280388** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core 89%):
  fmt EXIT:0, baseline **44 passed**, the designed failure
  `the_glow_squid_model_carries_upstreams_table ... FAILED` (`glow_squid is carried`,
  runtime.rs:1186:62), unit **EXIT:101**. Its e2e leg still ended EXIT:0 on the 0.2.16
  phases - the glow_squid e2e phase did not exist in that commit; red-first was the unit
  test.
- GREEN run **49901755521** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core
  94%, `LEDGER_REMAINING=372611`): conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit
  **45 passed** EXIT:0, e2e PASS + EXIT:0.

In-game glow_squid leg (mirrored `run-49901755521/e2e-human.log`):
`== a glow_squid model runs the same loop (gap 3 subset, 0.2.17) ==`;
`glow_squid model set: Simulation Chamber: 1395650 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:glow_squid, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x19]`;
`after the glow_squid run: Simulation Chamber: 1388002 FE, … slots
[hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x20,
hostilenetworks:prediction x1]` - exactly 7648 FE less (239 x 32); `putglow: Put
hostilenetworks:prediction x1 in slot 0`; `after fabricating glow_squid row 0: Loot
Fabricator: 654400 FE, runtime 0, selection -1, fail model, slots [minecraft:iron_ingot x8,
minecraft:bone x24, minecraft:gunpowder x32, minecraft:string x32, minecraft:rotten_flesh
x64, minecraft:copper_ingot x8, minecraft:phantom_membrane x8, minecraft:slime_ball x32,
minecraft:slime_block x3, minecraft:beef x32, minecraft:leather x24, minecraft:ink_sac x32,
minecraft:porkchop x32, minecraft:breeze_rod x16, minecraft:glow_ink_sac x32]` and
`has(22,101,1) minecraft:glow_ink_sac x32: ok`. SELFTEST leg: `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 aae9269b95cdc1fcdd292ce3b9ccebd95eb7af43d2c38ce45e879f287e5435da, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-49901755521` artifact (mirrored to
`../_shared/evidence/hostilenetworks/shots-49901755521/`): the chamber's own screen
rendered - the default panel, the four slot boxes with their items and the drawn
FE/progress/mode/model text lines - matching the parsed `menu slots: 4` assertion of the
same leg. Read-open by the agent; the PNG was gone from the evidence directory when the
delete step ran a minute later (another session's sweep - several agents share this
machine), so the manifest and this hash line are the retained text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice with bare `cargo horizon-mod build`, byte-identical (cmp clean),
deployed to the port root: **66,941 B**, sha256
`d39062e7edc220c9bc07b8046be10f868da545eea4f3d4326b8b132232dd2ceb`, version-inside 0.2.17
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0, `fits --build 7ec3f5b` answers
`7ec3f5b  made for`. Receipt: `RECEIPT.md`.

Coverage delta: gap-3 family row "other models" - glow_squid tested (unit table test + e2e
phase 23 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod and witch; the other 44 entity and 10 block models remain
not ported. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the optional croptopia row is a dependency exclusion, not a defect).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.17 (2026-12-16)

> **0.2.17 - the glow_squid model.** Gains a fifteenth data model,
> hostilenetworks:glow_squid (sim cost 32 FE/t, Prediction Matrix input, overworld
> prediction base drop; one fabricator row glow_ink_sac x32 - the optional croptopia row
> is left out, as with the zombie and the squid). 45 unit tests; in game a self-aware
> glow_squid model ran inference (FE fell by exactly 239 x 32 = 7648), its prediction
> fabricated glow_ink_sac x32 on row 0 with every earlier model output unchanged, beside
> every earlier leg, with the inverted SELFTEST leg failing as required. Still not
> ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 44 entity and
> 10 block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next entity model row from the Gaps list line
"3. The other 45 entity and 10 block models, their optional drops and the silk-touch
`upgrade_conditions`." - take the next clean row (**mooshroom**, from the jar
`data/hostilenetworks/data_models/mooshroom.json`: `variants: []`, `sim_cost` 64, input
`prediction_matrix`, base drop `overworld_prediction` x1, four non-optional fabricator
rows `minecraft:beef` x32, `minecraft:leather` x24, `minecraft:red_mushroom` x16,
`minecraft:brown_mushroom` x16; re-derive all values from the jar at the gate, do not
copy blindly - `rabbit` is skipped for now because its `variants` names a Twilight Forest
entity the port does not carry). Tier fit: `machines` - one built-in table row in
`runtime.rs` (`MODELS`), no new content, same chamber/fabricator assertions (sim_cost 64,
so FE falls by 239 x 64 = 15296 per run). In-game assertion: a self-aware mooshroom model
(`modelset ... 1254 hostilenetworks:mooshroom`, readout exact including `model
hostilenetworks:mooshroom, tier self_aware, data 1254`) runs inference (FE -239 x 64
exactly); its prediction is carried with the held-stack discipline, the cow's beef x32 and
leather x24 are taken to the inventory first (they would otherwise merge), then rows 0-3
fabricate beef x32, leather x24, red_mushroom x16 and brown_mushroom x16 while the zombie,
skeleton, creeper, spider, drowned, phantom, slime, cow, squid, pig, breeze, chicken, cod,
witch and glow_squid headline outputs stay unchanged; SELFTEST inversion still `EXIT:1`
naming the observed slots.

## Slice - mooshroom model row (0.2.18, 2026-12-16)

Gap 3 continues (the "other 45 entity and 10 block models" line): the sixteenth model,
`hostilenetworks:mooshroom`, a sibling of the cow. Carried: `sim_cost` 64, Prediction
Matrix input, `overworld_prediction` base drop x1, and four non-optional fabricator rows
`minecraft:beef` x32, `minecraft:leather` x24, `minecraft:red_mushroom` x16 and
`minecraft:brown_mushroom` x16. `variants` is empty upstream and there is no optional
row, so the four rows are the whole model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/mooshroom.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:mooshroom`, L3 `variants: []`, L6 `sim_cost` 64, L7-9 input
`hostilenetworks:prediction_matrix`, L10-13 base drop `hostilenetworks:overworld_prediction`
x1, L16-19 beef x32, L20-23 leather x24, L24-27 red_mushroom x16, L28-31 brown_mushroom x16.
No `optional` row and no variant, so nothing is excluded.
Gate evidence `../_shared/evidence/hostilenetworks-mooshroom/gate.log`: notes-tail goal
quoted, jar JSON lines, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3`
(already ported - a continuation slice), manifest 0.2.17 at the gate, delivered package
66,941 B sha256 `d39062e7…2ceb`, registry PR #2620 `OPEN` `mergedAt: null`
(`Update hostilenetworks 0.2.17`, branch `submit/hostilenetworks-0.2.14`), main entry head
0.2.13 (`672b1a8b…8912`), and 0.2.18 unused.

What changed:
- `src/runtime.rs`: the `MOOSHROOM` const and its `MODELS` entry, plus the table test
  `the_mooshroom_model_carries_upstreams_table` (name "Mooshroom", sim_cost 64, matrix
  input, overworld base drop, exactly four fab rows beef x32 / leather x24 /
  red_mushroom x16 / brown_mushroom x16 and no fifth).
- `tools/e2e.sh`: phase 24 - a self-aware mooshroom model (1254 data) runs inference four
  times, each run asserted at exactly -239 x 64 FE, and each prediction is carried with
  the held-stack discipline and fabricates rows 0-3, with every earlier output asserted
  unchanged. The cow's beef/leather and the zombie's iron ingot are parked in the player
  inventory first (four new rows need four free output slots; the 4x4 grid held fifteen
  stacks after glow_squid), and the inventory is cleared before that so
  `select hostilenetworks:prediction` still reaches the hotbar - a full hotbar sends the
  prediction to the main inventory, where select refuses it (measured in the first GREEN
  attempt, run 49923236427: `FAIL: the held stack put was not the mooshroom prediction 0:
  Put minecraft:beef x32 in slot 0`).
- `horizon-mod.toml`: 0.2.17 -> 0.2.18. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **49915615991** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core 89%):
  fmt EXIT:0, baseline **45 passed**, the designed failure
  `the_mooshroom_model_carries_upstreams_table ... FAILED` (`mooshroom is carried`,
  runtime.rs:1183:60), unit **EXIT:101**. Its e2e leg still ended EXIT:0 on the 0.2.17
  phases - the mooshroom e2e phase did not exist in that commit; red-first was the unit
  test.
- GREEN attempt 1 run **49923236427** (GitHub; `ROUTE_DECISION backend=github kind=full`):
  ladder green (fmt/clippy EXIT:0, **46 passed** EXIT:0), e2e failed in the new phase at
  the select/merge trap above; fixed with the inventory clear.
- GREEN final run **49928158622** (GitHub; `ROUTE_DECISION backend=github kind=full`):
  conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit **46 passed** EXIT:0,
  e2e PASS + EXIT:0.

In-game mooshroom leg (mirrored `run-49928158622/e2e-human.log`):
`== a mooshroom model runs the same loop four times (gap 3 subset, 0.2.18) ==`;
`mooshroom model set: Simulation Chamber: 1388002 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:mooshroom, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x20]`; the four run
readouts are `1372706`, `1357410`, `1342114`, `1326818` FE - each exactly 15296 less
(239 x 64); `after fabricating mooshroom row 0: Loot Fabricator: 641600 FE, runtime 0,
selection -1, fail model, slots [minecraft:beef x32, minecraft:bone x24, …]` and after
row 3: `Loot Fabricator: 595520 FE, runtime 0, selection -1, fail model, slots
[minecraft:beef x32, minecraft:bone x24, minecraft:gunpowder x32, minecraft:string x32,
minecraft:rotten_flesh x64, minecraft:copper_ingot x8, minecraft:phantom_membrane x8,
minecraft:slime_ball x32, minecraft:slime_block x3, minecraft:leather x24,
minecraft:red_mushroom x16, minecraft:ink_sac x32, minecraft:porkchop x32,
minecraft:breeze_rod x16, minecraft:glow_ink_sac x32, minecraft:brown_mushroom x16]`.
SELFTEST leg: `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 e330349eb982d940032b025d03b282a68e426784cd21a42552afa0727b12cf3b, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-49928158622` artifact (95,419 B,
mirrored to `../_shared/evidence/hostilenetworks/shots-49928158622/`): the chamber's own
screen rendered - the default panel, the four slot boxes with their items and the drawn
FE/progress/mode/model text lines - matching the parsed `menu slots: 4` assertion of the
same leg. Read-open by the agent, then deleted locally; the manifest and this hash line
are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice with bare `cargo horizon-mod build`, byte-identical (cmp clean),
deployed to the port root: **67,128 B**, sha256
`bed978eed7f5807fdc26c188405553e1b2cf602bbcd0b943312298a2da10b5cd`, version-inside 0.2.18
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0, `fits --build 7ec3f5b` answers
`7ec3f5b  made for`. Receipt: `RECEIPT.md`.

Coverage delta: gap-3 family row "other models" - mooshroom tested (unit table test + e2e
phase 24 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch and glow_squid; the other 43 entity and 10 block
models remain not ported. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2
stays `blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found
in this row.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.18 (2026-12-16)

> **0.2.18 - the mooshroom model.** Gains a sixteenth data model,
> hostilenetworks:mooshroom (sim cost 64 FE/t, Prediction Matrix input, overworld
> prediction base drop; four fabricator rows beef x32, leather x24, red_mushroom x16
> and brown_mushroom x16 - no optional rows upstream). 46 unit tests; in game a
> self-aware mooshroom model ran inference four times (FE fell by exactly 239 x 64 =
> 15296 each run) and its predictions fabricated rows 0-3 while the fifteen earlier
> model outputs stayed unchanged, beside every earlier leg, with the inverted SELFTEST
> leg failing as required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 43 entity and 10
> block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 45 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**snow_golem** (jar `data/hostilenetworks/data_models/snow_golem.json`: `variants: []`,
`sim_cost` 64, Prediction Matrix input, `overworld_prediction` base drop, fabricator
rows `minecraft:snowball` x32 non-optional and `reliquary:frozen_core` x2 optional
(excluded - Reliquary is not ported); re-derive all values from the jar at the gate, do
not copy blindly). Tier fit: `machines` - one built-in table row in `runtime.rs`
(`MODELS`), no new content, the same chamber/fabricator assertions (sim_cost 64, so FE
falls by 239 x 64 = 15296 per run). In-game assertion: a self-aware snow_golem model
(`modelset ... 1254 hostilenetworks:snow_golem`, readout exact including `model
hostilenetworks:snow_golem, tier self_aware, data 1254`) runs inference (FE -239 x 64
exactly), its prediction fabricates row 0 `minecraft:snowball` x32 while every earlier
output stays unchanged (the 4x4 grid is full after this slice, so output stacks move to
the inventory first), and SELFTEST inversion still exits 1 naming the observed slots.

## Slice - snow_golem model row (0.2.19, 2026-12-17)

Gap 3 continues (the "other 45 entity and 10 block models" line): the seventeenth model,
`hostilenetworks:snow_golem`. Carried: `sim_cost` 64, Prediction Matrix input,
`overworld_prediction` base drop x1, one non-optional fabricator row `minecraft:snowball`
x32. The optional `reliquary:frozen_core` x2 row is left out (Reliquary is not ported), as
with the zombie and the squid; `variants` is empty upstream, so the main row is the whole
model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/snow_golem.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:snow_golem`, L3 `variants: []`, L6 `sim_cost` 64, L7-9 input
`hostilenetworks:prediction_matrix`, L10-13 base drop `hostilenetworks:overworld_prediction`
x1, L16-19 `minecraft:snowball` x32, L20-24 `reliquary:frozen_core` x2 optional.
Gate evidence `../_shared/evidence/hostilenetworks-snow_golem/gate.log`: notes-tail goal
quoted, jar JSON lines 1-26, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3`
(already ported - a continuation slice), manifest 0.2.18 at the gate, delivered package
67,134 B sha256 `bed978ee…b5cd`, registry PR #2620 `OPEN` `mergedAt: null`
(`Update hostilenetworks 0.2.18`, branch `submit/hostilenetworks-0.2.14`), main entry head
0.2.13 (`672b1a8b…8912`), and 0.2.19 unused.

What changed:
- `src/runtime.rs`: the `SNOW_GOLEM` const and its `MODELS` entry, plus the table test
  `the_snow_golem_model_carries_upstreams_table` (name "Snow Golem", sim_cost 64, matrix
  input, overworld base drop, exactly one fab row `snowball` x32 and no second row).
- `src/support.rs`: the fabricator distributes one row across its output slots at each
  slot's own max stack size (`host.max_stack_size`) instead of a hardcoded 64.
- `tools/e2e.sh`: phase 25 - a self-aware snow_golem model (1254 data), one inference run
  asserted at exactly -239 x 64 FE, the prediction carried with the held-stack discipline,
  row 0 fabricated `snowball` x32 (two 16-stacks) with every earlier output asserted
  unchanged (glow_ink_sac x32 and brown_mushroom x16 are moved to the inventory first).
- `horizon-mod.toml`: 0.2.18 -> 0.2.19. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **49936762100** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core 87%):
  fmt EXIT:0, baseline **46 passed**, the designed failure
  `the_snow_golem_model_carries_upstreams_table ... FAILED` (`snow_golem is carried`),
  unit **EXIT:101**. Its e2e leg still ended EXIT:0 on the 0.2.18 phases - the snow_golem
  e2e phase did not exist in that commit; red-first was the unit test.
- GREEN attempt 1 run **49944069475** (GitHub; `ROUTE_DECISION backend=github kind=full`):
  ladder green (fmt/clippy EXIT:0, **47 passed**), e2e failed in the new phase:
  `FAIL: expected 32 x minecraft:snowball at 22,101,1; got 0` with
  `Rejected block entity writeback: entity type hostilenetworks:loot_fabricator, hook
  block_entity_tick, reason InvalidStack` - the snowball's max stack is 16 and the glue
  assumed 64 (see Upstream defects fixed).
- GREEN final run **49947681991** (GitHub; `ROUTE_DECISION backend=github kind=full`):
  conclusion success, fmt EXIT:0, clippy EXIT:0, unit **47 passed** EXIT:0, e2e PASS + EXIT:0.

In-game snow_golem leg (mirrored `run-49947681991/e2e-human.log`):
`== a snow_golem model runs the same loop (gap 3 subset, 0.2.19) ==`;
`snow_golem model set: Simulation Chamber: 1326818 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:snow_golem, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x24]`;
`after the snow_golem run: Simulation Chamber: 1311522 FE, … slots
[hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x25,
hostilenetworks:prediction x1]` - exactly 15296 FE less (239 x 64); `putsnow: Put
hostilenetworks:prediction x1 in slot 0`; `after fabricating snow_golem row 0: Loot
Fabricator: 582720 FE, runtime 0, selection -1, fail model, slots [minecraft:beef x32,
minecraft:bone x24, minecraft:gunpowder x32, minecraft:string x32, minecraft:rotten_flesh
x64, minecraft:copper_ingot x8, minecraft:phantom_membrane x8, minecraft:slime_ball x32,
minecraft:slime_block x3, minecraft:leather x24, minecraft:red_mushroom x16,
minecraft:ink_sac x32, minecraft:porkchop x32, minecraft:breeze_rod x16, minecraft:snowball
x16, minecraft:snowball x16]` and `has(22,101,1) minecraft:snowball x32: ok`. SELFTEST leg:
`FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 3bf265080846835520903ed1b249ac5f59284fe7faf7f30e99fdc25c73a146a1, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-49947681991` artifact (mirrored to
`../_shared/evidence/hostilenetworks/shots-49947681991/`): the chamber's own screen
rendered - the default panel, the four slot boxes with their items and the drawn
FE/progress/mode/model text lines - matching the parsed `menu slots: 4` assertion of the
same leg. Read-open by the agent, then deleted locally; the manifest and this hash line
are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice with bare `cargo horizon-mod build`, byte-identical (cmp clean),
deployed to the port root: **67,647 B**, sha256
`ddaa9ddd904f554c8e915b9b9b9ec04d21e3d3d807f4b90b1f511fc090ca8f8a`, version-inside 0.2.19
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0, `fits --build 7ec3f5b` answers
`7ec3f5b  made for`. Receipt: `RECEIPT.md`.

Coverage delta: gap-3 family row "other models" - snow_golem tested (unit table test + e2e
phase 25 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid and mooshroom; the other 42 entity and
10 block models remain not ported. Gap 1 stays `blocked(no-deep-learner-item-container)`,
gap 2 stays `blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed

- **A fabricator row may exceed the item's max stack (snowball x32, max 16).** The jar's
  snow_golem row names 32 snowballs, but a snowball stacks to 16; the first hosted GREEN
  attempt (run 49944069475) wrote one 32-stack and the pin rejected the block entity's
  writeback (`reason InvalidStack`), so the row produced nothing. The port now distributes
  one row across the output slots, each capped by `host.max_stack_size` (the pin's own
  container rule), so the row lands as two stacks of 16; the e2e asserts the total is 32
  and that no snowball slot exceeds 16. A user sees the full 32 snowballs in two stacks.
  Worth an upstream report? No - Java's slot holds the 32-stack and splits on take; only
  the pin's validated writeback demands the split.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.19 (2026-12-17)

> **0.2.19 - the snow_golem model.** Gains a seventeenth data model,
> hostilenetworks:snow_golem (sim cost 64 FE/t, Prediction Matrix input, overworld
> prediction base drop; one fabricator row snowball x32 - the optional reliquary row is
> left out, as with the zombie). 47 unit tests; in game a self-aware snow_golem model ran
> inference (FE fell by exactly 239 x 64 = 15296), its prediction fabricated snowball x32
> on row 0 with every earlier model output unchanged, beside every earlier leg, with the
> inverted SELFTEST leg failing as required. The fabricator now splits an output larger
> than the item's max stack across slots (snowball 16+16) instead of writing one invalid
> stack. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 42 entity and 10
> block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 42 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**iron_golem** (jar `data/hostilenetworks/data_models/iron_golem.json`: `variants: []`,
`sim_cost` 1024, Prediction Matrix input, `overworld_prediction` base drop, two
non-optional fabricator rows `minecraft:iron_ingot` x32 and `minecraft:poppy` x24;
re-derive all values from the jar at the gate, do not copy blindly - `sheep`, `hoglin`,
`ghast` and `enderman` are skipped for now because their `variants` name entities the
port does not carry, and `blaze`/`magma_cube`/`shulker` because their base drop is a
prediction item the port does not carry). Tier fit: `machines` - one built-in table row
in `runtime.rs` (`MODELS`), no new content, the same chamber/fabricator assertions
(sim_cost 1024, so FE falls by 239 x 1024 = 244736 per run). In-game assertion: a
self-aware iron_golem model (`modelset ... 1254 hostilenetworks:iron_golem`, readout
exact including `model hostilenetworks:iron_golem, tier self_aware, data 1254`) runs
inference (FE -239 x 1024 exactly), its prediction fabricates row 0 `minecraft:iron_ingot`
x32 and a second prediction row 1 `minecraft:poppy` x24 while every earlier output stays
unchanged (two output stacks move to the inventory first), and SELFTEST inversion still
exits 1 naming the observed slots.

## Slice - iron_golem model row (0.2.20, 2026-12-17)

Gap 3 continues (the "other 42 entity and 10 block models" line): the eighteenth model,
`hostilenetworks:iron_golem`. Carried: `sim_cost` 1024, Prediction Matrix input,
`overworld_prediction` base drop x1, and two non-optional fabricator rows
`minecraft:iron_ingot` x32 and `minecraft:poppy` x24. No optional row upstream and
`variants` is empty, so the two rows are the whole model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/iron_golem.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:iron_golem`, L3 `variants: []`, L6 `sim_cost` 1024, L7-9 input
`hostilenetworks:prediction_matrix`, L10-13 base drop `hostilenetworks:overworld_prediction`
x1, L15-19 `minecraft:iron_ingot` x32, L20-23 `minecraft:poppy` x24. No `optional` row and
no variant, so nothing is excluded.

Gate evidence `../_shared/evidence/hostilenetworks-iron_golem/gate.log`: notes-tail goal
quoted, jar JSON lines 1-25, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3`
(already ported - a continuation slice), manifest 0.2.19 at the gate, delivered package
67,647 B sha256 `ddaa9ddd…8f8a`, registry PR #2620 `OPEN` `mergedAt: null`
(`Update hostilenetworks 0.2.19`, branch `submit/hostilenetworks-0.2.14`; its entry also
carries 0.2.18), main entry head 0.2.13 (`672b1a8b…8912`), and 0.2.20 unused.

What changed:
- `src/runtime.rs`: the `IRON_GOLEM` const and its `MODELS` entry, plus the table test
  `the_iron_golem_model_carries_upstreams_table` (name "Iron Golem", sim_cost 1024, matrix
  input, overworld base drop, exactly two fab rows iron_ingot x32 / poppy x24 and no third).
- `tools/e2e.sh`: phase 26 - a self-aware iron_golem model (1254 data) runs inference twice,
  each run asserted at exactly -239 x 1024 FE, each prediction carried with the held-stack
  discipline and fabricating row 0 `iron_ingot` x32 then row 1 `poppy` x24, with every
  earlier output asserted unchanged. The two snowball stacks are taken to the player
  inventory first (the 4x4 grid is full after snow_golem) and the inventory is cleared
  before that so `select hostilenetworks:prediction` still reaches the hotbar - the
  mooshroom phase's measured trap.
- `horizon-mod.toml`: 0.2.19 -> 0.2.20. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **49954273942** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core
  94%): fmt EXIT:0, baseline **47 passed**, the designed failure
  `the_iron_golem_model_carries_upstreams_table ... FAILED` (`iron_golem is carried`,
  runtime.rs:1394:62), unit **EXIT:101**. Its e2e leg still ended EXIT:0 on the 0.2.19
  phases - the iron_golem e2e phase did not exist in that commit; red-first was the unit
  test.
- GREEN attempt 1 run **49961810864** (GitHub; `ROUTE_DECISION backend=github kind=full`,
  GH core 93%): ladder green (fmt/clippy EXIT:0, **48 passed**), e2e PASS, but the
  workflow's inverted-SELFTEST step concluded failure: the current template requires the
  inverted log to carry the marker `(selftest, must fail)`, which this port's say line did
  not print, although all three inverted attempts did exit 1 as required. Harness text
  fixed: the SELFTEST say line now ends `(selftest, must fail)`. Not a product defect.
- GREEN final run **49969865985** (GitHub; `ROUTE_DECISION backend=github kind=full`,
  GH core 94%): conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit **48 passed**
  EXIT:0, e2e PASS + EXIT:0.

In-game iron_golem leg (mirrored `run-49969865985/e2e-human.log`):
`== an iron_golem model runs the same loop twice (gap 3 subset, 0.2.20) ==`;
`iron_golem model set: Simulation Chamber: 1311522 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:iron_golem, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x25]`;
`after the iron_golem run 0: Simulation Chamber: 1066786 FE, …` and `after the iron_golem
run 1: Simulation Chamber: 822050 FE, …` - exactly 244736 FE less each run (239 x 1024);
`putiron0: Put hostilenetworks:prediction x1 in slot 0` / `putiron1: Put
hostilenetworks:prediction x1 in slot 0`; `after fabricating iron_golem row 0: Loot
Fabricator: 567872 FE, runtime 0, selection -1, fail model, slots [minecraft:beef x32,
minecraft:bone x24, minecraft:gunpowder x32, minecraft:string x32, minecraft:rotten_flesh
x64, minecraft:copper_ingot x8, minecraft:phantom_membrane x8, minecraft:slime_ball x32,
minecraft:slime_block x3, minecraft:leather x24, minecraft:red_mushroom x16,
minecraft:ink_sac x32, minecraft:porkchop x32, minecraft:breeze_rod x16,
minecraft:iron_ingot x32]` and after row 1 the same list with `minecraft:iron_ingot x32,
minecraft:poppy x24` (every earlier output unchanged, both predictions consumed).
SELFTEST leg: `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 3 frame(s), sha256 c3db99fc9f0692b284ac61f3fb624a06764f7bcec1bfdf94e80291152db68387, 5407fd15d8bbadef6579a81ed167cc62a75a28976ced89fc9c7662d08a26b377, 66b5cb1c9ff5f1e0ac1978d982e2b5643123c5ea35c25040dbd68fc686a37a62, verdict recorded, PNGs deleted

The three `hostilenetworks-chamber.png` frames (the RED run, the failed GREEN attempt and
the final GREEN run, from their `e2e-shots-<runid>` artifacts, mirrored to
`../_shared/evidence/hostilenetworks/shots-<runid>/`) all show the chamber's own screen
rendered - the default panel, the four slot boxes with their items and the drawn
FE/progress/mode/model text lines - matching the parsed `menu slots: 4` assertion of the
same leg. Read-open by the agent, then deleted locally; the manifests and this hash line
are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice with bare `cargo horizon-mod build`, byte-identical (same sha256 both
runs), deployed to the port root: **67,793 B**, sha256
`28f4d0988606c1b3d3d7b06525df8faf1a040298a2465fdbf2ed1fd35aa02b5b`, version-inside 0.2.20
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0, `fits --build 7ec3f5b` answers
`7ec3f5b  made for`. Receipt: `RECEIPT.md`.

Coverage delta: gap-3 family row "other models" - iron_golem tested (unit table test + e2e
phase 26 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom and snow_golem; the other 41
entity and 10 block models remain not ported. Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.20 (2026-12-17)

> **0.2.20 - the iron_golem model.** Gains an eighteenth data model,
> hostilenetworks:iron_golem (sim cost 1024 FE/t, Prediction Matrix input, overworld
> prediction base drop; two fabricator rows iron_ingot x32 and poppy x24 - no optional
> rows upstream). 48 unit tests; in game a self-aware iron_golem model ran inference twice
> (FE fell by exactly 239 x 1024 = 244736 each run) and its predictions fabricated
> iron_ingot x32 (row 0) and poppy x24 (row 1) while the seventeen earlier model outputs
> stayed unchanged, beside every earlier leg, with the inverted SELFTEST leg failing as
> required. The SELFTEST say line now carries the pipeline's `(selftest, must fail)`
> marker. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 41 entity and 10
> block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 41 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**evoker** (jar `data/hostilenetworks/data_models/evoker.json`: no `neoforge:conditions`,
`variants: []`, `sim_cost` 1024, Prediction Matrix input, `overworld_prediction` base drop
x1, two non-optional fabricator rows `minecraft:totem_of_undying` x2 and
`minecraft:emerald` x16; re-derive all values from the jar at the gate, do not copy
blindly - `bat` is skipped because its only fabricator row is `reliquary:bat_wing` behind
a `neoforge:mod_loaded reliquary` condition and Reliquary is not ported, and the
variant/base-drop skips recorded above still stand). Tier fit: `machines` - one built-in
table row in `runtime.rs` (`MODELS`), no new content, the same chamber/fabricator
assertions (sim_cost 1024, so FE falls by 239 x 1024 = 244736 per run). In-game
assertion: a self-aware evoker model (`modelset ... 1254 hostilenetworks:evoker`, readout
exact including `model hostilenetworks:evoker, tier self_aware, data 1254`) runs inference
twice (FE -239 x 1024 exactly each), its predictions fabricate row 0
`minecraft:totem_of_undying` x2 and row 1 `minecraft:emerald` x16 while the iron_golem and
every earlier headline output stay unchanged (two output stacks move to the inventory
first: the 4x4 grid is full), and SELFTEST inversion still exits 1 naming the observed
slots.

## Slice - evoker model row (0.2.21, 2026-12-17)

Gap 3 continues (the "other 41 entity and 10 block models" line): the nineteenth model,
`hostilenetworks:evoker`. Carried: `sim_cost` 1024, Prediction Matrix input,
`overworld_prediction` base drop x1, and two non-optional fabricator rows
`minecraft:totem_of_undying` x2 and `minecraft:emerald` x16. No optional row upstream and
`variants` is empty, so the two rows are the whole model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/evoker.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:evoker`, L3 `variants: []`, no `neoforge:conditions`, L6 `sim_cost`
1024, L7-9 input `hostilenetworks:prediction_matrix`, L10-13 base drop
`hostilenetworks:overworld_prediction` x1, L16-24 `minecraft:totem_of_undying` x2 and
`minecraft:emerald` x16. The sibling `bat` is skipped: its `neoforge:conditions` require
`reliquary` loaded and its only row is `reliquary:bat_wing` x8, and Reliquary is not
ported.

Gate evidence `../_shared/evidence/hostilenetworks-evoker/gate.log`: notes-tail goal
quoted, jar JSON lines 1-25 plus the bat skip, `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never an Add"),
`PRECHECK_EXIT:3` (already ported - a continuation slice), manifest 0.2.20 at the gate,
delivered package 67,793 B sha256 `28f4d098…b5b`, registry PR #2620 `OPEN` `mergedAt: null`
(`Update hostilenetworks 0.2.20`, branch `submit/hostilenetworks-0.2.14`), main entry head
0.2.13 (`672b1a8b…8912`), and 0.2.21 unused.

What changed:
- `src/runtime.rs`: the `EVOKER` const and its `MODELS` entry, plus the table test
  `the_evoker_model_carries_upstreams_table` (name "Evoker", sim_cost 1024, matrix input,
  overworld base drop, exactly two fab rows totem_of_undying x2 / emerald x16 and no third).
- `tools/e2e.sh`: phase 27 - a self-aware evoker model (1254 data) runs inference twice,
  each run asserted at exactly -239 x 1024 FE, each prediction carried with the held-stack
  discipline and fabricating row 0 `totem_of_undying` x2 then row 1 `emerald` x16, with
  every earlier output asserted unchanged. Three output stacks (iron_ingot x32, poppy x24,
  breeze_rod x16) are parked in the player inventory first (the 4x4 grid is full and the two
  totems occupy one slot each at the item's max stack of 1); the inventory is cleared before
  that so `select hostilenetworks:prediction` still reaches the hotbar - the mooshroom
  phase's measured trap. The PASS summary line also gained the evoker clause.
- `horizon-mod.toml`: 0.2.20 -> 0.2.21. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then GREEN and one summary-text re-run):
- RED run **49981031882** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core
  85%): fmt EXIT:0, baseline **48 passed**, the designed failure
  `the_evoker_model_carries_upstreams_table ... FAILED` (`evoker is carried`,
  runtime.rs:1428:54), unit **EXIT:101**. Its e2e leg still ended EXIT:0 on the 0.2.20
  phases - the evoker e2e phase did not exist in that commit; red-first was the unit test.
- GREEN run **49986370987** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core
  95%): conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit **49 passed** EXIT:0,
  e2e PASS + EXIT:0.
- Final run **49994106959** (GitHub; `ROUTE_DECISION backend=github kind=full`): the PASS
  summary line had not yet named the evoker phase (text only, no logic change), so after
  completing it the branch was re-prepared and the full pipeline re-run: conclusion
  **success**, fmt EXIT:0, clippy EXIT:0, unit **49 passed** EXIT:0, e2e PASS + EXIT:0.

In-game evoker leg (mirrored `run-49994106959/e2e-human.log`):
`== an evoker model runs the same loop twice (gap 3 subset, 0.2.21) ==`;
`evoker model set: Simulation Chamber: 822050 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:evoker, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x27]`;
`after the evoker run 0: Simulation Chamber: 577314 FE, …` and `after the evoker run 1:
Simulation Chamber: 332578 FE, …` - exactly 244736 FE less each run (239 x 1024);
`putevoker0: Put hostilenetworks:prediction x1 in slot 0` / `putevoker1: Put
hostilenetworks:prediction x1 in slot 0`; `after fabricating evoker row 0: Loot
Fabricator: 534592 FE, runtime 0, selection -1, fail model, slots [minecraft:beef x32,
minecraft:bone x24, …, minecraft:totem_of_undying x1, minecraft:totem_of_undying x1]` and
after row 1 the same list with `… minecraft:totem_of_undying x1, minecraft:totem_of_undying
x1, minecraft:emerald x16` (every earlier output unchanged, both predictions consumed).
SELFTEST leg: `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 0ea75a3848e25503143302fad4475a5d68c3e99eb3b9eb7227b437a73e7cefb1, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-49994106959` artifact (89,392 B,
mirrored to `../_shared/evidence/hostilenetworks/shots-49994106959/`): the chamber's own
screen rendered - the default panel, the four slot boxes with their items and the drawn
FE/progress/mode/model text lines - matching the parsed `menu slots: 4` assertion of the
same leg. Read-open by the agent, then deleted locally; the manifest and this hash line
are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice with bare `cargo horizon-mod build`, byte-identical (same sha256 both
runs), deployed to the port root: **67,931 B**, sha256
`bc3c78262a6409c73588459ae87685859f1f9378db38c3776491e26acbbd3921`, version-inside 0.2.21
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0, `fits --build 7ec3f5b` answers
`7ec3f5b  made for`. Receipt: `RECEIPT.md`.

Coverage delta: gap-3 family row "other models" - evoker tested (unit table test + e2e
phase 27 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem and iron_golem;
the other 40 entity and 10 block models remain not ported. Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the bat's reliquary condition is a dependency exclusion, not a defect).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.21 (2026-12-17)

> **0.2.21 - the evoker model.** Gains a nineteenth data model,
> hostilenetworks:evoker (sim cost 1024 FE/t, Prediction Matrix input, overworld
> prediction base drop; two fabricator rows totem_of_undying x2 and emerald x16 - no
> optional rows upstream). 49 unit tests; in game a self-aware evoker model ran inference
> twice (FE fell by exactly 239 x 1024 = 244736 each run) and its predictions fabricated
> totem_of_undying x2 (row 0, two 1-stacks) and emerald x16 (row 1) while the eighteen
> earlier model outputs stayed unchanged, beside every earlier leg, with the inverted
> SELFTEST leg failing as required. Still not ported: kill-driven model data, attunement
> (still blocked(no-player-handle-on-entity-interact) at this pin), the other 40 entity and
> 10 block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 40 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**vindicator** (jar `data/hostilenetworks/data_models/vindicator.json`: no
`neoforge:conditions`, `variants: []`, `sim_cost` 512, Prediction Matrix input,
`overworld_prediction` base drop x1, two non-optional fabricator rows
`minecraft:emerald` x8 and `minecraft:iron_axe` x1; re-derive all values from the jar at
the gate, do not copy blindly - the variant/base-drop skips recorded above still stand).
Tier fit: `machines` - one built-in table row in `runtime.rs` (`MODELS`), no new content,
the same chamber/fabricator assertions (sim_cost 512, so FE falls by 239 x 512 = 122368
per run). In-game assertion: a self-aware vindicator model (`modelset ... 1254
hostilenetworks:vindicator`, readout exact including `model hostilenetworks:vindicator,
tier self_aware, data 1254`) runs inference twice (FE -239x512 exactly each), its
predictions fabricate row 0 `minecraft:emerald` x8 and row 1 `minecraft:iron_axe` x1
while the evoker and every earlier headline output stay unchanged (two output stacks move
to the inventory first: the 4x4 grid is full), and SELFTEST inversion still exits 1
naming the observed slots.

## Slice - vindicator model row (0.2.22, 2026-12-17)

Gap 3 continues (the "other 40 entity and 10 block models" line): the twentieth model,
`hostilenetworks:vindicator`. Carried: `sim_cost` 512, Prediction Matrix input,
`overworld_prediction` base drop x1, and two non-optional fabricator rows
`minecraft:emerald` x8 and `minecraft:iron_axe` x1. No optional row upstream and
`variants` is empty, so the two rows are the whole model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/vindicator.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:vindicator`, L3 `variants: []`, no `neoforge:conditions`, L6
`sim_cost` 512, L7-9 input `hostilenetworks:prediction_matrix`, L10-12 base drop
`hostilenetworks:overworld_prediction` (x1), L14-23 `minecraft:emerald` x8 and
`minecraft:iron_axe` x1. No `optional` row and no variant, so nothing is excluded.

Gate evidence `../_shared/evidence/hostilenetworks-vindicator/gate.log`: notes-tail goal
quoted, jar JSON lines 1-24, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), manifest 0.2.21 at
the gate, delivered package 67,931 B sha256 `bc3c7826…3921`, registry PR #2620 `OPEN`
`mergedAt: null` (`Update hostilenetworks 0.2.21`, branch `submit/hostilenetworks-0.2.14`),
main entry head 0.2.13 (`672b1a8b…8912`), and 0.2.22 unused.

What changed:
- `src/runtime.rs`: the `VINDICATOR` const and its `MODELS` entry, plus the table test
  `the_vindicator_model_carries_upstreams_table` (name "Vindicator", sim_cost 512, matrix
  input, overworld base drop, exactly two fab rows emerald x8 / iron_axe x1 and no third).
- `tools/e2e.sh`: phase 28 - a self-aware vindicator model (1254 data) runs inference twice,
  each run asserted at exactly -239 x 512 FE, each prediction carried with the held-stack
  discipline and fabricating row 0 `emerald` x8 then row 1 `iron_axe` x1, with every earlier
  output asserted unchanged. The totem and emerald stacks are parked in the player inventory
  first (the 4x4 grid is full after the evoker rows), and the inventory is cleared before
  that so `select hostilenetworks:prediction` still reaches the hotbar - the mooshroom
  phase's measured trap. The PASS summary line also gained the vindicator clause.
- `horizon-mod.toml`: 0.2.21 -> 0.2.22. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **49999072721** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core
  96%): fmt EXIT:0, baseline **49 passed**, the designed failure
  `the_vindicator_model_carries_upstreams_table ... FAILED` (`vindicator is carried`,
  runtime.rs:1459:62), unit **EXIT:101**. Its e2e leg still ended EXIT:0 on the 0.2.21
  phases - the vindicator e2e phase did not exist in that commit; red-first was the unit
  test.
- GREEN run **50003983692** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core
  93%): conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit **50 passed** EXIT:0,
  e2e PASS + EXIT:0.
- The dispatch was briefly held by a secondary GitHub API rate limit (the shared token
  serves the whole wave); the branch push had already triggered the run, and the run was
  adopted once the API recovered (403 is an observation delay, never a run failure).

In-game vindicator leg (mirrored `run-50003983692/e2e-human.log`):
`== a vindicator model runs the same loop twice (gap 3 subset, 0.2.22) ==`;
`vindicator model set: Simulation Chamber: 332578 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:vindicator, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x29]`;
`after the vindicator run 0: Simulation Chamber: 210210 FE, …` and `after the vindicator
run 1: Simulation Chamber: 87842 FE, …` - exactly 122368 FE less each run (239 x 512);
`putvindicator0: Put hostilenetworks:prediction x1 in slot 0` / `putvindicator1: Put
hostilenetworks:prediction x1 in slot 0`; `after fabricating vindicator row 0: Loot
Fabricator: 505664 FE, runtime 0, selection -1, fail model, slots [minecraft:beef x32,
minecraft:bone x24, minecraft:gunpowder x32, minecraft:string x32, minecraft:rotten_flesh
x64, minecraft:copper_ingot x8, minecraft:phantom_membrane x8, minecraft:slime_ball x32,
minecraft:slime_block x3, minecraft:leather x24, minecraft:red_mushroom x16,
minecraft:ink_sac x32, minecraft:porkchop x32, minecraft:emerald x8,
minecraft:totem_of_undying x1]` and after row 1 the same list with `… minecraft:emerald
x8, minecraft:totem_of_undying x1, minecraft:iron_axe x1` (every earlier output unchanged,
both predictions consumed). SELFTEST leg: `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 e1107b909909d8d6b8768797745b733370699f463fa2e15e1babcbf8653376fd, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-50003983692` artifact (90,081 B,
mirrored to `../_shared/evidence/hostilenetworks/shots-50003983692/`): the chamber's own
screen rendered - the default panel, the four slot boxes with their items and the drawn
FE/progress/mode/model text lines - matching the parsed `menu slots: 4` assertion of the
same leg. Read-open by the agent, then deleted locally (the verdict is
`shots-verdict.txt` beside the retained manifest).

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice with bare `cargo horizon-mod build`, byte-identical (`CMP:identical`),
deployed to the port root: **68,086 B**, sha256
`1bf78192d38d6ec3800702aab2e31881a7cd9539e8a2e4040272fe58db5eb051`, version-inside 0.2.22
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0, `fits --build 7ec3f5b` answers
`7ec3f5b  made for`. Receipt: `RECEIPT.md`.

Coverage delta: gap-3 family row "other models" - vindicator tested (unit table test + e2e
phase 28 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem and
evoker; the other 39 entity and 10 block models remain not ported. Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.22 (2026-12-17)

> **0.2.22 - the vindicator model.** Gains a twentieth data model,
> hostilenetworks:vindicator (sim cost 512 FE/t, Prediction Matrix input, overworld
> prediction base drop; two fabricator rows emerald x8 and iron_axe x1 - no optional rows
> upstream). 50 unit tests; in game a self-aware vindicator model ran inference twice (FE
> fell by exactly 239 x 512 = 122368 each run) and its predictions fabricated emerald x8
> (row 0) and iron_axe x1 (row 1) while the nineteen earlier model outputs stayed
> unchanged, beside every earlier leg, with the inverted SELFTEST leg failing as required.
> Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 39 entity and 10
> block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 39 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**polar_bear** (jar `data/hostilenetworks/data_models/polar_bear.json`: no
`neoforge:conditions`, `variants: []`, `sim_cost` 64, Prediction Matrix input,
`overworld_prediction` base drop x1, fabricator rows `minecraft:cod` x32, the optional
`potionsmaster:gallbladder` x16 (excluded - Potions Master is not ported) and
`minecraft:salmon` x8; re-derive all values from the jar at the gate, do not copy
blindly - the variant/base-drop skips recorded above still stand, and `wither_skeleton`
is skipped for now because its base drop is `nether_prediction`, which the port does not
carry). Tier fit: `machines` - one built-in table row in `runtime.rs` (`MODELS`), no new
content, the same chamber/fabricator assertions (sim_cost 64, so FE falls by
239 x 64 = 15296 per run). In-game assertion: a self-aware polar_bear model
(`modelset ... 1254 hostilenetworks:polar_bear`, readout exact including `model
hostilenetworks:polar_bear, tier self_aware, data 1254`) runs inference twice (FE -239x64
exactly each), its predictions fabricate row 0 `minecraft:cod` x32 and row 1
`minecraft:salmon` x8 while the vindicator and every earlier headline output stay
unchanged (two output stacks move to the inventory first: the 4x4 grid is full), and
SELFTEST inversion still exits 1 naming the observed slots.

## Slice - polar_bear model row (0.2.23, 2026-12-17)

Gap 3 continues (the "other 39 entity and 10 block models" line): the twenty-first model,
`hostilenetworks:polar_bear`. Carried: `sim_cost` 64, Prediction Matrix input,
`overworld_prediction` base drop x1, two non-optional fabricator rows `minecraft:cod` x32
and `minecraft:salmon` x8. The optional `potionsmaster:gallbladder` x16 row is left out
(Potions Master is not ported), as with the zombie; `variants` is empty upstream, so the
two carried rows are the whole model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/polar_bear.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:polar_bear`, L3 `variants: []`, L6 `sim_cost` 64, L7-9 input
`hostilenetworks:prediction_matrix`, L10-13 base drop `hostilenetworks:overworld_prediction`
x1, L15-29 `minecraft:cod` x32, `potionsmaster:gallbladder` x16 optional and
`minecraft:salmon` x8. No `neoforge:conditions`; one optional row excluded, so the carried
rows are row 0 cod x32 and row 1 salmon x8.

Gate evidence `../_shared/evidence/hostilenetworks-polar_bear/gate.log`: notes-tail goal
quoted, jar JSON lines 1-29, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), manifest 0.2.22 at the
gate, delivered package 68,086 B sha256 `1bf78192…b051`, registry PR #2620 `OPEN`
`mergedAt: null` (`Update hostilenetworks 0.2.22`, branch `submit/hostilenetworks-0.2.14`),
main entry head 0.2.13 (`672b1a8b…8912`), and 0.2.23 unused.

What changed:
- `src/runtime.rs`: the `POLAR_BEAR` const and its `MODELS` entry, plus the table test
  `the_polar_bear_model_carries_upstreams_table` (name "Polar Bear", sim_cost 64, matrix
  input, overworld base drop, exactly two fab rows cod x32 / salmon x8 and no third).
- `tools/e2e.sh`: phase 29 - a self-aware polar_bear model (1254 data) runs inference twice,
  each run asserted at exactly -239 x 64 FE, each prediction carried with the held-stack
  discipline and fabricating row 0 `cod` x32 then row 1 `salmon` x8, with every earlier
  output asserted unchanged. The emerald and iron_axe stacks are parked in the player
  inventory first (the 4x4 grid is full after the vindicator rows), and the inventory is
  cleared before that so `select hostilenetworks:prediction` still reaches the hotbar - the
  mooshroom phase's measured trap. The PASS summary line also gained the polar_bear clause.
- `horizon-mod.toml`: 0.2.22 -> 0.2.23. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50014580408** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core
  92%): fmt EXIT:0, baseline **50 passed**, the designed failure
  `the_polar_bear_model_carries_upstreams_table ... FAILED` (`polar_bear is carried`,
  runtime.rs:1493:62), unit **EXIT:101**. Its e2e leg still ended EXIT:0 on the 0.2.22
  phases - the polar_bear e2e phase did not exist in that commit; red-first was the unit
  test.
- GREEN run **50025614777** (GitHub; `ROUTE_DECISION backend=github kind=full`, GH core
  90%): conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit **51 passed** EXIT:0,
  e2e PASS + EXIT:0.

In-game polar_bear leg (mirrored `run-50025614777/e2e-human.log`):
`== a polar_bear model runs the same loop twice (gap 3 subset, 0.2.23) ==`;
`polar_bear model set: Simulation Chamber: 87842 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:polar_bear, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x31]`;
`after the polar_bear run 0: Simulation Chamber: 72546 FE, …` and `after the polar_bear
run 1: Simulation Chamber: 57250 FE, …` - exactly 15296 FE less each run (239 x 64);
`putpolar0: Put hostilenetworks:prediction x1 in slot 0` / `putpolar1: Put
hostilenetworks:prediction x1 in slot 0`; `after fabricating polar_bear row 0: Loot
Fabricator: 474944 FE, runtime 0, selection -1, fail model, slots [minecraft:beef x32,
minecraft:bone x24, minecraft:gunpowder x32, minecraft:string x32, minecraft:rotten_flesh
x64, minecraft:copper_ingot x8, minecraft:phantom_membrane x8, minecraft:slime_ball x32,
minecraft:slime_block x3, minecraft:leather x24, minecraft:red_mushroom x16,
minecraft:ink_sac x32, minecraft:porkchop x32, minecraft:cod x32,
minecraft:totem_of_undying x1]` and after row 1 the same list with `… minecraft:cod x32,
minecraft:totem_of_undying x1, minecraft:salmon x8` (every earlier output unchanged, both
predictions consumed). SELFTEST leg: `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 13151ed92758b898da02247b3d7109d5df31960b3e82f348fb597a81410d25de, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-50025614777` artifact (98,259 B,
mirrored to `../_shared/evidence/hostilenetworks/shots-50025614777/`): the chamber's own
screen rendered - the default panel, the four slot boxes with their items and the drawn
FE/progress/mode/model text lines - matching the parsed `menu slots: 4` assertion of the
same leg. Read-open by the agent, then deleted locally; the manifest and this hash line
are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice with bare `cargo horizon-mod build`, byte-identical (`CMP:identical`),
deployed to the port root: **68,288 B**, sha256
`8d38a4f93cfd5f16cd28df6199ad888fb76c88181b989c4a0770a2f6da2c9d24`, version-inside 0.2.23
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0, `fits --build 7ec3f5b` answers
`7ec3f5b  made for`. Receipt: `RECEIPT.md`. (The first pair of builds was made before the
README test-count edit and was rebuilt from the final tree - `verify-sdk-package` refuses a
package that differs from the tree; the deployed bytes are the final pair.)

Coverage delta: gap-3 family row "other models" - polar_bear tested (unit table test + e2e
phase 29 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem,
evoker and vindicator; the other 38 entity and 10 block models remain not ported. Gap 1
stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the optional potionsmaster row is a dependency exclusion, not a defect).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.23 (2026-12-17)

> **0.2.23 - the polar_bear model.** Gains a twenty-first data model,
> hostilenetworks:polar_bear (sim cost 64 FE/t, Prediction Matrix input, overworld
> prediction base drop; two fabricator rows cod x32 and salmon x8 - the optional
> potionsmaster row is left out, as with the zombie). 51 unit tests; in game a self-aware
> polar_bear model ran inference twice (FE fell by exactly 239 x 64 = 15296 each run) and
> its predictions fabricated cod x32 (row 0) and salmon x8 (row 1) while the twenty
> earlier model outputs stayed unchanged, beside every earlier leg, with the inverted
> SELFTEST leg failing as required. Still not ported: kill-driven model data, attunement
> (still blocked(no-player-handle-on-entity-interact) at this pin), the other 38 entity
> and 10 block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 38 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**guardian** (jar `data/hostilenetworks/data_models/guardian.json`: `variants: []`,
`sim_cost` 256, Prediction Matrix input, `overworld_prediction` base drop, fabricator
rows `minecraft:cod` x24 and `minecraft:prismarine_crystals` x16 non-optional, the
optional `reliquary:guardian_spike` x2 excluded - Reliquary is not ported; re-derive all
values from the jar at the gate, do not copy blindly - the variant/base-drop skips
recorded above still stand). Tier fit: `machines` - one built-in table row in
`runtime.rs` (`MODELS`), no new content, the same chamber/fabricator assertions
(sim_cost 256, so FE falls by 239 x 256 = 61184 per run). In-game assertion: a
self-aware guardian model (`modelset ... 1254 hostilenetworks:guardian`, readout exact
including `model hostilenetworks:guardian, tier self_aware, data 1254`) runs inference
twice (FE -239x256 exactly each), its predictions fabricate row 0 `minecraft:cod` x24
and row 1 `minecraft:prismarine_crystals` x16 while the polar_bear and every earlier
headline output stay unchanged (the polar_bear cod x32 stack must be parked in the
inventory first - guardian row 0 is cod and would otherwise merge - and the 4x4 grid is
full), and SELFTEST inversion still exits 1 naming the observed slots.

## Slice - guardian model row (0.2.24, 2026-12-17)

Gap 3 continues (the "other 38 entity and 10 block models" line): the twenty-second model,
`hostilenetworks:guardian`. Carried: `sim_cost` 256, Prediction Matrix input,
`overworld_prediction` base drop x1, two non-optional fabricator rows `minecraft:cod` x24 and
`minecraft:prismarine_crystals` x16. The optional `reliquary:guardian_spike` x2 row is left out
(Reliquary is not ported), as with the zombie; `variants` is empty upstream, so the two carried
rows are the whole model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/guardian.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:guardian`, L3 `variants: []`, L6 `sim_cost` 256, L7-9 input
`hostilenetworks:prediction_matrix`, L10-12 base drop `hostilenetworks:overworld_prediction`
(no count field = x1), L16-17 `minecraft:cod` x24, L20-21 `minecraft:prismarine_crystals` x16,
L24-26 `reliquary:guardian_spike` x2 optional. No `neoforge:conditions`; one optional row
excluded, so the carried rows are row 0 cod x24 and row 1 prismarine_crystals x16.

Gate evidence `../_shared/evidence/hostilenetworks-guardian/gate.log`: notes-tail goal
quoted, jar JSON lines 1-29, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), `precheck` exit 3
(continuation verdict: "continue it, do not scaffold anew"), manifest 0.2.23 at the gate,
delivered package 68,288 B sha256 `8d38a4f9…9d24`, registry PR #2620 `OPEN` `mergedAt: null`
(`Update hostilenetworks 0.2.23`, branch `submit/hostilenetworks-0.2.14`), main entry head
0.2.13 (`672b1a8b…8912`), and 0.2.24 unused. No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `GUARDIAN` const and its `MODELS` entry, plus the table test
  `the_guardian_model_carries_upstreams_table` (name "Guardian", sim_cost 256, matrix input,
  overworld base drop, exactly two fab rows cod x24 / prismarine_crystals x16 and no third).
- `tools/e2e.sh`: phase 30 - a self-aware guardian model (1254 data) runs inference twice,
  each run asserted at exactly -239 x 256 FE, each prediction carried with the held-stack
  discipline and fabricating row 0 `cod` x24 then row 1 `prismarine_crystals` x16, with every
  earlier output asserted unchanged. The polar_bear cod x32 and salmon x8 stacks are parked in
  the player inventory first (guardian row 0 is cod and would otherwise merge; the 4x4 grid is
  full). The polar_bear phase left the chamber at 57,250 FE - less than one guardian run
  (61,184) - so the phase first charges the chamber to 2,000,000, drains the in-flight cycle
  (runtime 17 was remaining, not elapsed) and takes its prediction; the two asserted runs then
  start from a clean slot 3 and an exact readout. The PASS summary line also gained the guardian
  clause.
- `horizon-mod.toml`: 0.2.23 -> 0.2.24. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50044620455** (GitHub workflow on a Sengi runner; `ROUTE_DECISION backend=sengi`):
  fmt EXIT:0, **52 tests**, the designed failure
  `the_guardian_model_carries_upstreams_table ... FAILED` (`guardian is carried`),
  `test result: FAILED. 51 passed; 1 failed`, unit **EXIT:101**. Its e2e leg still ended
  EXIT:0 on the 0.2.23 phases (the guardian e2e phase did not exist in that commit; red-first
  was the unit test).
- GREEN run **50075941192** (`ROUTE_DECISION backend=sengi kind=full
  runner_label=sengi-basic-4-ubuntu-2404`, route said sengi with 21+ active GitHub-hosted
  jobs): conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit **52 passed** EXIT:0,
  e2e PASS + EXIT:0, SELFTEST FAIL + EXIT:1.
- Attempts on the way, recorded not hidden: **50038880599** failed at `cargo fmt --check`
  (one over-long assert line in the new test; fixed, unit never ran); **50056140407** failed
  in game because the chamber was 57,250 FE short of a guardian run (fixed by the
  charge-and-drain start); **50071799081** failed on a base-drop off-by-one (the drained
  cycle had already banked its base drop at start; the assertion was corrected to 34+row);
  **50067220290** was cancelled by the orchestrator after BuildPulse was asked for the
  unconfigured `bp-ubuntu-24-x64-4x` label.

In-game guardian leg (mirrored `run-50075941192/e2e-human.log`):
`== a guardian model runs the same loop twice (gap 3 subset, 0.2.24) ==`;
`guardian start after the drained cycle: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model hostilenetworks:polar_bear, tier self_aware, data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x33]`;
`guardian model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model hostilenetworks:guardian, tier self_aware, data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x33]`;
`after the guardian run 0: Simulation Chamber: 1938816 FE, runtime 0, predictions 1, mode inference, fail input, model hostilenetworks:guardian, tier self_aware, data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x34, hostilenetworks:prediction x1]`
and `after the guardian run 1: Simulation Chamber: 1877632 FE, …` - exactly 61,184 FE less
each run (239 x 256); `putguardian0: Put hostilenetworks:prediction x1 in slot 0` /
`putguardian1: Put hostilenetworks:prediction x1 in slot 0`;
`after fabricating guardian row 0: Loot Fabricator: 445248 FE, runtime 0, selection -1, fail model, slots [minecraft:beef x32, minecraft:bone x24, minecraft:gunpowder x32, minecraft:string x32, minecraft:rotten_flesh x64, minecraft:copper_ingot x8, minecraft:phantom_membrane x8, minecraft:slime_ball x32, minecraft:slime_block x3, minecraft:leather x24, minecraft:red_mushroom x16, minecraft:ink_sac x32, minecraft:porkchop x32, minecraft:cod x24, minecraft:totem_of_undying x1]`
and after row 1 the same list with `… minecraft:cod x24, minecraft:totem_of_undying x1, minecraft:prismarine_crystals x16]` (every earlier output unchanged, both predictions
consumed). SELFTEST leg: `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 590defb6a0e9d501437ccb57800edbd76508b6f9bf41a8855679be4db8c2606f, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-50075941192` artifact (97,653 B,
mirrored to `../_shared/evidence/hostilenetworks/shots-50075941192/`): the chamber's own
screen rendered - the default panel, the four slot boxes and the drawn
FE/progress/mode/model text lines - matching the parsed `menu slots: 4` assertion of the
same leg. Read-open by the agent, then deleted locally; the manifest and this hash line
are the text record. Superseded attempt frames were deleted by hash (same screen, same
package version): 793de596… (50038880599), b3cc45b9… (50044620455), b8cac2d1…
(50056140407), d72435c5… (50071799081).

CI: backend=sengi (ROUTE_DECISION backend=sengi kind=full runner_label=sengi-basic-4-ubuntu-2404); first tried buildpulse -> failed: run 50067220290 cancelled, 4x runner label not configured; fallback sengi; cloudflare ineligible (cannot run cargo/Minecraft e2e)

Package: built twice by the hosted workflow (GitHub Actions on the Sengi runner),
byte-identical (`BUILD_CMP=identical`), and deployed by `gh-slice.sh mirror` to the port
root: **68,424 B**, sha256
`d6470dc8273c6d582dee4b31c2e173e5b7bcb9f7e25e17716762ba334f643d4a`, version-inside 0.2.24
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` is kept at the author repository's bytes: the
hosted package embeds the branch README, and `verify-sdk-package` refuses a tree that differs
from it, so a README count update was reverted; this section, `CONTENT.md` and `RECEIPT.md`
carry the accurate counts until the next publish refreshes the repo README.

Coverage delta: gap-3 family row "other models" - guardian tested (unit table test + e2e
phase 30 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem,
evoker, vindicator and polar_bear; the other 37 entity and 10 block models remain not
ported. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the optional reliquary row is a dependency exclusion, not a defect).

Skills: superpowers/using-superpowers,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.24 (2026-12-17)

> **0.2.24 - the guardian model.** Gains a twenty-second data model,
> hostilenetworks:guardian (sim cost 256 FE/t, Prediction Matrix input, overworld
> prediction base drop; two fabricator rows cod x24 and prismarine_crystals x16 -
> the optional reliquary row is left out, as with the zombie). 52 unit tests; in game
> a self-aware guardian model ran inference twice (FE fell by exactly 239 x 256 =
> 61184 each run) and its predictions fabricated cod x24 (row 0) and
> prismarine_crystals x16 (row 1) while the twenty-one earlier model outputs stayed
> unchanged, beside every earlier leg, with the inverted SELFTEST leg failing as
> required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 37 entity
> and 10 block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 37 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**elder_guardian** (jar `data/hostilenetworks/data_models/elder_guardian.json`:
`variants: []`, no `neoforge:conditions`, `sim_cost` 1024, Prediction Matrix input,
`overworld_prediction` base drop, seven non-optional fabricator rows - cod x16,
salmon x2, pufferfish x2, tropical_fish x2, prismarine_crystals x8, prismarine_shard x24,
wet_sponge x32; re-derive all values from the jar at the gate, do not copy blindly - the
variant/base-drop skips recorded above still stand). Tier fit: `machines` - one built-in
table row in `runtime.rs` (`MODELS`), no new content, the same chamber/fabricator
assertions (sim_cost 1024, so FE falls by 239 x 1024 = 244736 per run), and the chamber
needs the charge-and-drain start this slice introduced whenever the previous row left it
under one run's cost. In-game assertion: a self-aware elder_guardian model
(`modelset ... 1254 hostilenetworks:elder_guardian`, readout exact including `model
hostilenetworks:elder_guardian, tier self_aware, data 1254`) runs inference twice
(FE -239x1024 exactly each), its predictions fabricate the seven rows while the guardian
and every earlier headline output stays unchanged (seven output stacks move to the
inventory first: the 4x4 grid is full; park any row that would merge with an existing
stack, as this slice did for cod), and SELFTEST inversion still exits 1 naming the
observed slots.

## Slice - elder_guardian model row (0.2.25, 2026-12-17)

Gap 3 continues (the "other 37 entity and 10 block models" line): the twenty-third model,
`hostilenetworks:elder_guardian`. Carried: `sim_cost` 1024, Prediction Matrix input,
`overworld_prediction` base drop x1, seven non-optional fabricator rows - `minecraft:cod` x16,
`minecraft:salmon` x2, `minecraft:pufferfish` x2, `minecraft:tropical_fish` x2,
`minecraft:prismarine_crystals` x8, `minecraft:prismarine_shard` x24, `minecraft:wet_sponge` x32.
`variants` is empty upstream and there is no optional row, so the seven carried rows are the
whole model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/elder_guardian.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:elder_guardian`, L3 `variants: []`, L9 `sim_cost` 1024, L10-12 input
`hostilenetworks:prediction_matrix`, L13-15 base drop `hostilenetworks:overworld_prediction`
(no count field = x1), L17-46 `fabricator_drops` - L18-21 cod x16, L22-25 salmon x2,
L26-29 pufferfish x2, L30-33 tropical_fish x2, L34-37 prismarine_crystals x8,
L38-41 prismarine_shard x24, L42-45 wet_sponge x32 - and L47-52 `data_gained`. No
`neoforge:conditions`, no `optional` row.

Gate evidence `../_shared/evidence/hostilenetworks-elder_guardian/gate.log`: notes-tail goal
quoted, jar JSON lines 1-53, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), `precheck` exit 3
(continuation verdict: "continue it, do not scaffold anew"), manifest 0.2.24 at the gate,
delivered package 68,424 B sha256 `d6470dc8…d4a`, registry PR #2620 `OPEN` `mergedAt: null`
(`Update hostilenetworks 0.2.24`, branch `submit/hostilenetworks-0.2.14`, head `435412fa`),
main entry head 0.2.13 (`672b1a8b…8912`), 0.2.25 unused, and route `ROUTE_BACKEND=github`
with the GH-queued rationale (active jobs over the 20-job limit at dispatch). No PR was
opened or touched.

What changed:
- `src/runtime.rs`: the `ELDER_GUARDIAN` const and its `MODELS` entry, plus the table test
  `the_elder_guardian_model_carries_upstreams_table` (name "Elder Guardian", sim_cost 1024,
  matrix input, overworld base drop, exactly seven fab rows cod x16 / salmon x2 / pufferfish x2
  / tropical_fish x2 / prismarine_crystals x8 / prismarine_shard x24 / wet_sponge x32 and no
  eighth).
- `tools/e2e.sh`: phase 31 - a self-aware elder_guardian model (1254 data) runs inference seven
  times, each run asserted at exactly -239 x 1024 FE, each prediction carried with the held-stack
  discipline and fabricating rows 0-6 in order, with every earlier output asserted unchanged.
  Seven output stacks (guardian cod x24, guardian prismarine_crystals x16, beef, bone, gunpowder,
  string, rotten_flesh) are parked in the player inventory first: the 4x4 grid is full and the
  seven new rows need seven slots, and cod/prismarine_crystals would otherwise merge into the
  guardian stacks. The phase opens with a charge-and-drain start (charge to 2,000,000, finish any
  in-flight cycle, take its prediction only if present); the base-drop count is captured before
  the runs so each run's `+1` is asserted relative to it. The phase header label kept the
  guardian wording "runs the same loop twice" while seven runs follow (numbered 0-6 in the log);
  the PASS summary line says seven. The PASS summary line also gained the elder_guardian clause.
- `horizon-mod.toml`: 0.2.24 -> 0.2.25. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50087876206** (GitHub workflow on a Sengi runner; `ROUTE_DECISION backend=sengi`):
  fmt EXIT:0, **52 tests**, the designed failure
  `the_elder_guardian_model_carries_upstreams_table ... FAILED` (`elder_guardian is carried`),
  `test result: FAILED. 52 passed; 1 failed`, unit **EXIT:101**. Its e2e leg still ended
  EXIT:0 on the 0.2.24 phases (the elder_guardian e2e phase did not exist in that commit;
  red-first was the unit test), SELFTEST EXIT:1.
- GREEN run **50107384967** (`ROUTE_DECISION backend=github kind=full`, runner
  `ubuntu-24.04`): conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit **53 passed**
  EXIT:0, e2e PASS + EXIT:0, SELFTEST FAIL + EXIT:1.
- Attempts on the way, recorded not hidden: **50095637727** failed at `cargo fmt --check` (the
  23-entry `MODELS` list needed one entry per line; fixed; its e2e job was green including the
  elder_guardian phase); **50101337805** failed in the pre-existing survival loot differential
  (`FAIL: the vanilla stone differential dropped nothing: 0 -> 0`) although its ladder, package
  (68,680 B `d84ffc92…`) and the full elder_guardian e2e phase passed; a plain re-dispatch
  reattached to that completed push run, so the retry was a manual `gh workflow run
  test-pipeline.yml --ref test/github-actions-hostilenetworks -f runner_label=ubuntu-24.04`
  (the documented manual fallback), producing 50107384967.

In-game elder_guardian leg (mirrored `run-50107384967/e2e-human.log`):
`== an elder_guardian model runs the same loop twice (gap 3 subset, 0.2.25) ==`,
`elder_guardian model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model hostilenetworks:elder_guardian, tier self_aware, data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x35]`,
and the seven runs drain exactly 244,736 FE each:
2,000,000 -> 1,755,264 -> 1,510,528 -> 1,265,792 -> 1,021,056 -> 776,320 -> 531,584 -> 286,848.
The fabricator ends
`Loot Fabricator: 320832 FE, runtime 0, selection -1, fail model, slots [minecraft:cod x16, minecraft:salmon x2, minecraft:pufferfish x2, minecraft:tropical_fish x2, minecraft:prismarine_crystals x8, minecraft:copper_ingot x8, minecraft:phantom_membrane x8, minecraft:slime_ball x32, minecraft:slime_block x3, minecraft:leather x24, minecraft:red_mushroom x16, minecraft:ink_sac x32, minecraft:porkchop x32, minecraft:prismarine_shard x24, minecraft:totem_of_undying x1, minecraft:wet_sponge x32]`.
SELFTEST leg: `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 bbbda4e10bcf498a8c7f10d5ce7a2f1ad9d6de2702c2be220c88d32259b7bff4, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-50107384967` artifact (98,576 B,
mirrored to `../_shared/evidence/hostilenetworks/shots-50107384967/`): the chamber's own
screen rendered - the default panel, the four slot boxes and the drawn FE/progress/mode/model
text lines - matching the parsed `menu slots: 4` assertion of the same leg. Read-open by the
agent, then deleted locally; the manifest and this hash line are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **68,680 B**, sha256
`d84ffc9212197b792e5bdfb54749bde6664b523e5806e9b9a11b456321485cfd`, version-inside 0.2.25
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17). `README.md` is kept at the author repository's bytes: the hosted
package embeds the branch README and `verify-sdk-package` refuses a tree that differs from it,
so this section, `CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - elder_guardian tested (unit table test + e2e
phase 31 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow, squid,
pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem, evoker,
vindicator, polar_bear and guardian; the other 36 entity and 10 block models remain not
ported. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in this
row.

Skills: superpowers/using-superpowers,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.25 (2026-12-17)

> **0.2.25 - the elder_guardian model.** Gains a twenty-third data model,
> hostilenetworks:elder_guardian (sim cost 1024 FE/t, Prediction Matrix input, overworld
> prediction base drop; seven fabricator rows - cod x16, salmon x2, pufferfish x2,
> tropical_fish x2, prismarine_crystals x8, prismarine_shard x24, wet_sponge x32). 53 unit
> tests; in game a self-aware elder_guardian model ran inference seven times (FE fell by
> exactly 239 x 1024 = 244736 each run) and its predictions fabricated all seven rows while
> the guardian and every earlier model output stayed unchanged, beside every earlier leg,
> with the inverted SELFTEST leg failing as required. Still not ported: kill-driven model
> data, attunement (still blocked(no-player-handle-on-entity-interact) at this pin), the
> other 36 entity and 10 block models, the Deep Learner, the Data Center, Queue and
> redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 36 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**rabbit** (jar `data/hostilenetworks/data_models/rabbit.json`: `variants:
[twilightforest:dwarf_rabbit]` - not carried, attunement stays blocked, so only the main
`minecraft:rabbit` row is modelled; `sim_cost` 64, Prediction Matrix input,
`overworld_prediction` base drop x1, three non-optional fabricator rows rabbit_hide x32,
rabbit x32, rabbit_foot x8; re-derive all values from the jar at the gate, do not copy
blindly). Tier fit: `machines` - one built-in table row in `runtime.rs` (`MODELS`), no new
content, the same chamber/fabricator assertions (sim_cost 64, so FE falls by 239 x 64 =
15296 per run). In-game assertion: a self-aware rabbit model
(`modelset ... 1254 hostilenetworks:rabbit`) runs inference three times (FE -239x64 exactly
each), its predictions fabricate the three rows while the elder_guardian and every earlier
headline output stays unchanged (three output stacks move to the inventory first: the 4x4
grid is full; park any row that would merge with an existing stack), and SELFTEST inversion
still exits 1 naming the observed slots.

## Slice - rabbit model row (0.2.26, 2026-12-17)

Gap 3 continues (the "other 36 entity and 10 block models" line): the twenty-fourth model,
`hostilenetworks:rabbit`. Carried: `sim_cost` 64, Prediction Matrix input,
`overworld_prediction` base drop x1, three non-optional fabricator rows - `minecraft:rabbit_hide`
x32, `minecraft:rabbit` x32, `minecraft:rabbit_foot` x8. The `twilightforest:dwarf_rabbit`
variant id is not carried (attunement stays blocked), so only the main `minecraft:rabbit` row
is modelled; there is no optional row.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/rabbit.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:rabbit`, L3-5 `variants: ["twilightforest:dwarf_rabbit"]`, L8 `sim_cost`
64, L9-11 input `hostilenetworks:prediction_matrix`, L12-15 base drop
`hostilenetworks:overworld_prediction` x1, L17-30 `fabricator_drops` - L18-21 rabbit_hide x32,
L22-25 rabbit x32, L26-29 rabbit_foot x8. No `neoforge:conditions`, no `optional` row, no
`data_gained`.

Gate evidence `../_shared/evidence/hostilenetworks-rabbit/gate.log`: notes-tail goal quoted,
jar JSON lines 1-31, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `precheck` exit 3 (continuation verdict:
"continue it, do not scaffold anew"), manifest 0.2.25 at the gate, delivered package 68,680 B
sha256 `d84ffc92…5cfd`, registry `main` entry head **0.2.25** (`d84ffc92…5cfd`) with **no open
hostilenetworks PR** (`gh pr list --search hostilenetworks --state open` -> `[]`), 0.2.26 unused,
and route `ROUTE_BACKEND=github` with the GH-queued rationale (active 23 >= the 20-job limit at
dispatch). No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `RABBIT` const and its `MODELS` entry, plus the table test
  `the_rabbit_model_carries_upstreams_table` (name "Rabbit", sim_cost 64, matrix input,
  overworld base drop, exactly three fab rows rabbit_hide x32 / rabbit x32 / rabbit_foot x8 and
  no fourth).
- `tools/e2e.sh`: phase 32 - a self-aware rabbit model (1254 data) runs inference three times,
  each run asserted at exactly -239 x 64 FE, each prediction carried with the held-stack
  discipline and fabricating rows 0-2 in order, with every earlier output asserted unchanged.
  Three output stacks (copper_ingot x8, phantom_membrane x8, slime_ball x32) are parked in the
  player inventory first: the 4x4 grid is full and the three new rows need three slots (none of
  the rabbit rows collides with an existing stack). The phase opens with a charge-and-drain
  start (charge to 2,000,000, finish any in-flight cycle, take its prediction only if present);
  the base-drop count is captured before the runs so each run's `+1` is asserted relative to it.
  The PASS summary line gained the rabbit clause.
- `horizon-mod.toml`: 0.2.25 -> 0.2.26. No content file changed; no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50139698948** (`ROUTE_DECISION backend=github kind=full`, runner `ubuntu-24.04`):
  fmt EXIT:0, **54 tests**, the designed failure
  `the_rabbit_model_carries_upstreams_table ... FAILED` (`rabbit is carried`),
  `test result: FAILED. 53 passed; 1 failed`, unit **EXIT:101**; its e2e job was
  skipped by the `needs: ladder` gate on the red ladder.
- GREEN run **50146815293** (`ROUTE_DECISION backend=github kind=full`, runner
  `ubuntu-24.04`): conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit **54 passed**
  EXIT:0, package x2 byte-identical, check/fits EXIT:0, e2e PASS + EXIT:0, SELFTEST FAIL +
  EXIT:1.
- Attempts on the way, recorded not hidden: **50140995305** had a green ladder (54 passed,
  package 68,850 B `e893a8b8…` deployed, check/fits 0) and a finished rabbit phase, but its
  e2e leg failed at my phase's closing inventory check
  (`FAIL: the parked minecraft:beef stack changed: want 32, got 0`): the rabbit phase's own
  `clear @s` removes the elder_guardian phase's parked stacks, and I had copied that phase's
  closing loop verbatim. Fixed by asserting the three stacks this phase parks
  (copper_ingot/phantom_membrane/slime_ball) instead; re-dispatched to 50146815293.

In-game rabbit leg (mirrored `run-50146815293/e2e-human.log`):
`== a rabbit model runs the same loop three times (gap 3 subset, 0.2.26) ==`,
`rabbit model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model hostilenetworks:rabbit, tier self_aware, data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:overworld_prediction x42]`,
and the three runs drain exactly 15,296 FE each:
2,000,000 -> 1,984,704 -> 1,969,408 -> 1,954,112.
The fabricator ends
`Loot Fabricator: 278336 FE, runtime 0, selection -1, fail model, slots [minecraft:cod x16, minecraft:salmon x2, minecraft:pufferfish x2, minecraft:tropical_fish x2, minecraft:prismarine_crystals x8, minecraft:rabbit_hide x32, minecraft:rabbit x32, minecraft:rabbit_foot x8, minecraft:slime_block x3, minecraft:leather x24, minecraft:red_mushroom x16, minecraft:ink_sac x32, minecraft:porkchop x32, minecraft:prismarine_shard x24, minecraft:totem_of_undying x1, minecraft:wet_sponge x32]`.
SELFTEST leg: `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 fba7009cf178e33104acd6e82b694454de0df2304d9b70c170c96e4f485ead9c, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-50146815293` artifact (mirrored to
`../_shared/evidence/hostilenetworks/shots-50146815293/`): the chamber's own screen rendered -
the title "Simulation Chamber", the four slot boxes, `1969408 / 2000000 FE`,
`240/240 ticks (inference)`, `Predictions this run: 1` and the inventory grid, with the chat
readout of the same leg visible behind it - matching the parsed `1969408 FE` / `runtime 0` /
`tier self_aware, data 1254` assertions. Read-open by the agent, then deleted locally; the
manifest and this hash line are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **68,850 B**, sha256
`e893a8b8cba0350a96e485dda0433032bd75a8f6cde2aa6e347071f030952e17`, version-inside 0.2.26
at `7ec3f5b`, 54 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17). `README.md` is kept at the author repository's bytes: the hosted
package embeds the branch README and `verify-sdk-package` refuses a tree that differs from it,
so this section, `CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - rabbit tested (unit table test + e2e phase 32
above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow, squid, pig,
breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem, evoker, vindicator,
polar_bear, guardian and elder_guardian; the other 35 entity and 10 block models remain not
ported. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in this
row.

Skills: superpowers/using-superpowers,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.26 (2026-12-17)

> **0.2.26 - the rabbit model.** Gains a twenty-fourth data model,
> hostilenetworks:rabbit (sim cost 64 FE/t, Prediction Matrix input, overworld prediction
> base drop; three fabricator rows - rabbit_hide x32, rabbit x32, rabbit_foot x8). 54 unit
> tests; in game a self-aware rabbit model ran inference three times (FE fell by exactly
> 239 x 64 = 15296 each run) and its predictions fabricated all three rows while the
> elder_guardian and every earlier model output stayed unchanged, with the inverted SELFTEST
> leg failing as required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 35 entity and 10 block
> models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 35 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**blaze** (jar `data/hostilenetworks/data_models/blaze.json`: `variants: []`, `sim_cost` 256,
Prediction Matrix input, `overworld_prediction` base drop x1, one non-optional fabricator row
`minecraft:blaze_rod` x16; the `reliquary:molten_core` row is optional and stays excluded -
re-derive all values from the jar at the gate, do not copy blindly). Tier fit: `machines` -
one built-in table row in `runtime.rs` (`MODELS`), no new content, the same
chamber/fabricator assertions (sim_cost 256, so FE falls by 239 x 256 = 61184 per run).
In-game assertion: a self-aware blaze model (`modelset ... 1254 hostilenetworks:blaze`) runs
inference once (FE -239x256 exactly), its prediction fabricates blaze_rod x16 while the
rabbit and every earlier headline output stays unchanged (one output stack moves to the
inventory first: the 4x4 grid is full), and SELFTEST inversion still exits 1 naming the
observed slots.

## Slice - blaze model row (blocked, no version bump, 2026-12-17)

The queue top-up named the blaze row (the previous section's `## Next slice`). The jar was
re-derived first, as every brief requires, and it blocks the row:
`data/hostilenetworks/data_models/blaze.json` in `HostileNeuralNetworks-1.21.1-6.5.1.jar`
(sha1 `5e5db7d3…31b4` = the pack record) has L2 entity `minecraft:blaze`, L3 `variants: []`,
L6 `sim_cost` 256, L7-9 input `hostilenetworks:prediction_matrix`, **L10-12 base drop
`hostilenetworks:nether_prediction`**, L14-24 `minecraft:blaze_rod` x16 and
`reliquary:molten_core` x2 optional.

The port carries only `hostilenetworks:overworld_prediction`
(`data/hostilenetworks/horizon/item/`), and `nether_prediction` is gap 7's not-ported
prediction item ("the four prediction items and their `living_matter` recipes"). A `Model`
row's `base_drop` is a real item: the chamber's output-room check and its finish write both
name it (`src/support.rs` `slot_takes`/`add_to_slot`), so there is no faithful row without the
item - and substituting `overworld_prediction` would hand a player overworld drops from a
blaze, which is exactly the kind of silent lie the campaign forbids. The notes-tail shorthand
(and the brief) said `overworld_prediction`; the jar is the authority and says otherwise.

Verdict: **`blocked(nether_prediction-not-carried)`** - no version bump (0.2.26 stays the
delivered package), no hosted run, no e2e. Unblock: carry gap 7's prediction items
(`nether_prediction`, `end_prediction`, their carried models/textures and the `living_matter`
recipes whose ingredients the port has), then the blaze row is one `MODELS` entry again.

Gate evidence `../_shared/evidence/hostilenetworks-blaze/gate.log`: notes-tail goal quoted,
jar JSON lines 1-25, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on
main (status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported -
a continuation slice), manifest 0.2.26 at the gate, delivered package 68,850 B sha256
`e893a8b8…9e17` (54 entries), registry `main` head 0.2.26 (`e893a8b8…9e17`; PR #2767 merged
2026-12-17T21:08:32Z), no open hostilenetworks PR, 0.2.27 unused, and route
`ROUTE_BACKEND=github` (GH queued: active 63 >= the 20-job limit). No PR was opened or touched.

Coverage delta: the gap-3 family row "other models" gains a **blocked** entry - blaze
`blocked(nether_prediction-not-carried)` - beside the tested zombie…rabbit rows; nothing new
is tested, and the other 35 entity and 10 block models remain not ported (blaze among them,
now with a recorded blocker). Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2
stays `blocked(no-player-handle-on-entity-interact)` at this pin.

Visual: headless (blocked at the gate before any run - the blaze base drop hostilenetworks:nether_prediction is not carried, so no e2e was dispatched), no frames, no visual claim

CI: backend=none (blocked at the gate: no pipeline dispatched - no CI dispatch for a blocked slice; route at the gate ROUTE_BACKEND=github)

Skills: superpowers/using-superpowers,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

## Next slice

Gap 7 is now the bottleneck: "7. The generalized predictions and the `living_matter`
recipes." - carry `hostilenetworks:nether_prediction` and `hostilenetworks:end_prediction`
as content items (their jar models/textures travel under MIT) with the `living_matter`
recipes whose ingredients the port has (e.g. `living_matter/hellish/blaze_rod.json`: bone +
2 nether_prediction -> blaze_rod; `living_matter/overworldian/iron_ingot.json`: 4
overworld_prediction + rotten_flesh -> 8 iron_ingot), because blaze, magma_cube, ghast,
hoglin, zombified_piglin and wither_skeleton name `nether_prediction` as their base drop and
shulker, enderman, warden, wither and ender_dragon name `end_prediction`, so none of those
model rows can be carried before the items exist. Tier fit: `machines` - carried content
items plus the existing chamber/fabricator loop, no new SDK symbol. In-game assertion: `give
hostilenetworks:nether_prediction 2` reads back in the inventory, the carried blaze_rod
recipe crafts one blaze_rod and consumes bone + both nether_prediction, and the blaze model
row (the next one-row slice) then banks `nether_prediction` as its base drop after one
inference. If the queue prefers to stay on gap 3 first, `sheep` is the last clean
`overworld_prediction` row (16 wool x32 rows + mutton x32; the twilightforest variant is not
carried, the potionsmaster row is optional).

## Slice - generalized predictions, living_matter recipes and the blaze model row (0.2.27, 2026-12-18)

Gap 7 ("The generalized predictions and the `living_matter` recipes") plus the blaze row
that was `blocked(nether_prediction-not-carried)` in the previous section. Carried:
`hostilenetworks:nether_prediction` and `hostilenetworks:end_prediction` as ordinary items
(jar item models and textures, the 26.3 item-definition wrappers, two lang lines, creative-tab
entries), **22 `living_matter` recipes** whose ingredients this port has, and the
`hostilenetworks:blaze` model row.

Gate (evidence `../_shared/evidence/hostilenetworks-livingmatter/gate.log`): the notes-tail
goal quoted, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:0` (already ported -
a continuation slice), manifest 0.2.26 at pin `7ec3f5b`, delivered package 68,850 B sha256
`e893a8b8…9e17` (54 entries), registry `main` head 0.2.26 (same sha), no open hostilenetworks
PR, **0.2.27 unused**, and route `ROUTE_BACKEND=github` (GH queued: active 58 >= the 20-job
limit).

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blaze.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:blaze`, L3 `variants: []`, L6 `sim_cost` 256, L7-9 input
`hostilenetworks:prediction_matrix`, L10-12 base drop `hostilenetworks:nether_prediction`,
L14-24 `minecraft:blaze_rod` x16 and `reliquary:molten_core` x2 optional (excluded -
Reliquary is not ported). The jar's `living_matter/` folder holds 28 recipes: the 22 carried
sets use only vanilla items plus the prediction items; the 6 under `twilight/` need
`hostilenetworks:twilight_prediction` and Twilight Forest items, so they are not carried. The
four prediction assets are `assets/hostilenetworks/models/item/{nether,end}_prediction.json`
and `assets/hostilenetworks/textures/item/{nether,end}_prediction.png`.

What changed:
- `data/hostilenetworks/horizon/item/{nether,end}_prediction.json` - the item declarations
  (`template: minecraft:paper`, like `overworld_prediction`).
- `assets/hostilenetworks/`: `items/{nether,end}_prediction.json` item definitions, the two
  jar item models and textures, the two lang lines and the creative-tab entries.
- `data/hostilenetworks/recipe/living_matter/`: the 22 recipes (hellish 6, extraterrestrial 3,
  overworldian 11, `nether_to_ender.json`, `overworld_to_nether.json`). The jar's ingredient
  objects are written in the string form the port's other recipes use; `grass.json`'s
  `minecraft:leaves` tag is `"#minecraft:leaves"` (see below).
- `src/runtime.rs`: the `BLAZE` const and its `MODELS` entry, plus
  `the_blaze_model_carries_upstreams_table` (name "Blaze", sim_cost 256, matrix input,
  `nether_prediction` x1 base drop, exactly one fab row blaze_rod x16 and no second).
- `tools/e2e.sh`: phase 33 - a self-aware blaze model (1254 data) runs one inference asserted
  at exactly -239 x 256 FE, the run banks the newly carried `nether_prediction` as its base
  drop (the base-drop slot is emptied first: a different item cannot merge there), the
  prediction is carried with the held-stack discipline, row 0 fabricates `blaze_rod` x16 and
  every earlier output is asserted unchanged (one stack parked to free an output slot). The
  item phase also gives `nether_prediction` x2 and reads back exactly 2, and gives
  `end_prediction` x1.
- `tools/craft_check.py`: crafts every carried `living_matter` recipe parsed from the port's
  own data files (not a hand-written subset), each asserting output id + count, inventory
  arrival and ingredient consumption; `#minecraft:leaves` is mapped to one concrete leaves
  item for the harness.
- `horizon-mod.toml`: 0.2.26 -> 0.2.27. No new SDK symbol.

TDD record (hosted, red first):
- Attempt 1 run **50163702862** failed at fmt (`EXIT:1`): the new test's two long `assert_eq!`
  lines were not rustfmt output. The hosted fmt diff was applied by hand (the local-build
  guard forbids a host-side rustfmt pre-check) and re-dispatched.
- RED run **50165974130** (GitHub, `ROUTE_DECISION backend=github kind=full`): fmt `EXIT:0`,
  baseline **54 passed**, `the_blaze_model_carries_upstreams_table ... FAILED` (`blaze is
  carried`), `test result: FAILED. 54 passed; 1 failed`, unit **`EXIT:101`**; e2e skipped by
  the `needs: ladder` gate.
- GREEN attempt 1 run **50168743792** (GitHub): ladder success (fmt/clippy `EXIT:0`, **55
  passed**, package x2 byte-identical 80,165 B `8d30708d…`, check/fits `EXIT:0`), but e2e
  failed in the new recipe phase: `craft_check.py` raised `unsupported ingredient
  hostilenetworks:end_prediction` (its resolver expected the jar's object form; the port's
  carried recipes are strings). Fixed the resolver.
- Attempt 2 run **50192767654** was routed to a Sengi managed runner, stayed **queued for
  4 hours** without a runner, and was cancelled; re-dispatched on GitHub by the manual
  template form (`gh workflow run test-pipeline.yml -f runner_label=ubuntu-24.04`).
- GREEN attempt 3 run **50225380350** (GitHub): ladder success, e2e failed on the one tag
  recipe: `grass.json crafted None, expected 4 x minecraft:short_grass`. 26.3's own data
  settles it: 860 vanilla recipes use the string `"#tag"` ingredient form and **zero** use the
  `{"tag": …}` object form, so the carried object was silently unloadable. Rewritten to
  `"#minecraft:leaves"`.
- GREEN final run **50229433738** (GitHub, `ROUTE_DECISION backend=github kind=full
  override=--backend`): conclusion **success**, fmt/clippy `EXIT:0`, unit **55 passed**
  `EXIT:0`, `BUILD_CMP=identical`, check/fits `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`.

In-game blaze leg (mirrored `run-50229433738/e2e-human.log`):
`blaze model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference,
fail input, model hostilenetworks:blaze, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1]`; `after the blaze run: Simulation Chamber: 1938816 FE,
runtime 0, predictions 1, mode inference, fail input, model hostilenetworks:blaze, tier
self_aware, data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:nether_prediction
x1, hostilenetworks:prediction x1]` - exactly 239 x 256 = 61,184 FE less; `putblaze: Put
hostilenetworks:prediction x1 in slot 0`; `after fabricating blaze row 0: Loot Fabricator:
257856 FE, runtime 0, selection -1, fail model, slots [minecraft:blaze_rod x16, …]` and
`has(22,101,1) minecraft:blaze_rod x16: ok`. The item readback printed
`hostilenetworks:nether_prediction x2: ok`, and the recipe phase ended
`recipe PASS: every carried recipe crafts its declared output and count and consumes its
ingredients; comparator-alone and missing-clay controls stay empty`.
SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at
20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 2 frame(s), sha256 519b864179e829e607718dd016df680f2448f7ac16f0c8c161e4baaa18b47508, f25f3226645f47455b374fb3ec4bee7faa9666be1565dfdeb7ab046c14b5bea4, verdict recorded, PNGs deleted

The two `hostilenetworks-chamber.png` frames (the failed GREEN attempt 50168743792 and the
final GREEN run 50229433738, from their `e2e-shots-<runid>` artifacts, mirrored to
`../_shared/evidence/hostilenetworks/shots-<runid>/`) both show the chamber's own screen
rendered - the title "Simulation Chamber", the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, the inventory
grid and the chat readout behind it - matching the parsed `menu slots: 4` / `1969408 FE` /
`runtime 0` / `tier self_aware, data 1254` assertions of the same leg. Read-open by the
agent, then deleted locally; the manifests and this hash line are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full override=--backend); single backend that ran: no other backend ran the slice (a sengi dispatch, run 50192767654, stayed queued 4h and was cancelled before starting)

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **80,160 B**, sha256
`f41f3befdea6d454577dd4e5130a872bd447b5ed0d657a09d06b46cf17c56221`, version-inside 0.2.27 at
`7ec3f5b`, 84 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17). `README.md` is kept at the author repository's bytes: the hosted
package embeds the branch README and `verify-sdk-package` refuses a tree that differs from
it, so this section, `CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-7 family rows - `nether_prediction` tested (item readback + blaze base
drop), `end_prediction` tested (item readback), the 22 `living_matter` recipes tested
(craft_check in game), the 6 twilight recipes **not carried** (need
`hostilenetworks:twilight_prediction` + Twilight Forest items); gap-3 family row "other
models" - blaze tested beside zombie … rabbit; the other rows the two items unblock
(magma_cube, ghast, hoglin, zombified_piglin, wither_skeleton on `nether_prediction`; shulker,
enderman, warden, wither, ender_dragon on `end_prediction`) are **unblocked, not ported**,
and stay on the gap-3 list. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2
stays `blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.27)

None. The `{"tag": …}` -> `"#minecraft:leaves"` rewrite is a 26.3 format adaptation (the
jar's 1.21.1 ingredient form is correct for 1.21.1; 26.3 reads only the string form), not a
broken upstream behaviour.

Skills: superpowers/using-superpowers,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.27 (2026-12-18)

> **0.2.27 - the generalized predictions and their living_matter recipes, and the blaze.**
> Carries hostilenetworks:nether_prediction and hostilenetworks:end_prediction (jar item
> models/textures, lang, creative tab) with the 22 living_matter recipes whose ingredients
> this port has (the hellish, extraterrestrial and overworldian sets plus the two
> conversion patterns; the 6 twilight ones need twilight_prediction), and gains a
> twenty-fifth data model, hostilenetworks:blaze (sim cost 256 FE/t, Prediction Matrix
> input, nether_prediction base drop; one fabricator row blaze_rod x16 - the optional
> reliquary row is left out). 55 unit tests; in game a self-aware blaze model ran inference
> (FE fell by exactly 239 x 256 = 61184), the run banked nether_prediction in the base-drop
> slot, its prediction fabricated blaze_rod x16, every carried recipe crafted and consumed
> its ingredients, nether_prediction x2 was given and read back, and every earlier model
> output stayed unchanged, with the inverted SELFTEST leg failing as required. Still not
> ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 34 entity and 10
> block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues, and the blaze row proved the nether family now works: take
**magma_cube** (jar `data/hostilenetworks/data_models/magma_cube.json`: re-derive at the
gate - it names `nether_prediction` as its base drop, which 0.2.27 now carries).
Tier fit: `machines` - one built-in table row in `runtime.rs` (`MODELS`), no new content, the
same chamber/fabricator assertions. In-game assertion: a self-aware magma_cube model
(`modelset ... 1254 hostilenetworks:magma_cube`, readout exact including `model
hostilenetworks:magma_cube, tier self_aware, data 1254`) runs inference (FE falls by
exactly 239 x its sim_cost), its prediction fabricates the model's first row while the
blaze and every earlier output stays unchanged, and SELFTEST inversion still exits 1
naming the observed slots.

## Slice - magma_cube model row (0.2.28, 2026-12-18)

Gap 3 continues ("The other 35 entity and 10 block models, their optional drops and the
silk-touch `upgrade_conditions`"), the queue top-up naming **magma_cube** after the blaze
row proved the nether family. One built-in `MODELS` row, no new content.

Gate (before any flip): `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:0`
(already ported - a continuation slice), manifest 0.2.27 at pin `7ec3f5b`, delivered
package 80,160 B sha256 `f41f3bef…6221` (84 entries), registry `main` head **0.2.26**
(`e893a8b8…9e17`), no open hostilenetworks PR, 0.2.27 unpublished and 0.2.28 unused at
the gate.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/magma_cube.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:magma_cube`, L3 `variants: []`, L8 `sim_cost` 256, L9-11 input
`hostilenetworks:prediction_matrix`, L12-14 base drop `hostilenetworks:nether_prediction`,
L16-26 `minecraft:magma_cream` x32 and `reliquary:molten_core` x2 optional (excluded -
Reliquary is not ported). The base drop is carried since 0.2.27 (gap 7 subset).

What changed:
- `src/runtime.rs`: the `MAGMA_CUBE` const and its `MODELS` entry, plus
  `the_magma_cube_model_carries_upstreams_table` (name "Magma Cube", sim_cost 256, matrix
  input, `nether_prediction` x1 base drop, exactly one fab row magma_cream x32 and no
  second).
- `tools/e2e.sh`: phase 34 - a self-aware magma_cube model (1254 data) runs one inference
  asserted at exactly -239 x 256 FE, banks a second `nether_prediction` (merging with the
  blaze run's stack), fabricates `magma_cream` x32 (row 0) and asserts the blaze_rod and
  every earlier output unchanged (the rabbit_foot stack is freed to the inventory first -
  the 4x4 grid is full - and asserted there afterwards).
- `horizon-mod.toml` and `Cargo.toml`: 0.2.27 -> 0.2.28. No new SDK symbol.

TDD record (hosted, red first):
- RED run **50262582292** (GitHub, `ROUTE_DECISION backend=github kind=full`): fmt
  `EXIT:0`, baseline **55 passed**, `the_magma_cube_model_carries_upstreams_table ...
  FAILED` (`magma_cube is carried`), `test result: FAILED. 55 passed; 1 failed`, unit
  `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **50263700486** (GitHub, `ROUTE_DECISION backend=github kind=full
  runner_label=ubuntu-24.04`): conclusion **success**, fmt/clippy `EXIT:0`, unit **56
  passed** `EXIT:0`, `BUILD_CMP=identical` (80,286 B, both builds `591b820a…22f6`), check
  `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`.

In-game magma_cube leg (mirrored `run-50263700486/e2e-human.log`):
`magma_cube model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:magma_cube, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:nether_prediction x1]`; `after the
magma_cube run: Simulation Chamber: 1938816 FE, runtime 0, predictions 1, mode inference,
fail input, model hostilenetworks:magma_cube, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:nether_prediction x2,
hostilenetworks:prediction x1]` - exactly 239 x 256 = 61,184 FE less; `putmagma: Put
hostilenetworks:prediction x1 in slot 0`; `after fabricating magma_cube row 0: Loot
Fabricator: 244544 FE, runtime 0, selection -1, fail model, slots [minecraft:blaze_rod
x16, minecraft:salmon x2, minecraft:pufferfish x2, minecraft:tropical_fish x2,
minecraft:prismarine_crystals x8, minecraft:rabbit_hide x32, minecraft:rabbit x32,
minecraft:magma_cream x32, minecraft:slime_block x3, minecraft:leather x24,
minecraft:red_mushroom x16, minecraft:ink_sac x32, minecraft:porkchop x32,
minecraft:prismarine_shard x24, minecraft:totem_of_undying x1, minecraft:wet_sponge x32]`.
SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction
at 20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},
{"count":1,"item":"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed
slots.

Visual: screenshots read-open 1 frame(s), sha256 0a3b3b1c2d43fd4037ea98bec38420527bc248f743f99770579a0de54c52eb31, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50263700486` artifact,
mirrored to `../_shared/evidence/hostilenetworks/shots-50263700486/`) shows the chamber's
own screen rendered - the title "Simulation Chamber", the four slot boxes with their
items, `1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, the
inventory grid and the chat readout behind it - matching the parsed `1969408 FE` /
`runtime 0` / `tier self_aware, data 1254` assertions of the same leg. Read-open by the
agent, then deleted locally; the hash line is the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **80,286 B**, sha256
`591b820a81a8e51fd000e54cdcee5f6ce5ce323cefbf73a64d593275b34522f6`, version-inside 0.2.28
at `7ec3f5b`, 84 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17). `README.md` is kept at the author repository's bytes: the hosted
package embeds the branch README and `verify-sdk-package` refuses a tree that differs from
it, so this section, `CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - magma_cube tested beside zombie,
skeleton, creeper, spider, drowned, phantom, slime, cow, squid, pig, breeze, chicken, cod,
witch, glow_squid, mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear,
guardian, elder_guardian, rabbit and blaze; the other 32 entity and 10 block models remain
not ported. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row.

## Upstream defects fixed (0.2.28)

None.

Skills: superpowers/using-superpowers,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.28 (2026-12-18)

> **0.2.28 - the magma_cube model.** Gains a twenty-sixth data model,
> hostilenetworks:magma_cube (sim cost 256 FE/t, Prediction Matrix input, nether_prediction
> base drop; one fabricator row - magma_cream x32, the optional reliquary row left out).
> 56 unit tests; in game a self-aware magma_cube model ran inference (FE fell by exactly
> 239 x 256 = 61184), banked a second nether_prediction, its prediction fabricated
> magma_cream x32 while the blaze_rod and every earlier output stayed unchanged, with the
> inverted SELFTEST leg failing as required. Still not ported: kill-driven model data,
> attunement (still blocked(no-player-handle-on-entity-interact) at this pin), the other
> 32 entity and 10 block models, the Deep Learner, the Data Center, Queue and redstone
> modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 32 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**ghast** (jar `data/hostilenetworks/data_models/ghast.json`: re-derive at the gate -
`variants` names two twilightforest rows that are not carried, `sim_cost` 256, Prediction
Matrix input, `nether_prediction` base drop x1, two non-optional fabricator rows:
`minecraft:ghast_tear` x16 (row 0) and `minecraft:gunpowder` x32 (row 1); the
`reliquary:catalyzing_gland` row is optional and stays excluded). Tier fit: `machines` -
one built-in table row in `runtime.rs` (`MODELS`), no new content, the same
chamber/fabricator assertions (sim_cost 256, so FE falls by 239 x 256 = 61184 per run).
In-game assertion: a self-aware ghast model (`modelset ... 1254 hostilenetworks:ghast`)
runs inference (FE -239x256 exactly), banks a third `nether_prediction`, then two
predictions fabricate `ghast_tear` x16 (row 0) and `gunpowder` x32 (row 1) while the
magma_cream and every earlier output stays unchanged, and SELFTEST inversion still exits
1 naming the observed slots.

## Slice - ghast model row (0.2.29, 2026-12-18)

Gap 3 continues (the "other 32 entity and 10 block models" line): the twenty-seventh model,
`hostilenetworks:ghast`. Carried: `sim_cost` 256, Prediction Matrix input,
`nether_prediction` base drop x1, two non-optional fabricator rows `minecraft:ghast_tear` x16
(row 0) and `minecraft:gunpowder` x32 (row 1). The optional `reliquary:catalyzing_gland` x2
row is left out (Reliquary is not ported), as with the zombie; the two twilightforest
`variants` are not carried (attunement stays blocked), so the two rows are the whole model.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/ghast.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:ghast`, L3-6 `variants` (`twilightforest:carminite_ghastguard`,
`carminite_ghastling`), L12 `sim_cost` 256, L13-15 input `hostilenetworks:prediction_matrix`,
L16-18 base drop `hostilenetworks:nether_prediction` (no count field = x1), L21-24
`minecraft:ghast_tear` x16, L25-28 `minecraft:gunpowder` x32, L29-33
`reliquary:catalyzing_gland` x2 optional. No `neoforge:conditions`; one optional row excluded,
so the carried rows are row 0 ghast_tear x16 and row 1 gunpowder x32. The base drop is carried
since 0.2.27 (gap 7 subset).

Gate evidence `../_shared/evidence/hostilenetworks-ghast/gate.log`: notes-tail goal quoted,
jar JSON lines 1-35, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_REAL_EXIT:3` (already ported -
a continuation slice), manifest 0.2.28 at pin `7ec3f5b`, delivered package 80,286 B sha256
`591b820a…22f6`, registry `main` entry head 0.2.28 (`591b820a…22f6`; no open hostilenetworks
PR: `gh pr list --search hostilenetworks --state open` -> `[]`), and 0.2.29 unused. No PR was
opened or touched.

What changed:
- `src/runtime.rs`: the `GHAST` const and its `MODELS` entry, plus the table test
  `the_ghast_model_carries_upstreams_table` (name "Ghast", sim_cost 256, matrix input,
  `nether_prediction` x1 base drop, exactly two fab rows ghast_tear x16 / gunpowder x32 and
  no third).
- `tools/e2e.sh`: phase 35 - a self-aware ghast model (1254 data) runs inference twice, each
  run asserted at exactly -239 x 256 FE, each prediction carried with the held-stack
  discipline and fabricating row 0 `ghast_tear` x16 then row 1 `gunpowder` x32, with every
  earlier output asserted unchanged. Two output stacks (red_mushroom x16, leather x24) are
  parked in the player inventory first (the 4x4 grid is full after the magma_cube row), and
  the inventory is cleared before that so `select hostilenetworks:prediction` still reaches
  the hotbar - the mooshroom phase's measured trap. The PASS summary line gained the ghast
  clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.28 -> 0.2.29. No content file changed; no new SDK
  symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50273426156** (Groundbox managed runner; `ROUTE_DECISION backend=groundbox
  kind=full runner_label=groundbox-2vcpu-ubuntu-2404`): fmt `EXIT:0`, baseline **56 passed**,
  the designed failure `the_ghast_model_carries_upstreams_table ... FAILED` (`ghast is
  carried`), `test result: FAILED. 56 passed; 1 failed`, unit **`EXIT:101`**; e2e skipped by
  the `needs: ladder` gate.
- GREEN run **50274348215** (Groundbox managed runner; `ROUTE_DECISION backend=groundbox
  kind=full runner_label=groundbox-2vcpu-ubuntu-2404`): conclusion **success**, fmt/clippy
  `EXIT:0`, unit **57 passed** `EXIT:0`, `BUILD_CMP=identical` (80,453 B, both builds
  `86b7b42a…`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`,
  SELFTEST `EXIT:1`.

In-game ghast leg (mirrored `run-50274348215/e2e-human.log`):
`ghast model set: Simulation Chamber: 1938816 FE, runtime 0, predictions 1, mode inference,
fail input, model hostilenetworks:ghast, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:nether_prediction x2]`; `after the ghast run
0: Simulation Chamber: 1877632 FE, … nether_prediction x3, hostilenetworks:prediction x1` and
`after the ghast run 1: Simulation Chamber: 1816448 FE, … nether_prediction x4,
hostilenetworks:prediction x1` - exactly 61,184 FE less each run (239 x 256), the third and
fourth banked `nether_prediction`; `putghast0: Put hostilenetworks:prediction x1 in slot 0` /
`putghast1: Put hostilenetworks:prediction x1 in slot 0`; after row 0 the fabricator holds
`minecraft:ghast_tear x16` (`has(22,101,1) minecraft:ghast_tear x16: ok`) and after row 1
`minecraft:ghast_tear x16, minecraft:gunpowder x32` with `minecraft:magma_cream x32` and
every earlier output unchanged. The recipe phase also crafted the carried ghast_tear
`living_matter` recipe (`2 nether_prediction + spider_eye + sugar -> ghast_tear`, in-game
`ghast_tear.json: … -> {"count": 3, "item": "minecraft:ghast_tear", "slot": 200}`).
SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at
20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 18630fb2318d033cd9eae8319768962b1ffb3a17ffda9d1154a2ba462746396c, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50274348215` artifact, mirrored
to `../_shared/evidence/hostilenetworks/shots-50274348215/`) shows the Simulation Chamber's
own screen rendered - the title "Simulation Chamber", the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, the inventory
grid and the chat readout behind it - matching the parsed `menu slots: 4` / `1969408 FE` /
`runtime 0` / `tier self_aware, data 1254` assertions of the same leg. Read-open by the
agent, then deleted locally; `shots-verdict.txt` and the manifest are the text record.

CI: backend=groundbox (ROUTE_DECISION backend=groundbox kind=full runner_label=groundbox-2vcpu-ubuntu-2404); single backend: no other backend tried (auto-routed: active 30 >= limit 20, Cloudflare ineligible, Sengi 16/8 at capacity, Groundbox picked by lower utilization ratio 6/4)

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **80,453 B**, sha256
`86b7b42a2e10397c888ac075bbf6d50111f8b2c7b401fc77f2db1789e3801051`, version-inside 0.2.29
at `7ec3f5b`, 84 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17). `README.md` is kept at the author repository's bytes: the hosted
package embeds the branch README and `verify-sdk-package` refuses a tree that differs from
it, so this section, `CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - ghast tested (unit table test + e2e phase 35
above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow, squid, pig,
breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem, evoker, vindicator,
polar_bear, guardian, elder_guardian, rabbit, blaze and magma_cube; the other 31 entity and 10
block models remain not ported. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2
stays `blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the optional reliquary row is a dependency exclusion, not a defect).

## Upstream defects fixed (0.2.29)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.29 (2026-12-18)

> **0.2.29 - the ghast model.** Gains a twenty-seventh data model,
> hostilenetworks:ghast (sim cost 256 FE/t, Prediction Matrix input, nether_prediction base
> drop; two fabricator rows - ghast_tear x16 and gunpowder x32; the optional reliquary row
> is left out and the twilightforest variants are not carried). 57 unit tests; in game a
> self-aware ghast model ran inference twice (FE fell by exactly 239 x 256 = 61184 each run),
> banking a third and fourth nether_prediction, and its predictions fabricated ghast_tear x16
> (row 0) and gunpowder x32 (row 1) while magma_cream and every earlier output stayed
> unchanged, with the inverted SELFTEST leg failing as required. Still not ported:
> kill-driven model data, attunement (still blocked(no-player-handle-on-entity-interact) at
> this pin), the other 31 entity and 10 block models, the Deep Learner, the Data Center,
> Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 31 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**shulker** (jar `data/hostilenetworks/data_models/shulker.json`: `variants: []`,
`sim_cost` 512, Prediction Matrix input, **`end_prediction` base drop**, two non-optional
fabricator rows `minecraft:shulker_shell` x8 and `minecraft:end_rod` x4, no optional row;
re-derive all values from the jar at the gate, do not copy blindly). It is the first model to
use the carried `end_prediction` as its base drop (nether_prediction was proven by blaze and
magma_cube), so it proves that item end to end. Tier fit: `machines` - one built-in table
row in `runtime.rs` (`MODELS`), no new content, the same chamber/fabricator assertions
(sim_cost 512, so FE falls by 239 x 512 = 122368 per run). In-game assertion: a self-aware
shulker model (`modelset ... 1254 hostilenetworks:shulker`, readout exact including `model
hostilenetworks:shulker, tier self_aware, data 1254`) runs inference twice (FE -239x512
exactly each), banks `end_prediction` in the base-drop slot (emptied first: a different item
than the nether prediction cannot merge), and its predictions fabricate `shulker_shell` x8
(row 0) and `end_rod` x4 (row 1) while the ghast rows and every earlier output stay
unchanged (two output stacks move to the inventory first: the 4x4 grid is full), and
SELFTEST inversion still exits 1 naming the observed slots.

## Slice - shulker model row (0.2.30, 2026-12-18)

Gap 3 continues (the "other 31 entity and 10 block models" line): the twenty-eighth model,
`hostilenetworks:shulker`. Carried: `sim_cost` 512, Prediction Matrix input, `end_prediction`
base drop x1, two non-optional fabricator rows `minecraft:shulker_shell` x8 (row 0) and
`minecraft:end_rod` x4 (row 1). No optional row upstream and `variants` is empty, so the two
rows are the whole model. It is the first model to bank the carried `end_prediction` as its
base drop (`nether_prediction` was proven by blaze, magma_cube and ghast).

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/shulker.json` in `HostileNeuralNetworks-1.21.1-6.5.1.jar`
(sha1 `5e5db7d3…31b4` = the pack record): L2 entity `minecraft:shulker`, L3 `variants: []`,
L4 `name_color`, L5 `display`, L6 `sim_cost` 512, L7-9 input `hostilenetworks:prediction_matrix`,
L10-12 base drop `hostilenetworks:end_prediction` (no count field = x1), L13 trivia, L14-23
`minecraft:shulker_shell` x8 and `minecraft:end_rod` x4. No `neoforge:conditions`, no
`optional` row, no variant, so nothing is excluded.

Gate evidence (`../_shared/evidence/hostilenetworks-shulker/` not written this run - the
values below were read in this session): `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never an Add"),
manifest 0.2.29 at pin `7ec3f5b`, delivered package 80,453 B sha256 `86b7b42a…1051`,
registry `main` entry head **0.2.28** (`591b820a…22f6`), open PR **#2890**
(`Update hostilenetworks 0.2.29`, branch `submit/hostilenetworks-0.2.29`, `state OPEN`,
`mergedAt: null`), and 0.2.30 unused everywhere.

What changed:
- `src/runtime.rs`: the `SHULKER` const and its `MODELS` entry, plus the table test
  `the_shulker_model_carries_upstreams_table` (name "Shulker", sim_cost 512, matrix input,
  `end_prediction` x1 base drop, exactly two fab rows shulker_shell x8 / end_rod x4 and no
  third).
- `tools/e2e.sh`: phase 36 - the chamber's base-drop slot is emptied first (its
  nether_prediction cannot merge with end_prediction), a self-aware shulker model (1254 data)
  runs inference twice, each run asserted at exactly -239 x 512 = 122368 FE and against the
  banked end_prediction count (x1, x2), each prediction carried with the held-stack
  discipline and fabricating row 0 `shulker_shell` x8 then row 1 `end_rod` x4, with every
  earlier output asserted unchanged. Two output stacks (wet_sponge x32,
  prismarine_shard x24) are parked in the player inventory first (the 4x4 grid is full), and
  the inventory is cleared before that so `select hostilenetworks:prediction` still reaches
  the hotbar - the mooshroom phase's measured trap. The PASS summary line gained the shulker
  clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.29 -> 0.2.30. No content file changed; no new SDK
  symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50282872354** (Groundbox managed runner; `ROUTE_DECISION backend=groundbox
  kind=full runner_label=groundbox-2vcpu-ubuntu-2404`): fmt `EXIT:0`, baseline **57 passed**,
  the designed failure `the_shulker_model_carries_upstreams_table ... FAILED` (`shulker is
  carried`), `test result: FAILED. 57 passed; 1 failed`, unit **`EXIT:101`**; e2e skipped by
  the `needs: ladder` gate.
- GREEN run **50283839036** (Groundbox managed runner; `ROUTE_DECISION backend=groundbox
  kind=full runner_label=groundbox-2vcpu-ubuntu-2404`): conclusion **success**, fmt/clippy
  `EXIT:0`, unit **58 passed** `EXIT:0`, `BUILD_CMP=identical` (80,640 B, both builds
  `e7ec446c…`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`,
  SELFTEST `EXIT:1`.

In-game shulker leg (mirrored `run-50283839036/e2e-human.log`):
`has(20,101,1) hostilenetworks:nether_prediction x0: ok` (the base-drop slot emptied);
`shulker model set: Simulation Chamber: 1816448 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:shulker, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1]`; `after the shulker run 0: Simulation Chamber: 1694080 FE,
runtime 0, predictions 1, mode inference, fail input, model hostilenetworks:shulker, tier
self_aware, data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:end_prediction
x1, hostilenetworks:prediction x1]` and `after the shulker run 1: Simulation Chamber:
1571712 FE, … end_prediction x2, hostilenetworks:prediction x1` - exactly 122,368 FE less
each run (239 x 512); `putshulker0: Put hostilenetworks:prediction x1 in slot 0` /
`putshulker1: Put hostilenetworks:prediction x1 in slot 0`; `after fabricating shulker row
0: Loot Fabricator: 200000 FE, runtime 0, selection -1, fail model, slots [minecraft:blaze_rod
x16, minecraft:salmon x2, minecraft:pufferfish x2, minecraft:tropical_fish x2,
minecraft:prismarine_crystals x8, minecraft:rabbit_hide x32, minecraft:rabbit x32,
minecraft:magma_cream x32, minecraft:slime_block x3, minecraft:ghast_tear x16,
minecraft:gunpowder x32, minecraft:ink_sac x32, minecraft:porkchop x32,
minecraft:shulker_shell x8, minecraft:totem_of_undying x1]` and after row 1 the same list
with `… minecraft:shulker_shell x8, minecraft:totem_of_undying x1, minecraft:end_rod x4`
(every earlier output unchanged, both predictions consumed; `has(22,101,1)
minecraft:shulker_shell x8: ok` and `minecraft:end_rod x4: ok`). SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1;
got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 9406f720159c7b7836a7a750ad836f0ecf99266e6b5dbc4f871ec9d3b9286a8a, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50283839036` artifact, mirrored
to `../_shared/evidence/hostilenetworks/shots-50283839036/`) shows the Simulation Chamber's own
screen rendered - the title "Simulation Chamber", the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, the inventory
grid and the chat readout behind it - matching the parsed `menu slots: 4` / `1969408 FE` /
`runtime 0` / `tier self_aware, data 1254` assertions of the same leg. Read-open by the agent,
then deleted locally; `shots-verdict.txt` and the manifest are the text record.

CI: backend=groundbox (ROUTE_DECISION backend=groundbox kind=full runner_label=groundbox-2vcpu-ubuntu-2404); single backend: no other backend tried (auto-routed: active 47 >= limit 20, Cloudflare ineligible, Sengi at capacity 27/8, Groundbox picked by lower utilization ratio 6/4)

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **80,640 B**, sha256
`e7ec446c9b31d6b4c5ab0f6c265acb45407026f4e58ea8c0b081e29adee91e1d`, version-inside 0.2.30
at `7ec3f5b`, 84 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17). `README.md` is kept at the author repository's bytes: the hosted
package embeds the branch README and `verify-sdk-package` refuses a tree that differs from
it, so this section, `CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - shulker tested (unit table test + e2e phase
36 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow, squid, pig,
breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem, evoker, vindicator,
polar_bear, guardian, elder_guardian, rabbit, blaze, magma_cube and ghast; the other 30 entity
and 10 block models remain not ported. Gap 1 stays `blocked(no-deep-learner-item-container)`,
gap 2 stays `blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row.

## Upstream defects fixed (0.2.30)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.30 (2026-12-18)

> **0.2.30 - the shulker model.** Gains a twenty-eighth data model,
> hostilenetworks:shulker (sim cost 512 FE/t, Prediction Matrix input, end_prediction base
> drop; two fabricator rows shulker_shell x8 and end_rod x4 - no optional rows upstream).
> 58 unit tests; in game a self-aware shulker model ran inference twice (FE fell by exactly
> 239 x 512 = 122368 each run), banking end_prediction (the first model to use it), and its
> predictions fabricated shulker_shell x8 (row 0) and end_rod x4 (row 1) while ghast_tear,
> gunpowder and every earlier output stayed unchanged, with the inverted SELFTEST leg
> failing as required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the other 30 entity and 10
> block models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other 30 entity and
10 block models, their optional drops and the silk-touch `upgrade_conditions`." - take
**wither_skeleton** (jar `data/hostilenetworks/data_models/wither_skeleton.json`: `variants:
[]`, `sim_cost` 768, Prediction Matrix input, `nether_prediction` base drop x1, three
non-optional fabricator rows `minecraft:bone` x24, `minecraft:coal` x32 and
`minecraft:wither_skeleton_skull` x3; the `wstweaks:fragment` and `reliquary:withered_rib`
rows are optional and stay excluded; re-derive all values from the jar at the gate, do not
copy blindly). Tier fit: `machines` - one built-in table row in `runtime.rs` (`MODELS`), no
new content, the same chamber/fabricator assertions (sim_cost 768, so FE falls by
239 x 768 = 183552 per run). In-game assertion: a self-aware wither_skeleton model
(`modelset ... 1254 hostilenetworks:wither_skeleton`, readout exact including `model
hostilenetworks:wither_skeleton, tier self_aware, data 1254`) runs inference twice (FE
-239x768 exactly each), the base-drop slot is emptied first (it holds the shulker runs'
end_prediction, a different item than nether_prediction), the runs bank nether_prediction
(x5, x6), and its predictions fabricate bone x24 (row 0), coal x32 (row 1) and
wither_skeleton_skull x3 (row 2) while the shulker rows and every earlier output stay
unchanged (three output stacks move to the inventory first: the 4x4 grid is full), and
SELFTEST inversion still exits 1 naming the observed slots.

## Slice - wither_skeleton model row (0.2.31, 2026-12-19)

Gap 3 continues (the "other entity and block models" line): the twenty-ninth model,
`hostilenetworks:wither_skeleton`. Carried: `sim_cost` 768, Prediction Matrix input,
`nether_prediction` base drop x1, three non-optional fabricator rows `minecraft:bone` x24
(row 0), `minecraft:coal` x32 (row 1) and `minecraft:wither_skeleton_skull` x3 (row 2).
`wstweaks:fragment` x32 and `reliquary:withered_rib` x2 are `optional` upstream and are
excluded, as with every earlier model, so the three rows are the whole model; `variants` is
empty.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/wither_skeleton.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record): L2
entity `minecraft:wither_skeleton`, L3 `variants: []`, L4 `name_color`, L5-7 `display`
scale, L8 `sim_cost` 768, L9-11 input `hostilenetworks:prediction_matrix`, L12-14 base drop
`hostilenetworks:nether_prediction` (no count field = x1), L15 trivia, L16-39 five
fabricator rows of which L17-21 and L34-38 are `optional: true` - the non-optional three
are bone x24, coal x32 and wither_skeleton_skull x3. No `neoforge:conditions`, no variant.
The jar carries 77 data-model JSONs; 29 are carried now.

Gate evidence (`../_shared/evidence/hostilenetworks-wither_skeleton/gate.log`, re-verified
this dispatch): `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), manifest 0.2.30 at pin `7ec3f5b`,
delivered package 80,640 B sha256 `e7ec446c…e1d`, registry `main` entry head **0.2.28**,
open PR **#2890** (`Update hostilenetworks 0.2.30`, branch `submit/hostilenetworks-0.2.29`,
state OPEN, mergedAt null), and 0.2.31 unused everywhere.

What changed:
- `src/runtime.rs`: the `WITHER_SKELETON` const and its `MODELS` entry; the table test
  `the_wither_skeleton_model_carries_upstreams_table` (name "Wither Skeleton", sim_cost 768,
  matrix input, `nether_prediction` x1 base drop, exactly three fab rows bone x24 / coal x32
  / skull x3 and no fourth).
- `tools/e2e.sh`: phase 37 - the chamber's base-drop slot is emptied first (it holds the
  shulker runs' end_prediction, which cannot merge with nether_prediction), a self-aware
  wither_skeleton model (1254 data) runs inference three times, each run asserted at exactly
  -239 x 768 = 183552 FE and against the banked nether_prediction count (x1, x2, x3), each
  prediction carried with the held-stack discipline and fabricating row 0 bone x24, row 1
  coal x32 and row 2 wither_skeleton_skull x3, with every earlier output asserted unchanged.
  Three output stacks (salmon x2, pufferfish x2, tropical_fish x2) are parked in the player
  inventory first (the 4x4 grid is full at that point), and the inventory is cleared before
  that so `select hostilenetworks:prediction` still reaches the hotbar - the mooshroom
  phase's measured trap. The PASS summary line gained the wither clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.30 -> 0.2.31. No content file changed; no new SDK
  symbol.
- The brief's "runs inference twice ... banks nether_prediction (x5, x6)" does not match the
  tree, so the slice follows the tree: three fabricator rows need three predictions (one per
  inference), and the shulker phase had already taken the earlier nether_prediction stack
  out of the base slot, so the runs bank x1..x3 (`base_before + row + 1` with `base_before`
  read as 0 after the take).

TDD record (hosted, one RED then GREEN):
- RED run **50402955577** (Groundbox; `ROUTE_DECISION backend=groundbox kind=full
  runner_label=groundbox-2vcpu-ubuntu-2404`): fmt `EXIT:0`, 59 tests ran, the designed
  failure `the_wither_skeleton_model_carries_upstreams_table ... FAILED` (`wither_skeleton
  is carried`), `test result: FAILED. 58 passed; 1 failed`, unit `EXIT:101`; e2e skipped by
  the `needs: ladder` gate.
- GREEN run **50408426578** (Groundbox; same ROUTE_DECISION shape): conclusion **success**,
  fmt/clippy `EXIT:0`, unit **59 passed** `EXIT:0`, `BUILD_CMP=identical` (80,870 B, both
  builds `6e18b3a…91f8`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` +
  `EXIT:0`, SELFTEST `EXIT:1`.

In-game wither leg (mirrored `run-50408426578/e2e-human.log`):
`has(20,101,1) hostilenetworks:nether_prediction x0: ok` (the base-drop slot emptied);
`wither_skeleton model set: Simulation Chamber: 1571712 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:wither_skeleton, tier self_aware, data 1254,
slots [hostilenetworks:data_model x1]`; runs 0-2 read `1388160`, `1204608` and `1021056` FE -
exactly 183,552 less each run (239 x 768) - with the base slot at `nether_prediction x1`,
`x2`, `x3`; `putwither0/1/2: Put hostilenetworks:prediction x1 in slot 0`; the fabricator
rows read `… minecraft:bone x24 …` (row 0, 165696 FE), `… minecraft:bone x24,
minecraft:coal x32 …` (row 1, 150336 FE) and `… minecraft:wither_skeleton_skull x3 …` (row
2, 134976 FE) - exactly 15,360 FE per fabrication - and the final `has` lines are
`minecraft:bone x24: ok`, `minecraft:coal x32: ok`, `minecraft:wither_skeleton_skull x3:
ok`. SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":
"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])` +
`EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 d3d019bf946439ee430fb4b4a39b01a8b8ed93c29da664b2b0b44d4a27425095, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50408426578` artifact, mirrored
to `../_shared/evidence/hostilenetworks/shots-50408426578/`) shows the Simulation Chamber's
own screen rendered - the title "Simulation Chamber", the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, the inventory
grid and hotbar, and the chat readout behind it (`self_aware, data 1254`, the base-drop and
prediction items) - matching the parsed menu slots / FE / runtime / tier-data assertions of
the same leg. Read-open by the agent, then deleted locally; `shots-verdict.txt` and
`shots-manifest.txt` are the text record.

CI: backend=groundbox (ROUTE_DECISION backend=groundbox kind=full override=--backend); first tried sengi -> failed: runners never scheduled (red run 50367534934 queued 3h, earlier attempt 50294101908 queued 2h, both cancelled; github not tried, its queue was 9-19 runs deep); fallback groundbox

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **80,870 B**, sha256
`6e18b3a64598673c20a565a68783bbfc59f91a47e3352700a7ea1be59e0891f8`, version-inside 0.2.31
at `7ec3f5b`, 84 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17). `README.md` is kept at the author repository's bytes: the hosted
package embeds the branch README and `verify-sdk-package` refuses a tree that differs from
it, so this section, `CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - wither_skeleton tested (unit table test +
e2e phase 37 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem,
evoker, vindicator, polar_bear, guardian, elder_guardian, rabbit, blaze, magma_cube, ghast
and shulker; the remaining 48 of the jar's 77 data-model rows remain not ported. Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in this
row.

## Upstream defects fixed (0.2.31)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.31 (2026-12-19)

> **0.2.31 - the wither_skeleton model.** Gains a twenty-ninth data model,
> hostilenetworks:wither_skeleton (sim cost 768 FE/t, Prediction Matrix input, nether_prediction
> base drop; three fabricator rows bone x24, coal x32 and wither_skeleton_skull x3 - the
> wstweaks and reliquary rows are optional upstream and stay excluded). 59 unit tests; in game a
> self-aware wither_skeleton model ran inference three times (FE fell by exactly 239 x 768 =
> 183552 each run), banking nether_prediction, and its predictions fabricated bone x24 (row 0),
> coal x32 (row 1) and wither_skeleton_skull x3 (row 2) while shulker_shell, end_rod and every
> earlier output stayed unchanged, with the inverted SELFTEST leg failing as required. Still not
> ported: kill-driven model data, attunement (still blocked(no-player-handle-on-entity-interact)
> at this pin), the remaining models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take **wither**
(jar `data/hostilenetworks/data_models/wither.json`: `variants: []`, `sim_cost` 2560,
Prediction Matrix input, `end_prediction` base drop x1, one non-optional fabricator row
`minecraft:nether_star` x1; re-derive all values from the jar at the gate, do not copy
blindly). Tier fit: `machines` - one built-in table row in `runtime.rs` (`MODELS`), no new
content, the same chamber/fabricator assertions (sim_cost 2560, so FE falls by
239 x 2560 = 611840 per run; the chamber is charged to its 2,000,000 cap first). In-game
assertion: a self-aware wither model (`modelset ... 1254 hostilenetworks:wither`, readout
exact including `model hostilenetworks:wither, tier self_aware, data 1254`) runs inference
twice (FE -239x2560 exactly each), the base-drop slot is emptied first (it holds the
wither_skeleton runs' nether_prediction, a different item than end_prediction), the runs
bank end_prediction (x1, x2), and its predictions fabricate nether_star x1 (row 0, its only
row) while the wither_skeleton rows and every earlier output stay unchanged (one output
stack moves to the inventory first: the 4x4 grid is full), and SELFTEST inversion still
exits 1 naming the observed slots.

## Slice - wither model row (0.2.32, 2026-12-19)

Gap 3 continues (the "other entity and block models" line): the thirtieth model,
`hostilenetworks:wither`. Carried: `sim_cost` 2560, Prediction Matrix input,
`end_prediction` base drop x1, one non-optional fabricator row `minecraft:nether_star`
x1 (row 0, the only row). No optional rows upstream; `variants` is empty.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/wither.json` in `HostileNeuralNetworks-1.21.1-6.5.1.jar`
(sha1 `5e5db7d3…31b4` = the pack record): L2 entity `minecraft:wither`, L3
`variants: []`, L4 `name_color`, L5-8 `display` (y_offset, scale), L9 `sim_cost` 2560,
L10-12 input `hostilenetworks:prediction_matrix`, L13-15 base drop
`hostilenetworks:end_prediction` (no count field = x1), L16 trivia, L17-22 one
fabricator row `minecraft:nether_star` x1. No `neoforge:conditions`, no variant.
The jar carries 77 data-model JSONs; 30 are carried now.

Gate evidence (re-verified this dispatch): `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never an
Add"), manifest 0.2.31 at pin `7ec3f5b`, delivered package 80,870 B sha256
`6e18b3a6…91f8`, registry `main` entry head **0.2.28**, open PR **#2890**
(`Update hostilenetworks 0.2.31`, branch `submit/hostilenetworks-0.2.29`, state OPEN,
mergedAt null), and 0.2.32 unused everywhere.

What changed:
- `src/runtime.rs`: the `WITHER` const and its `MODELS` entry (appended last, so the
  saved model indices of existing worlds do not move); the table test
  `the_wither_model_carries_upstreams_table` (name "Wither", sim_cost 2560, matrix
  input, `end_prediction` x1 base drop, exactly one fab row nether_star x1 and no
  second).
- `tools/e2e.sh`: phase 38 - the chamber's base-drop slot is emptied first (it holds
  the wither_skeleton runs' nether_prediction x3, a different item than
  end_prediction) and the chamber is charged back to its 2,000,000 cap (two runs at
  2560 FE/t need 1,223,680 FE, more than it held). A self-aware wither model (1254
  data) runs inference twice: FE reads `2000000 -> 1388160 -> 776320`, exactly
  611,840 less each run (239 x 2560), while the base slot banks `end_prediction x1`
  then `x2`. Each prediction is carried with the held-stack discipline
  (`putwither0/1: Put hostilenetworks:prediction x1 in slot 0`) and fabricates the
  only row: `nether_star x1`, the two stacks merging to `x2` in one output slot
  (the fabricator pays 15,360 FE per item). One output stack (`totem_of_undying x1`)
  is parked in the player inventory first because the 4x4 grid is full, and the
  inventory is cleared before that so `select hostilenetworks:prediction` still
  reaches the hotbar - the mooshroom phase's measured trap. The PASS summary line
  gained the wither clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.31 -> 0.2.32. No content file changed; no
  new SDK symbol.
- The brief's "fabricate nether_star x1" holds per prediction: two inference runs
  produce two predictions, both fabricate the model's only row, and the nether_star
  stacks merge, so the final output slot reads x2 (asserted x1 after the first
  fabrication, x2 after the second).

TDD record (hosted, one RED then GREEN):
- RED run **50417863738** (GitHub hosted; `ROUTE_DECISION backend=github kind=full
  runner_label=ubuntu-24.04`): fmt `EXIT:0`, 60 tests ran, the designed failure
  `the_wither_model_carries_upstreams_table ... FAILED` (`wither is carried`),
  `test result: FAILED. 59 passed; 1 failed`, unit `EXIT:101`; e2e skipped by the
  `needs: ladder` gate.
- GREEN run **50418519266** (GitHub hosted; same ROUTE_DECISION shape): conclusion
  **success**, fmt/clippy `EXIT:0` (0 warnings), unit **60 passed** `EXIT:0`,
  `BUILD_CMP=identical` (80,988 B, both builds `7bfc31be…568d8`), check `EXIT:0`,
  fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`.

In-game wither leg (mirrored `run-50418519266/e2e-human.log`):
`has(20,101,1) hostilenetworks:nether_prediction x0: ok` (the base-drop slot emptied);
`wither model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:wither, tier self_aware, data 1254,
slots [hostilenetworks:data_model x1]`; runs 0-1 read `1388160` and `776320` FE -
exactly 611,840 less each run (239 x 2560) - with the base slot at `end_prediction
x1`, `x2`; `putwither0/1: Put hostilenetworks:prediction x1 in slot 0`; the
fabricator read `… minecraft:nether_star x1 …` (row 0, 121408 FE) then
`… minecraft:nether_star x2 …` (row 0 again, 106048 FE) - exactly 15,360 FE per
fabrication - and the final `has` lines are `minecraft:nether_star x2: ok`,
`minecraft:bone x24: ok`, `minecraft:coal x32: ok`,
`minecraft:wither_skeleton_skull x3: ok`, `minecraft:shulker_shell x8: ok` and every
earlier output. SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":
"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 49f6efd27dff48cb163151a1e666c019dcd21979a04cac1f04e48f91b6325fe9, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50418519266` artifact,
mirrored to `../_shared/evidence/hostilenetworks/shots-50418519266/`) shows the
Simulation Chamber's own screen rendered - the title "Simulation Chamber", the four
slot boxes with their items, `1969408 / 2000000 FE`, `240/240 ticks (inference)`,
`Predictions this run: 1`, the inventory grid and hotbar, and the chat readout
behind it (`self_aware, data 1254`, the base-drop and prediction items) - matching
the parsed menu slots / FE / runtime / tier-data assertions of the same leg (the
zombie run: 239 x 128 = 30,592 FE spent). Read-open by the agent, then deleted
locally; `shots-verdict.txt` and `shots-manifest.txt` are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`),
and deployed by `gh-slice.sh mirror` to the port root: **80,988 B**, sha256
`7bfc31be196c28fc1efe89130ea4f9f26ea74f79589c480fa4c17104972568d8`, version-inside
0.2.32 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build
7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build
ran (hosted-only ladder ruling 2026-12-17). `README.md` is kept at the author
repository's bytes: the hosted package embeds the branch README and
`verify-sdk-package` refuses a tree that differs from it, so this section,
`CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - wither tested (unit table test +
e2e phase 38 above) beside zombie, skeleton, creeper, spider, drowned, phantom,
slime, cow, squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom,
snow_golem, iron_golem, evoker, vindicator, polar_bear, guardian, elder_guardian,
rabbit, blaze, magma_cube, ghast, shulker and wither_skeleton; the remaining 47 of
the jar's 77 data-model rows remain not ported. Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row.

## Upstream defects fixed (0.2.32)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.32 (2026-12-19)

> **0.2.32 - the wither model.** Gains a thirtieth data model, hostilenetworks:wither
> (sim cost 2560 FE/t, Prediction Matrix input, end_prediction base drop; one fabricator
> row, nether_star x1). 60 unit tests; in game a self-aware wither model ran inference
> twice (the chamber recharged to its 2,000,000 cap first, FE fell by exactly 239 x 2560 =
> 611840 each run), banking end_prediction, and its predictions fabricated nether_star
> (row 0, the only row; x1 then x2 in the merged stack) while the wither_skeleton rows and
> every earlier output stayed unchanged, with the inverted SELFTEST leg failing as
> required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the
> Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take **enderman**
(jar `data/hostilenetworks/data_models/enderman.json`: `variants` = eighteen
`endermanoverhaul:*` ids (not carried: attunement stays blocked), `sim_cost` 512,
Prediction Matrix input, `end_prediction` base drop x1, two non-optional fabricator rows
`minecraft:ender_pearl` x16 and `minecraft:end_crystal` x1; the `evilcraft:ender_tear` x4
and `reliquary:nebulous_heart` x2 rows are optional and stay excluded; re-derive all
values from the jar at the gate, do not copy blindly). Tier fit: `machines` - one
built-in table row in `runtime.rs` (`MODELS`), no new content, the same
chamber/fabricator assertions (sim_cost 512, so FE falls by 239 x 512 = 122368 per run;
the chamber is charged to its 2,000,000 cap first). In-game assertion: a self-aware
enderman model (`modelset ... 1254 hostilenetworks:enderman`, readout exact including
`model hostilenetworks:enderman, tier self_aware, data 1254`) runs inference twice (FE
-239x512 exactly each), the base-drop slot is read first (it holds the wither runs'
end_prediction x2 - same item, so it merges instead of being emptied: assert
`base_before + row + 1`), the runs bank end_prediction, and its two predictions
fabricate `ender_pearl` x16 (row 0) and `end_crystal` x1 (row 1) while the wither rows
and every earlier output stay unchanged (two output stacks move to the inventory first:
the 4x4 grid is full), and SELFTEST inversion still exits 1 naming the observed slots.

## Slice - enderman model row (0.2.33, 2026-12-19)

Gap 3 continues (the "other entity and block models" line): the thirty-first model,
`hostilenetworks:enderman`. Carried: `sim_cost` 512, Prediction Matrix input,
`end_prediction` base drop x1, two non-optional fabricator rows
`minecraft:ender_pearl` x16 (row 0) and `minecraft:end_crystal` x1 (row 1). The
eighteen `endermanoverhaul:*` `variants` are not carried (attunement stays
blocked) and the `evilcraft:ender_tear` x4 / `reliquary:nebulous_heart` x2 rows are
`optional` upstream, left out as with the zombie.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/enderman.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): L2 entity `minecraft:enderman`, L3-22 eighteen `variants`
(`endermanoverhaul:*`), L23 `name_color`, L24-26 `display` (scale 0.75),
L27 `sim_cost` 512, L28-30 input `hostilenetworks:prediction_matrix`,
L31-33 base drop `hostilenetworks:end_prediction` (no count field = x1),
L34 trivia, L35-54 four fabricator rows: `minecraft:ender_pearl` x16,
`minecraft:end_crystal` x1, and the two `optional` ones named above. No
`neoforge:conditions`. The jar carries 77 data-model JSONs; 31 are carried now.

Gate evidence (re-verified this dispatch): `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never an
Add"), manifest 0.2.32 at pin `7ec3f5b`, delivered package 80,988 B sha256
`7bfc31be…568d`, registry `main` entry head **0.2.28**, open PR **#2890**
(title `Update hostilenetworks 0.2.32`, branch `submit/hostilenetworks-0.2.29`,
state OPEN, `mergedAt` null), and 0.2.33 unused everywhere.

What changed:
- `src/runtime.rs`: the `ENDERMAN` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move); the table test
  `the_enderman_model_carries_upstreams_table` (name "Enderman", sim_cost 512,
  matrix input, `end_prediction` x1 base drop, exactly two fab rows
  ender_pearl x16 and end_crystal x1 and no third).
- `tools/e2e.sh`: phase 39 - the base-drop slot is **not** emptied: it holds
  the wither runs' `end_prediction` x2 and an enderman run banks the same item,
  so it merges (the phase asserts the x2 premise, then `base_before + row + 1`
  after each run). The chamber is charged back to its 2,000,000 cap first (two
  runs at 512 FE/t need 244,736 FE). A self-aware enderman model (1254 data)
  runs inference twice: FE reads `2000000 -> 1877632 -> 1755264`, exactly
  122,368 less each run (239 x 512), while the base slot reads `x3` then `x4`.
  Each prediction is carried with the held-stack discipline
  (`putenderman0/1: Put hostilenetworks:prediction x1 in slot 0`) and
  fabricates its row: `ender_pearl x16` (row 0) and `end_crystal x1` (row 1).
  Two output stacks (bone x24, coal x32) are parked in the player inventory
  first because the 4x4 grid is full, and the inventory is cleared before that
  so `select hostilenetworks:prediction` still reaches the hotbar - the
  mooshroom phase's measured trap. The PASS summary line gained the enderman
  clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.32 -> 0.2.33. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50424164858** (GitHub hosted; `ROUTE_DECISION backend=github kind=full
  runner_label=ubuntu-24.04`): fmt `EXIT:0`, 61 tests ran, the designed failure
  `the_enderman_model_carries_upstreams_table ... FAILED` (`enderman is carried`),
  `test result: FAILED. 60 passed; 1 failed`, unit `EXIT:101`; e2e skipped by the
  `needs: ladder` gate.
- GREEN run **50425790396** (GitHub hosted; same ROUTE_DECISION shape):
  conclusion **success**, fmt/clippy `EXIT:0` (0 warnings), unit **61 passed**
  `EXIT:0`, `BUILD_CMP=identical` (81,191 B, both builds
  `a35fc421…071e`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS`
  + `EXIT:0`, SELFTEST `EXIT:1`.

In-game enderman leg (mirrored `run-50425790396/e2e-human.log`):
`enderman model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1,
mode inference, fail input, model hostilenetworks:enderman, tier self_aware,
data 1254, slots [hostilenetworks:data_model x1, hostilenetworks:end_prediction
x2]`; runs 0-1 read `1877632` and `1755264` FE - exactly 122,368 less each run
(239 x 512) - with the base slot at `end_prediction x3`, `x4`;
`putenderman0/1: Put hostilenetworks:prediction x1 in slot 0`; the fabricator
reads `… minecraft:ender_pearl x16 …` (row 0) then `… minecraft:end_crystal x1 …`
(row 1), and the final `has` lines are `minecraft:ender_pearl x16: ok`,
`minecraft:end_crystal x1: ok`, the wither_skeleton rows and every earlier
output unchanged (the bone and coal stacks parked in the inventory are asserted
there). SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":
"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 69994bc5e446b0a68d0c427ea541209011e1f860a5d2c98bf2089a5fcef92537, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50425790396`
artifact, mirrored to `../_shared/evidence/hostilenetworks/shots-50425790396/`)
shows the Simulation Chamber's own screen rendered - the title "Simulation
Chamber", the four slot boxes with their items, `1969408 / 2000000 FE`,
`240/240 ticks (inference)`, `Predictions this run: 1`, the inventory grid and
hotbar, and the chat readout behind it (`self_aware, data 1254`, the base-drop
and prediction items) - matching the parsed menu slots / FE / runtime / tier-data
assertions of the same leg (the zombie run: 239 x 128 = 30,592 FE spent).
Read-open by the agent, then deleted locally; `shots-verdict.txt` and
`shots-manifest.txt` are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`),
and deployed by `gh-slice.sh mirror` to the port root: **81,191 B**, sha256
`a35fc42187397b9ad7efb28109789977f1b890aa31235e0c5ac9cdd46de071eb`, version-inside
0.2.33 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build
7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local
build ran (hosted-only ladder ruling 2026-12-17). `README.md` is kept at the
author repository's bytes: the hosted package embeds the branch README and
`verify-sdk-package` refuses a tree that differs from it, so this section,
`CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - enderman tested (unit table
test + e2e phase 39 above) beside zombie, skeleton, creeper, spider, drowned,
phantom, slime, cow, squid, pig, breeze, chicken, cod, witch, glow_squid,
mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear, guardian,
elder_guardian, rabbit, blaze, magma_cube, ghast, shulker, wither_skeleton and
wither; the remaining 46 of the jar's 77 data-model rows remain not ported.
Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row.

## Upstream defects fixed (0.2.33)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.33 (2026-12-19)

> **0.2.33 - the enderman model.** Gains a thirty-first data model,
> hostilenetworks:enderman (sim cost 512 FE/t, Prediction Matrix input, end_prediction
> base drop; two fabricator rows, ender_pearl x16 and end_crystal x1). 61 unit tests;
> in game a self-aware enderman model ran inference twice (the chamber recharged to its
> 2,000,000 cap first, FE fell by exactly 239 x 512 = 122368 each run), merging into the
> base-drop slot that already held the wither runs' end_prediction x2 (asserted
> base_before + row + 1), and its predictions fabricated ender_pearl x16 (row 0) and
> end_crystal x1 (row 1) while the wither rows and every earlier output stayed unchanged,
> with the inverted SELFTEST leg failing as required. Still not ported: kill-driven model
> data, attunement (still blocked(no-player-handle-on-entity-interact) at this pin), the
> remaining models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take **ender_dragon**
(jar `data/hostilenetworks/data_models/ender_dragon.json`: no `variants`, `sim_cost` 4096,
Prediction Matrix input, `end_prediction` base drop x1, two non-optional fabricator rows
`minecraft:dragon_breath` x16 and `minecraft:dragon_egg` x1; no optional row; re-derive all
values from the jar at the gate, do not copy blindly). Tier fit: `machines` - one built-in
table row in `runtime.rs` (`MODELS`), no new content, the same chamber/fabricator assertions
(sim_cost 4096, so FE falls by 239 x 4096 = 978944 per run; the chamber is charged to its
2,000,000 cap first, which still holds exactly two runs). In-game assertion: a self-aware
ender_dragon model (`modelset ... 1254 hostilenetworks:ender_dragon`, readout exact including
`model hostilenetworks:ender_dragon, tier self_aware, data 1254`) runs inference twice (FE
2000000 -> 1021056 -> 42112 exactly), the base-drop slot is read first (it holds the enderman
runs' end_prediction x4 - same item, so it merges: assert `base_before + row + 1`), and its two
predictions fabricate `dragon_breath` x16 (row 0) and `dragon_egg` x1 (row 1) while the
enderman rows and every earlier output stay unchanged (two output stacks move to the inventory
first: the 4x4 grid is full), and SELFTEST inversion still exits 1 naming the observed slots.

## Slice - ender_dragon model row (0.2.34, 2026-12-19)

Gap 3 continues (the "other entity and block models" line): the thirty-second model,
`hostilenetworks:ender_dragon`. Carried: `sim_cost` 4096, Prediction Matrix input,
`end_prediction` base drop x1, two non-optional fabricator rows `minecraft:dragon_breath`
x16 (row 0) and `minecraft:dragon_egg` x1 (row 1). No optional row upstream and
`variants` is empty, so the two rows are the whole model.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/ender_dragon.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:ender_dragon`, L3 `variants: []`, L4 `name_color`, L5-8 `display`
(y_offset 0.5, scale 0.25), L9 `sim_cost` 4096, L10-12 input
`hostilenetworks:prediction_matrix`, L13-15 base drop `hostilenetworks:end_prediction`
(no count field = x1), L16 trivia, L17-26 two fabricator rows `minecraft:dragon_breath`
x16 and `minecraft:dragon_egg` x1. No `neoforge:conditions`, no variant.
The jar carries 77 data-model JSONs; 32 are carried now.

Gate evidence (`../_shared/evidence/hostilenetworks-ender_dragon/gate.log`):
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported -
a continuation slice), manifest 0.2.33 at pin `7ec3f5b`, delivered package 81,191 B sha256
`a35fc421…071e`, registry `main` entry head **0.2.28**, open PR **#2890** (`Update
hostilenetworks 0.2.33`, branch `submit/hostilenetworks-0.2.29`, state OPEN, mergedAt
null), and 0.2.34 unused everywhere.

What changed:
- `src/runtime.rs`: the `ENDER_DRAGON` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move); the table test
  `the_ender_dragon_model_carries_upstreams_table` (name "Ender Dragon", sim_cost 4096,
  matrix input, `end_prediction` x1 base drop, exactly two fab rows dragon_breath x16 and
  dragon_egg x1 and no third).
- `tools/e2e.sh`: phase 40 - the base-drop slot is **not** emptied: it holds the enderman
  runs' `end_prediction` x4 and an ender_dragon run banks the same item, so it merges (the
  phase asserts the x4 premise, then `base_before + row + 1` after each run). The chamber
  is charged back to its 2,000,000 cap first (two runs at 4096 FE/t need 1,957,888 FE).
  A self-aware ender_dragon model (1254 data) runs inference twice: FE reads
  `2000000 -> 1021056 -> 42112`, exactly 978,944 less each run (239 x 4096), while the
  base slot reads `x5` then `x6`. Each prediction is carried with the held-stack
  discipline (`putenderdragon0/1: Put hostilenetworks:prediction x1 in slot 0`) and
  fabricates its row: `dragon_breath x16` (row 0) and `dragon_egg x1` (row 1). Two output
  stacks (ender_pearl x16, end_crystal x1) are parked in the player inventory first because
  the 4x4 grid is full, and the inventory is cleared before that so
  `select hostilenetworks:prediction` still reaches the hotbar - the mooshroom phase's
  measured trap. The PASS summary line gained the ender_dragon clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.33 -> 0.2.34. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50437547582** (Groundbox; `ROUTE_DECISION backend=groundbox kind=full
  runner_label=groundbox-2vcpu-ubuntu-2404`): fmt `EXIT:0`, 62 tests ran, the designed
  failure `the_ender_dragon_model_carries_upstreams_table ... FAILED` (`ender_dragon is
  carried`), `test result: FAILED. 61 passed; 1 failed`, unit `EXIT:101`; e2e skipped by
  the `needs: ladder` gate.
- GREEN run **50438263960** (Groundbox; same ROUTE_DECISION shape): conclusion
  **success**, fmt/clippy `EXIT:0` (0 warnings), unit **62 passed** `EXIT:0`,
  `BUILD_CMP=identical` (81,390 B, both builds
  `590777dcee074b810e1c029b2217541ed42067808c898a984b6dafb4e7ef2600`), check `EXIT:0`,
  fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`.

In-game ender_dragon leg (mirrored `run-50438263960/e2e-human.log`):
`ender_dragon model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1,
mode inference, fail input, model hostilenetworks:ender_dragon, tier self_aware, data
1254, slots [hostilenetworks:data_model x1, hostilenetworks:end_prediction x4]`; runs 0-1
read `1021056` and `42112` FE - exactly 978,944 less each run (239 x 4096) - with the base
slot at `end_prediction x5`, `x6`; `putenderdragon0/1: Put hostilenetworks:prediction x1
in slot 0`; the fabricator reads `… minecraft:dragon_breath x16 …` (row 0, 62,016 FE) then
`… minecraft:dragon_breath x16, minecraft:dragon_egg x1 …` (row 1, 46,656 FE) - exactly
15,360 FE per fabrication - and the final `has` lines are `minecraft:dragon_breath x16:
ok`, `minecraft:dragon_egg x1: ok`, the enderman rows and every earlier output unchanged
(the ender_pearl and end_crystal stacks parked in the inventory are asserted there).
SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":
"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 5c1cb1fd85d9f5069aeb7cb4b4d083c9ada81606842749a61df7dc358b43b129, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50438263960` artifact, mirrored
to `../_shared/evidence/hostilenetworks/shots-50438263960/`) shows the Simulation Chamber's
own screen rendered - the title "Simulation Chamber", the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`,
`fail input`, the inventory grid and hotbar, and the chat readout behind it
(`self_aware, data 1254`, the base-drop and prediction items) - matching the parsed menu
slots / FE / runtime / tier-data assertions of the same leg (the zombie run: 239 x 128 =
30,592 FE spent). Read-open by the agent, then deleted locally; `shots-verdict.txt` and
`shots-manifest.txt` are the text record.

CI: backend=groundbox (ROUTE_DECISION backend=groundbox kind=full runner_label=groundbox-2vcpu-ubuntu-2404); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`),
and deployed by `gh-slice.sh mirror` to the port root: **81,390 B**, sha256
`590777dcee074b810e1c029b2217541ed42067808c898a984b6dafb4e7ef2600`, version-inside
0.2.34 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build
7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build
ran (hosted-only ladder ruling 2026-12-17). `README.md` is kept at the author
repository's bytes: the hosted package embeds the branch README and
`verify-sdk-package` refuses a tree that differs from it, so this section,
`CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - ender_dragon tested (unit table
test + e2e phase 40 above) beside zombie, skeleton, creeper, spider, drowned,
phantom, slime, cow, squid, pig, breeze, chicken, cod, witch, glow_squid,
mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear, guardian,
elder_guardian, rabbit, blaze, magma_cube, ghast, shulker, wither_skeleton,
wither and enderman; the remaining 45 of the jar's 77 data-model rows remain not
ported. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row.

## Upstream defects fixed (0.2.34)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.34 (2026-12-19)

> **0.2.34 - the ender_dragon model.** Gains a thirty-second data model,
> hostilenetworks:ender_dragon (sim cost 4096 FE/t, Prediction Matrix input, end_prediction
> base drop; two fabricator rows, dragon_breath x16 and dragon_egg x1 - no optional row
> upstream). 62 unit tests; in game a self-aware ender_dragon model ran inference twice (the
> chamber recharged to its 2,000,000 cap first, FE fell by exactly 239 x 4096 = 978944 each
> run), merging into the base-drop slot that already held the enderman runs' end_prediction
> x4 (asserted base_before + row + 1), and its predictions fabricated dragon_breath x16
> (row 0) and dragon_egg x1 (row 1) while the enderman rows and every earlier output stayed
> unchanged, with the inverted SELFTEST leg failing as required. Still not ported:
> kill-driven model data, attunement (still blocked(no-player-handle-on-entity-interact) at
> this pin), the remaining models, the Deep Learner, the Data Center, Queue and redstone
> modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take **warden**
(jar `data/hostilenetworks/data_models/warden.json`: `variants: []`, `sim_cost` 2560,
Prediction Matrix input, `end_prediction` base drop x1, five fabricator rows of which
three are `optional` (`deeperdarker:heart_of_the_deep`, `deeperdarker:warden_carapace`,
`apothic_enchanting:warden_tendril` - excluded, their mods are not carried) and the two
non-optional ones are `minecraft:echo_shard` x2 and `minecraft:sculk_catalyst` x4;
re-derive all values from the jar at the gate, do not copy blindly). Tier fit: `machines` -
one built-in table row in `runtime.rs` (`MODELS`), no new content, the same
chamber/fabricator assertions (sim_cost 2560, so FE falls by 239 x 2560 = 611840 per run;
the chamber is charged to its 2,000,000 cap first, which holds three runs). In-game
assertion: a self-aware warden model (`modelset ... 1254 hostilenetworks:warden`, readout
exact including `model hostilenetworks:warden, tier self_aware, data 1254`) runs inference
twice (FE -239x2560 exactly each), the base-drop slot is read first (it holds the
ender_dragon runs' end_prediction x6 - same item, so it merges: assert
`base_before + row + 1`), and its two predictions fabricate `echo_shard` x2 (row 0) and
`sculk_catalyst` x4 (row 1) while the ender_dragon rows and every earlier output stay
unchanged (two output stacks move to the inventory first: the 4x4 grid is full), and
SELFTEST inversion still exits 1 naming the observed slots.

## Slice - warden model row (0.2.35, 2026-12-19)

Gap 3 continues (the "other entity and block models" line): the thirty-third model,
`hostilenetworks:warden`. Carried: `sim_cost` 2560, Prediction Matrix input,
`end_prediction` base drop x1, and two non-optional fabricator rows
`minecraft:echo_shard` x2 (row 0) and `minecraft:sculk_catalyst` x4 (row 1). The
`deeperdarker:heart_of_the_deep` x1, `deeperdarker:warden_carapace` x1 and
`apothic_enchanting:warden_tendril` x1 rows are `optional` upstream, left out as with the
zombie (their mods are not carried); `variants` is empty, so the two rows are the whole model.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/warden.json` in `HostileNeuralNetworks-1.21.1-6.5.1.jar`
(sha1 `5e5db7d3…31b4` = the pack record): L2 entity `minecraft:warden`, L3 `variants: []`,
L4 `name_color`, L5-8 `display` (y_offset -0.15, scale 0.65), L9 `sim_cost` 2560, L10-12
input `hostilenetworks:prediction_matrix`, L13-16 base drop `hostilenetworks:end_prediction`
`count` 1, L17 trivia, L18-42 five fabricator rows: the three `optional` ones named above,
then `minecraft:echo_shard` x2 and `minecraft:sculk_catalyst` x4. No
`neoforge:conditions`. The jar carries 77 data-model JSONs; 33 are carried now.

Gate evidence: `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported - a
continuation slice), manifest 0.2.34 at pin `7ec3f5b`, delivered package 81,390 B sha256
`590777dc…2600`, registry `main` entry head **0.2.28**, open PR **#2890** (`Update
hostilenetworks 0.2.34`, branch `submit/hostilenetworks-0.2.29`, state OPEN, mergedAt
null), and 0.2.35 unused everywhere.

What changed:
- `src/runtime.rs`: the `WARDEN` const and its `MODELS` entry (appended last, so the
  saved model indices of existing worlds do not move); the table test
  `the_warden_model_carries_upstreams_table` (name "Warden", sim_cost 2560, matrix
  input, `end_prediction` x1 base drop, exactly two fab rows echo_shard x2 /
  sculk_catalyst x4 and no third).
- `tools/e2e.sh`: phase 41 - the base-drop slot is **not** emptied: it holds the
  ender_dragon runs' `end_prediction` x6 and a warden run banks the same item, so it
  merges (the phase asserts the x6 premise, then `base_before + row + 1` after each run).
  The chamber is charged back to its 2,000,000 cap first (two runs at 2560 FE/t need
  1,223,680 FE). A self-aware warden model (1254 data) runs inference twice: FE reads
  `2000000 -> 1388160 -> 776320`, exactly 611,840 less each run (239 x 2560), while the
  base slot reads `x7` then `x8`. Each prediction is carried with the held-stack
  discipline (`putwarden0/1: Put hostilenetworks:prediction x1 in slot 0`) and fabricates
  its row: `echo_shard x2` (row 0) and `sculk_catalyst x4` (row 1). Two output stacks
  (porkchop x32, rabbit_hide x32) are parked in the player inventory first because the
  4x4 grid is full, and the inventory is cleared before that so
  `select hostilenetworks:prediction` still reaches the hotbar - the mooshroom phase's
  measured trap. The PASS summary line gained the warden clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.34 -> 0.2.35. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50457670826** (GitHub hosted; push-triggered by the `prepare` push on
  `test/github-actions-hostilenetworks`, ubuntu-24.04): fmt `EXIT:0`, 63 tests ran, the
  designed failure `the_warden_model_carries_upstreams_table ... FAILED` (`warden is
  carried`), `test result: FAILED. 62 passed; 1 failed`, unit `EXIT:101`; e2e skipped by
  the `needs: ladder` gate.
- GREEN run **50459165699** (GitHub hosted; push-triggered, ubuntu-24.04): conclusion
  **success**, fmt/clippy `EXIT:0` (0 warnings), unit **63 passed** `EXIT:0`,
  `BUILD_CMP=identical` (81,652 B, both builds `b0741cb2…a0a2`), check `EXIT:0`, fits
  `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`.
- Dispatch note: `workflow_dispatch` was admission-refused on GitHub (queue backlog) and
  on Groundbox (capacity), and CircleCI's token answered HTTP 403; the `prepare` push run
  carried both the RED and the GREEN evidence (the two dispatched duplicates were
  cancelled by the workflow's own concurrency group / by hand, never used as evidence).

In-game warden leg (mirrored `run-50459165699/e2e-human.log`):
`warden model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:warden, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:end_prediction x6]`; runs 0-1 read
`1388160` and `776320` FE - exactly 611,840 less each run (239 x 2560) - with the base
slot at `end_prediction x7`, `x8`; `putwarden0/1: Put hostilenetworks:prediction x1 in
slot 0`; the fabricator after row 0 reads `… minecraft:echo_shard x2 …` and after row 1
`… minecraft:echo_shard x2, …, minecraft:sculk_catalyst x4 …`, and the final `has` lines
are `minecraft:echo_shard x2: ok`, `minecraft:sculk_catalyst x4: ok`, the ender_dragon
rows (`dragon_breath x16`, `dragon_egg x1`) and every earlier output unchanged (the
porkchop and rabbit_hide stacks parked in the inventory are asserted there). SELFTEST
leg (`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at
20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 c832aa127708cfc15d896fd0646b45e51dc39c73476ebe8b41965cf9731d1a0e, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50459165699` artifact, mirrored
to `../_shared/evidence/hostilenetworks/shots-50459165699/`) shows the Simulation Chamber's
own screen rendered - the title "Simulation Chamber", the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, `fail
input`, the inventory grid and hotbar, and the chat readout behind it (`self_aware, data
1254`, the base-drop and prediction items) - matching the parsed menu slots / FE / runtime /
tier-data assertions of the same leg (the zombie run: 239 x 128 = 30,592 FE spent).
Read-open by the agent, then deleted locally; `shots-verdict.txt` and `shots-manifest.txt`
are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; run 50459165699 is the prepare push-triggered run that carried the slice, after workflow_dispatch admission refusals on queue backlog); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`),
deployed by `gh-slice.sh mirror` to the port root: **81,652 B**, sha256
`b0741cb20d29beab2c75747ebcb7227aa88e071a3a454c3cdf9c53cc08f7a0a2`, version-inside 0.2.35
at `7ec3f5b`, 84 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build
7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build
ran (hosted-only ladder ruling 2026-12-17). `README.md` is kept at the author
repository's bytes: the hosted package embeds the branch README and
`verify-sdk-package` refuses a tree that differs from it, so this section, `CONTENT.md`
and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - warden tested (unit table test + e2e
phase 41 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem,
evoker, vindicator, polar_bear, guardian, elder_guardian, rabbit, blaze, magma_cube,
ghast, shulker, wither_skeleton, wither, enderman and ender_dragon; the remaining 44 of
the jar's 77 data-model rows remain not ported. Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row.

## Upstream defects fixed (0.2.35)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.35 (2026-12-19)

> **0.2.35 - the warden model.** Gains a thirty-third data model,
> hostilenetworks:warden (sim cost 2560 FE/t, Prediction Matrix input, end_prediction
> base drop; two fabricator rows, echo_shard x2 and sculk_catalyst x4 - the deeperdarker
> and apothic_enchanting rows are optional upstream and stay excluded). 63 unit tests;
> in game a self-aware warden model ran inference twice (the chamber recharged to its
> 2,000,000 cap first, FE fell by exactly 239 x 2560 = 611840 each run), merging into the
> base-drop slot that already held the ender_dragon runs' end_prediction x6 (asserted
> base_before + row + 1), and its predictions fabricated echo_shard x2 (row 0) and
> sculk_catalyst x4 (row 1) while the ender_dragon rows and every earlier output stayed
> unchanged, with the inverted SELFTEST leg failing as required. Still not ported:
> kill-driven model data, attunement (still blocked(no-player-handle-on-entity-interact)
> at this pin), the remaining models, the Deep Learner, the Data Center, Queue and
> redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**zombified_piglin** (jar `data/hostilenetworks/data_models/zombified_piglin.json`: one
`minecraft:piglin` variant (not carried: attunement stays blocked), `sim_cost` 256,
Prediction Matrix input, `nether_prediction` base drop (no count field = x1), two
non-optional fabricator rows `minecraft:rotten_flesh` x64 and `minecraft:gold_ingot` x8;
re-derive all values from the jar at the gate, do not copy blindly). Tier fit: `machines` -
one built-in table row in `runtime.rs` (`MODELS`), no new content, the same
chamber/fabricator assertions (sim_cost 256, so FE falls by 239 x 256 = 61184 per run; the
chamber is charged to its 2,000,000 cap first). In-game assertion: a self-aware
zombified_piglin model (`modelset ... 1254 hostilenetworks:zombified_piglin`, readout exact
including `model hostilenetworks:zombified_piglin, tier self_aware, data 1254`) runs
inference twice (FE -239x256 exactly each), the base-drop slot is emptied first (it holds
the warden runs' end_prediction x8, a different item than nether_prediction), the runs bank
nether_prediction (x1, x2), and its two predictions fabricate `rotten_flesh` x64 (row 0)
and `gold_ingot` x8 (row 1) while the warden rows and every earlier output stay unchanged
(two output stacks move to the inventory first: the 4x4 grid is full), and SELFTEST
inversion still exits 1 naming the observed slots.

## Slice - zombified_piglin model row (0.2.36, 2026-12-19)

Gap 3 continues (the "other entity and block models" line): the thirty-fourth model,
`hostilenetworks:zombified_piglin`. Carried: `sim_cost` 256, Prediction Matrix input,
`nether_prediction` base drop x1, two non-optional fabricator rows `minecraft:rotten_flesh`
x64 (row 0) and `minecraft:gold_ingot` x8 (row 1). Its one `minecraft:piglin` variant is not
carried (attunement stays blocked), so the two rows are the whole model.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/zombified_piglin.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record): L2
entity `minecraft:zombified_piglin`, L3-5 `variants: ["minecraft:piglin"]`, L6
`name_color`, L7 `display`, L8 `sim_cost` 256, L9-11 input
`hostilenetworks:prediction_matrix`, L12-14 base drop `hostilenetworks:nether_prediction`
(no count field = x1), L15 trivia, L16-25 two fabricator rows `minecraft:rotten_flesh` x64
and `minecraft:gold_ingot` x8. No `neoforge:conditions`, no `optional` row. The jar
carries 77 data-model JSONs; 34 are carried now.

Gate evidence `../_shared/evidence/hostilenetworks-zombified_piglin/gate.log`:
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported - a
continuation slice), manifest 0.2.35 at pin `7ec3f5b`, delivered package 81,652 B sha256
`b0741cb2…a0a2`, registry `main` entry head **0.2.28** (`591b820a…22f6`), open PR
**#2890** (`Update hostilenetworks 0.2.35`, branch `submit/hostilenetworks-0.2.29`,
state OPEN, mergedAt null), 0.2.36 unused everywhere, and no live hosted run for the
port (one writer). No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `ZOMBIFIED_PIGLIN` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move); the table test
  `the_zombified_piglin_model_carries_upstreams_table` (name "Zombified Piglin", sim_cost
  256, matrix input, `nether_prediction` x1 base drop, exactly two fab rows
  rotten_flesh x64 / gold_ingot x8 and no third).
- `tools/e2e.sh`: phase 42 - the chamber's base-drop slot is emptied first (it holds the
  warden runs' end_prediction x8, a different item than nether_prediction) and the
  chamber is charged back to its 2,000,000 cap first. A self-aware zombified_piglin
  model (1254 data) runs inference twice: FE reads `2000000 -> 1938816 -> 1877632`,
  exactly 61,184 less each run (239 x 256), while the base slot banks
  `nether_prediction x1` then `x2`. Each prediction is carried with the held-stack
  discipline (`putzombified0/1: Put hostilenetworks:prediction x1 in slot 0`) and
  fabricates its row: `rotten_flesh x64` (row 0) and `gold_ingot x8` (row 1). Two
  stacks (blaze_rod x16, ink_sac x32) are parked in the player inventory first because
  the 4x4 grid is full, and the fabricator is charged to its 1,000,000 cap first (it
  held 14,400 FE - less than one fabrication's 15,360). The inventory is cleared
  before the parking so `select hostilenetworks:prediction` still reaches the hotbar -
  the mooshroom phase's measured trap. The PASS summary line gained the zombified_piglin
  clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.35 -> 0.2.36. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50464758404** (GitHub hosted, push-triggered by `prepare`;
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`): fmt `EXIT:0`,
  64 tests ran, the designed failure
  `the_zombified_piglin_model_carries_upstreams_table ... FAILED` (`zombified_piglin is
  carried`, runtime.rs:2013:55), `test result: FAILED. 63 passed; 1 failed`, unit
  `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **50476531387** (GitHub hosted, push-triggered; `ROUTE_DECISION backend=github
  kind=full runner_label=ubuntu-24.04`): conclusion **success**, fmt/clippy `EXIT:0` (0
  warnings), unit **64 passed** `EXIT:0`, `BUILD_CMP=identical` (81,829 B, both builds
  `1d84090d…dfb5`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` +
  `EXIT:0`, SELFTEST `EXIT:1`.
- Attempts on the way, recorded not hidden: **50465974264** failed at `cargo fmt --check`
  (the two-entry `fab_drops` array fits one line; fixed by hand from the hosted diff);
  **50466856090** had a green ladder and package (81,829 B `1d84090d…`) but its e2e failed
  because the phase tried to park a `rotten_flesh` stack that an earlier phase had
  already moved out of the fabricator (`FAIL: no minecraft:rotten_flesh stack in the
  fabricator to free`); **50470845794** failed in e2e because the fabricator held 14,400
  FE, less than one fabrication's 15,360 (`fail energy`, runtime 56), so the phase now
  charges it to its cap. Runs **50470845794** and **50476531387** were each marked
  `queued-stalled` by the queue-age watchdog while waiting for a hosted runner (a
  routing state, not a run failure); the watcher was restarted on the same run id.

In-game zombified_piglin leg (mirrored `run-50476531387/e2e-human.log`):
`zombified_piglin model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1,
mode inference, fail input, model hostilenetworks:zombified_piglin, tier self_aware, data
1254, slots [hostilenetworks:data_model x1]`; `after the zombified_piglin run 0: …
1938816 FE … slots [hostilenetworks:data_model x1, hostilenetworks:nether_prediction x1,
hostilenetworks:prediction x1]` and `after the zombified_piglin run 1: … 1877632 FE …
hostilenetworks:nether_prediction x2, hostilenetworks:prediction x1` - exactly 61,184
less each run (239 x 256); `putzombified0/1: Put hostilenetworks:prediction x1 in slot
0`; `after fabricating zombified_piglin row 0: Loot Fabricator: 984640 FE, … slots
[minecraft:rotten_flesh x64, …]` and after row 1 `… minecraft:gold_ingot x8 …` with the
warden rows and every earlier output unchanged (the blaze_rod and ink_sac stacks parked
in the inventory are asserted there). SELFTEST leg (`e2e-selftest.log`): `FAIL: expected
1 x hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":
"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 6bb193a0f8b98c23d256d55008830f3a29791134ab8b82280fb6c9c88da41d5c, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50476531387` artifact, mirrored
to `../_shared/evidence/hostilenetworks/shots-50476531387/`) shows the Simulation Chamber's
own screen rendered - the title "Simulation Chamber", the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, the
inventory grid and hotbar, and the chat readout behind it (`self_aware, data 1254`, the
base-drop and prediction items) - matching the parsed menu slots / FE / runtime / tier-data
assertions of the same leg (the zombie run: 239 x 128 = 30,592 FE spent). Read-open by the
agent, then deleted locally; the manifest and this hash line are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **81,829 B**, sha256
`1d84090d5b70dc24b397a540c1990be469a2d041e47f3d7d8fc3de711beddfb5`, version-inside 0.2.36
at `7ec3f5b`, 84 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build
7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` is kept at the author repository's
bytes: the hosted package embeds the branch README and `verify-sdk-package` refuses a tree
that differs from it, so this section, `CONTENT.md` and `RECEIPT.md` carry the accurate
counts.

Coverage delta: gap-3 family row "other models" - zombified_piglin tested (unit table test +
e2e phase 42 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem,
evoker, vindicator, polar_bear, guardian, elder_guardian, rabbit, blaze, magma_cube, ghast,
shulker, wither_skeleton, wither, enderman, ender_dragon and warden; the remaining 43 of the
jar's 77 data-model rows remain not ported. Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in this
row.

## Upstream defects fixed (0.2.36)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.36 (2026-12-19)

> **0.2.36 - the zombified_piglin model.** Gains a thirty-fourth data model,
> hostilenetworks:zombified_piglin (sim cost 256 FE/t, Prediction Matrix input,
> nether_prediction base drop; two fabricator rows, rotten_flesh x64 and gold_ingot x8 -
> its minecraft:piglin variant is not carried, so attunement stays blocked but the two
> rows are the whole model). 64 unit tests; in game a self-aware zombified_piglin model
> ran inference twice (the chamber recharged to its 2,000,000 cap first, FE fell by
> exactly 239 x 256 = 61184 each run), the base-drop slot emptied first (the warden runs'
> end_prediction cannot merge with nether_prediction), the runs banked
> nether_prediction, and its predictions fabricated rotten_flesh x64 (row 0) and
> gold_ingot x8 (row 1) while the warden rows and every earlier output stayed unchanged,
> with the inverted SELFTEST leg failing as required. Still not ported: kill-driven model
> data, attunement (still blocked(no-player-handle-on-entity-interact) at this pin), the
> remaining models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take **hoglin**
(jar `data/hostilenetworks/data_models/hoglin.json`: `variants: [minecraft:zoglin]` (not
carried: attunement stays blocked), `sim_cost` 256, Prediction Matrix input,
`nether_prediction` base drop x1, two non-optional fabricator rows `minecraft:porkchop`
x32 and `minecraft:leather` x16; no optional row; re-derive all values from the jar at the
gate, do not copy blindly). Tier fit: `machines` - one built-in table row in `runtime.rs`
(`MODELS`), no new content, the same chamber/fabricator assertions (sim_cost 256, so FE
falls by 239 x 256 = 61184 per run; the chamber is charged to its 2,000,000 cap first).
In-game assertion: a self-aware hoglin model (`modelset ... 1254 hostilenetworks:hoglin`,
readout exact including `model hostilenetworks:hoglin, tier self_aware, data 1254`) runs
inference twice (FE -239x256 exactly each), the base-drop slot is read first (it holds the
zombified_piglin runs' nether_prediction x2 - same item, so it merges: assert
`base_before + row + 1`), and its two predictions fabricate `porkchop` x32 (row 0) and
`leather` x16 (row 1) while the zombified_piglin rows and every earlier output stay
unchanged (two output stacks move to the inventory first: the 4x4 grid is full), and
SELFTEST inversion still exits 1 naming the observed slots.

## Slice - hoglin model row (0.2.37, 2026-12-19)

Gap 3 continues (the "other entity and block models" line): the thirty-fifth model,
`hostilenetworks:hoglin`. Carried: `sim_cost` 256, Prediction Matrix input,
`nether_prediction` base drop x1, two non-optional fabricator rows `minecraft:porkchop`
x32 (row 0) and `minecraft:leather` x16 (row 1). Its one `minecraft:zoglin` variant is not
carried (attunement stays blocked) and there is no optional row upstream, so the two rows
are the whole model.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/hoglin.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:hoglin`, L3-5 `variants: ["minecraft:zoglin"]`, L8 `sim_cost` 256,
L9-11 input `hostilenetworks:prediction_matrix`, L12-15 base drop
`hostilenetworks:nether_prediction` count 1, L17-25 `minecraft:porkchop` x32 and
`minecraft:leather` x16. No `neoforge:conditions`, no `optional` row. The jar carries 77
data-model JSONs; 35 are carried now.

Gate evidence `../_shared/evidence/hostilenetworks-topup/gate-hoglin.log`:
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), manifest 0.2.36 at pin `7ec3f5b`,
delivered package 81,829 B sha256 `1d84090d…dfb5`, registry `main` entry head **0.2.28**
(`591b820a…22f6`), open PR **#2890** (`Update hostilenetworks 0.2.36`, branch
`submit/hostilenetworks-0.2.29`, state OPEN, mergedAt null), 0.2.37 unused everywhere, and
no live hosted run for the port (one writer). No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `HOGLIN` const and its `MODELS` entry (appended last, so the
  saved model indices of existing worlds do not move); the table test
  `the_hoglin_model_carries_upstreams_table` (name "Hoglin", sim_cost 256, matrix
  input, `nether_prediction` x1 base drop, exactly two fab rows porkchop x32 /
  leather x16 and no third).
- `tools/e2e.sh`: phase 43 - the base-drop slot is **not** emptied: it holds the
  zombified_piglin runs' `nether_prediction` x2 and a hoglin run banks the same item, so
  it merges (the phase asserts the x2 premise, then `base_before + row + 1` after each
  run). The chamber is charged back to its 2,000,000 cap first. A self-aware hoglin model
  (1254 data) runs inference twice: FE reads `2000000 -> 1938816 -> 1877632`, exactly
  61,184 less each run (239 x 256), while the base slot reads `x3` then `x4`. Each
  prediction is carried with the held-stack discipline (`puthoglin0/1: Put
  hostilenetworks:prediction x1 in slot 0`) and fabricates its row: `porkchop x32`
  (row 0) and `leather x16` (row 1). Two old stacks (magma_cream x32, slime_block x3) are
  parked in the player inventory first because the 4x4 grid is full, and the inventory is
  cleared before that so `select hostilenetworks:prediction` still reaches the hotbar -
  the mooshroom phase's measured trap. The PASS summary line gained the hoglin clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.36 -> 0.2.37. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50486979675** (GitHub hosted, push-triggered by `prepare`;
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`): fmt `EXIT:0`,
  65 tests ran, the designed failure
  `the_hoglin_model_carries_upstreams_table ... FAILED` (`hoglin is carried`,
  runtime.rs:2049:54), `test result: FAILED. 64 passed; 1 failed`, unit `EXIT:101`; e2e
  skipped by the `needs: ladder` gate.
- GREEN run **50487921014** (GitHub hosted, push-triggered; same ROUTE_DECISION shape):
  conclusion **success**, fmt/clippy `EXIT:0` (0 warnings), unit **65 passed** `EXIT:0`,
  `BUILD_CMP=identical` (81,962 B, both builds
  `1074ee16f3983266f0bcb39e52cdd03b9f6fd53e4f79caf3b53a776cb16f9b88`), check `EXIT:0`,
  fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`.

In-game hoglin leg (mirrored `run-50487921014/e2e-human.log`):
`hoglin model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:hoglin, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:nether_prediction x2]`; runs 0-1 read
`1938816` and `1877632` FE - exactly 61,184 less each run (239 x 256) - with the base slot
at `nether_prediction x3`, `x4`; `puthoglin0/1: Put hostilenetworks:prediction x1 in slot
0`; the fabricator after row 1 reads `[minecraft:rotten_flesh x64, minecraft:dragon_breath
x16, minecraft:dragon_egg x1, minecraft:wither_skeleton_skull x3,
minecraft:prismarine_crystals x8, minecraft:echo_shard x2, minecraft:rabbit x32,
minecraft:porkchop x32, minecraft:leather x16, minecraft:ghast_tear x16,
minecraft:gunpowder x32, minecraft:gold_ingot x8, minecraft:sculk_catalyst x4,
minecraft:shulker_shell x8, minecraft:nether_star x2, minecraft:end_rod x4]` and the final
`has` lines are `minecraft:porkchop x32: ok`, `minecraft:leather x16: ok`, the
zombified_piglin rows and every earlier output unchanged (the magma_cream and slime_block
stacks parked in the inventory are asserted there). SELFTEST leg (`e2e-selftest.log`):
`FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 50f9a7cdcd9049d457168728f034b3130b1a0a55ab26ea073ace86ddd7d7434c, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (from the `e2e-shots-50487921014` artifact, mirrored
to `../_shared/evidence/hostilenetworks/shots-50487921014/`) shows the Simulation Chamber's
own screen rendered - the title "Simulation Chamber", the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, `fail
input`, the inventory grid and hotbar, and the chat readout behind it (`self_aware, data
1254`, the base-drop and prediction items) - matching the parsed menu slots / FE / runtime /
tier-data assertions of the same leg (the zombie run: 239 x 128 = 30,592 FE spent).
Read-open by the agent, then deleted locally; `shots-verdict.txt` and `shots-manifest.txt`
are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **81,962 B**, sha256
`1074ee16f3983266f0bcb39e52cdd03b9f6fd53e4f79caf3b53a776cb16f9b88`, version-inside 0.2.37
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17). `README.md` is kept at the author repository's bytes: the hosted
package embeds the branch README and `verify-sdk-package` refuses a tree that differs from
it, so this section, `CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - hoglin tested (unit table test + e2e
phase 43 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem,
evoker, vindicator, polar_bear, guardian, elder_guardian, rabbit, blaze, magma_cube, ghast,
shulker, wither_skeleton, wither, enderman, ender_dragon, warden and zombified_piglin; the
remaining 42 of the jar's 77 data-model rows remain not ported. Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the `minecraft:zoglin` variant is not carried, so attunement stays blocked).

## Upstream defects fixed (0.2.37)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.37 (2026-12-19)

> **0.2.37 - the hoglin model.** Gains a thirty-fifth data model,
> hostilenetworks:hoglin (sim cost 256 FE/t, Prediction Matrix input, nether_prediction
> base drop; two fabricator rows, porkchop x32 and leather x16 - its minecraft:zoglin
> variant is not carried, so attunement stays blocked but the two rows are the whole
> model). 65 unit tests; in game a self-aware hoglin model ran inference twice (the
> chamber recharged to its 2,000,000 cap first, FE fell by exactly 239 x 256 = 61184 each
> run), merging into the base-drop slot that already held the zombified_piglin runs'
> nether_prediction x2 (asserted base_before + row + 1), and its predictions fabricated
> porkchop x32 (row 0) and leather x16 (row 1) while the zombified_piglin rows and every
> earlier output stayed unchanged, with the inverted SELFTEST leg failing as required.
> Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the
> Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next clean row from the Gaps list line "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take **sheep**
(jar `data/hostilenetworks/data_models/sheep.json`: one `twilightforest:bighorn_sheep`
variant (not carried: attunement stays blocked), `sim_cost` 64, Prediction Matrix input,
`overworld_prediction` base drop x1, **17 non-optional fabricator rows** - the 16 dyed
wools x32 each in table order white, orange, magenta, light_blue, yellow, lime, pink, gray,
light_gray, cyan, purple, blue, brown, green, red, black, then `minecraft:mutton` x32 - and
the `potionsmaster:bezoar` x16 row optional, excluded; re-derive all values from the jar
at the gate, do not copy blindly). Tier fit: `machines` - one built-in table row in
`runtime.rs` (`MODELS`), no new content, the same chamber/fabricator assertions (sim_cost
64, so FE falls by 239 x 64 = 15296 per run). In-game assertion: a self-aware sheep model
(`modelset ... 1254 hostilenetworks:sheep`, readout exact including `model
hostilenetworks:sheep, tier self_aware, data 1254`) runs inference seventeen times (FE
-239x64 exactly each; the chamber is charged to its 2,000,000 cap first, which holds all
seventeen runs at 260,032 FE), the base-drop slot is read first (it holds the hoglin runs'
nether_prediction x4 - same item, so it merges: assert `base_before + row + 1`), and its
predictions fabricate the 16 wools x32 and mutton x32 in row order while every earlier
output is asserted unchanged (the fabricator's 4x4 grid is full, so the rows are
fabricated in batches and the finished ones parked as needed, one prediction per row), and
SELFTEST inversion still exits 1 naming the observed slots.

## Slice - sheep model row (0.2.38, 2026-12-19)

Gap 3 continues (the "other entity and block models" line): the thirty-sixth model,
`hostilenetworks:sheep`. Carried: `sim_cost` 64, Prediction Matrix input,
`overworld_prediction` base drop x1, and **17 non-optional fabricator rows** - the
sixteen dyed wools x32 in the jar's table order (white, orange, magenta, light_blue,
yellow, lime, pink, gray, light_gray, cyan, purple, blue, brown, green, red, black) then
`minecraft:mutton` x32. The `potionsmaster:bezoar` x16 row is `optional` upstream and is
left out (Potions Master is not ported), as with the zombie. The one
`twilightforest:bighorn_sheep` variant is not carried, so attunement stays blocked and
the main `minecraft:sheep` row is the whole model.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/sheep.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2 entity `minecraft:sheep`, L3-5 one variant `twilightforest:bighorn_sheep`, L12
`sim_cost` 64, L13-15 input `hostilenetworks:prediction_matrix`, L16-19 base drop
`hostilenetworks:overworld_prediction` x1, L21-95 the seventeen rows above plus the
optional bezoar row. Gate evidence `../_shared/evidence/hostilenetworks-sheep/gate.log`:
notes-tail goal quoted, jar JSON, `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never an Add"),
`PRECHECK_EXIT:3` (already ported - a continuation slice), manifest 0.2.37 at the gate,
delivered package 81,962 B sha256 `1074ee16…9b88`, registry PR #2890 `OPEN`
`mergedAt: null` (`Update hostilenetworks 0.2.37`, branch `submit/hostilenetworks-0.2.29`),
main entry head 0.2.28 (`591b820a…22f6`), and 0.2.38 unused.

A correction to the dispatch text, proven from the jar and the code: the sheep's base drop
is `overworld_prediction`, while the base-drop slot held the hoglin runs'
`nether_prediction` x4 - **different items, so they cannot merge** (`slot_takes` needs the
same id; the start gate would answer `fail output`). The phase therefore parks that stack
first and asserts the base count `base_before + row + 1` on a slot it proved clear.

What changed:
- `src/runtime.rs`: the `SHEEP` const and its `MODELS` entry (appended last, so saved
  model indices do not move), plus the table test
  `the_sheep_model_carries_upstreams_table` (name "Sheep", sim_cost 64, matrix input,
  overworld base drop x1, exactly 17 fab rows in table order, each x32, and no
  eighteenth).
- `tools/e2e.sh`: phase 44 and one helper, `expect_fab` (asserts several item counts in
  ONE fabricator read, printing the whole slot list). The phase asserts the hoglin base
  stack is `nether_prediction` x4, parks it, reads the overworld base as 0, charges the
  fabricator to its 1,000,000 cap (17 fabrications need 261,120 FE), parks the sixteen
  full-grid stacks (each read back in the inventory), then sets a self-aware sheep model
  (1254 data) and runs inference seventeen times: each run asserted at exactly -239 x 64
  FE, one more `overworld_prediction` (`base_before + row + 1`), one typed prediction and
  the consumed matrix; each prediction is carried with the held-stack discipline and
  fabricates its row, with every previously fabricated wool still asserted in the same
  read; before row 16 the sixteen wools are parked (each read back) so the grid has a
  slot, and after row 16 the last readout proves mutton x32 and an empty prediction slot.
  The chamber holds all seventeen runs at its 2,000,000 cap (260,032 FE needed); the
  fabricator's final 738,880 FE = 1,000,000 - 17 x 15,360 is the arithmetic identity.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.37 -> 0.2.38. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then one fixed GREEN):
- RED run **50497512860** (GitHub hosted, push-triggered by `prepare`, runner
  ubuntu-24.04): fmt `EXIT:0`, 66 tests ran, the designed failure
  `the_sheep_model_carries_upstreams_table ... FAILED` (`sheep is carried`,
  runtime.rs:2086:52), `test result: FAILED. 65 passed; 1 failed`, unit `EXIT:101`; e2e
  skipped by the `needs: ladder` gate. Mirrored at
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50497512860/`.
- GREEN attempt 1 run **50499819242** (same shape): the ladder failed in clippy -
  `error: deref which would be done by auto-deref` (`-D clippy::explicit-auto-deref`) on
  the new test's `ItemCount::new(*id, 32)`; unit was green at 66 passed. Fixed to
  `ItemCount::new(id, 32)`. Not a product defect.
- GREEN final run **50502037495** (same shape): conclusion **success**, fmt `EXIT:0`,
  clippy `EXIT:0` (0 warnings), unit **66 passed** `EXIT:0`, `BUILD_CMP=identical`
  (82,457 B, both builds `215ca35c5534ad50e5096382bc07df8e12fad1a68598f8a31cb0f285ed29f4b6`),
  `cargo horizon-mod check` `EXIT:0`, `fits --build 7ec3f5b` -> `7ec3f5b  made for`
  `EXIT:0`, e2e `PASS` + `EXIT:0`, inverted `SELFTEST=1` `EXIT:1`.
  Mirrored at `../_shared/evidence/github-actions-probes/hostilenetworks/run-50502037495/`.
  The PASS summary line does not name the sheep phase (it was not edited in this slice);
  the phase's own header and every assertion are in the log.

In-game sheep leg (mirrored `run-50502037495/e2e-human.log`):
`== a sheep model runs the same loop seventeen times (gap 3 subset, 0.2.38) ==`;
`sheep model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:sheep, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1]`; runs 0-16 read `1984704` … `1739968` FE - exactly
15,296 less each (239 x 64) - with the base slot at `overworld_prediction` x1 to x17;
`putsheep0` … `putsheep16: Put hostilenetworks:prediction x1 in slot 0`; after row 15 the
fabricator holds all sixteen wools x32 (`fabricator outputs ok (16 checked)`), they are
parked, and after row 16 it holds `[{"count":32,"item":"minecraft:mutton"}]`
(`fabricator outputs ok (1 checked)`), with `has(22,101,1) hostilenetworks:prediction x0:
ok` at the end. SELFTEST leg: `FAIL: expected 1 x hostilenetworks:overworld_prediction at
20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 71d4a6452d2b78fcebcf072c6052ff6c9b71ddef4b5476cb15a732ca2badf33a, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50502037495`, downloaded to
`../_shared/evidence/github-actions-probes/hostilenetworks/run-50502037495/shots/`): the
Simulation Chamber's own screen rendered - the title, the four slot boxes with their
items (the model, an empty input, the green base drop, the prediction),
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`,
`fail input`, the inventory grid and hotbar, and the chat readout behind it
(`self_aware, data 1254`) - matching the parsed menu/FE/runtime/tier-data assertions of
the same leg. Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted
locally.

CI: backend=github (push-triggered run 50502037495 on test/github-actions-hostilenetworks, runner ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **82,457 B**, sha256
`215ca35c5534ad50e5096382bc07df8e12fad1a68598f8a31cb0f285ed29f4b6`, version-inside 0.2.38
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - sheep tested (unit table test + e2e
phase 44 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime, cow,
squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem, iron_golem,
evoker, vindicator, polar_bear, guardian, elder_guardian, rabbit, blaze, magma_cube,
ghast, shulker, wither_skeleton, wither, enderman, ender_dragon, warden, zombified_piglin
and hoglin; the remaining 41 of the jar's 77 data-model rows remain not ported (the
top-level entity rows left are the conditioned `bat`; the rest are twilightforest/thermal/
block/conditional subfolder rows). Gap 1 stays `blocked(no-deep-learner-item-container)`,
gap 2 stays `blocked(no-player-handle-on-entity-interact)` at this pin. No upstream
defect found in this row.

## Upstream defects fixed (0.2.38)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.38 (2026-12-19)

> **0.2.38 - the sheep model.** Gains a thirty-sixth data model,
> hostilenetworks:sheep (sim cost 64 FE/t, Prediction Matrix input, overworld_prediction
> base drop; seventeen fabricator rows - the sixteen dyed wools x32 in table order and
> mutton x32; the potionsmaster:bezoar row is optional and left out, and its
> twilightforest:bighorn_sheep variant is not carried, so attunement stays blocked).
> 66 unit tests; in game a self-aware sheep model ran inference seventeen times (the
> chamber charged to its 2,000,000 cap first, which holds all seventeen runs, FE fell by
> exactly 239 x 64 = 15296 each run) with the base-drop slot parked first (it held the
> hoglin runs' nether_prediction x4, a different item than the sheep's
> overworld_prediction, so it cannot merge) and its seventeen predictions fabricated the
> sixteen wools x32 and mutton x32 in row order while every earlier output was asserted
> unchanged (the 4x4 output grid is full, so the wools were parked before the last row),
> with the inverted SELFTEST leg failing as required. Still not ported: kill-driven model
> data, attunement (still blocked(no-player-handle-on-entity-interact) at this pin), the
> remaining models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 moves from entity rows to the **block model family**: the top-level entity rows
left are the conditioned `bat` (its only row is `reliquary:bat_wing`), so the next clean
rows are the ten `data/hostilenetworks/data_models/blocks/*.json`. Take **coal_ore**
first (jar `blocks/coal_ore.json`: `type` `hostilenetworks:block_data_model`, block
`minecraft:coal_ore` with the `minecraft:deepslate_coal_ore` variant, `sim_cost` 256,
Prediction Matrix input, base drop `minecraft:cobblestone` x1 (no count field), one
fabricator row `minecraft:coal` x16, and the `not_silk_touch` `upgrade_conditions` - the
break-side condition belongs to gap 1, so it is recorded, not modelled; the
`block_data_models_enabled` condition is the mod's own config gate, which this port does
not carry, so it is recorded too). Re-derive every value from the jar at the gate, and
settle the model id there (the port's flat convention suggests
`hostilenetworks:coal_ore`; upstream's nested resource path may differ). Tier fit:
`machines` - one built-in table row in `runtime.rs` (`MODELS`), no new content, the same
chamber/fabricator assertions (sim_cost 256, so FE falls by 239 x 256 = 61184 per run).
In-game assertion: a self-aware coal_ore model (`modelset ... 1254
hostilenetworks:coal_ore`, readout exact including `model hostilenetworks:coal_ore, tier
self_aware, data 1254`) runs inference twice (FE -239x256 exactly each; the chamber
charged to its 2,000,000 cap first), the base-drop slot is parked first (it holds the
sheep runs' overworld_prediction x17 - different from cobblestone) and each run is
asserted `base_before + row + 1`, and the two predictions fabricate `minecraft:coal` x16
each while every earlier output is asserted unchanged (one output stack moves to the
inventory first), and SELFTEST inversion still exits 1 naming the observed slots.

## Slice - coal_ore block model row (0.2.39, 2026-12-20)

Gap 3 moves from entity rows to the **block model family** (the ten block models
under `data/hostilenetworks/data_models/blocks/` - the jar shows 9 JSONs there, so
"ten" counts one more block model elsewhere): the thirty-seventh model and the
**first block model**, `hostilenetworks:coal_ore`. Carried: `sim_cost` 256,
Prediction Matrix input, `minecraft:cobblestone` x1 base drop (no count field
upstream), one non-optional fabricator row `minecraft:coal` x16. The
`minecraft:deepslate_coal_ore` variant is not carried (attunement stays blocked,
as with every entity variant); the `not_silk_touch` `upgrade_conditions` entry
belongs to the break side, which is gap 1, so it is recorded, not modelled; the
`block_data_models_enabled` `neoforge:conditions` entry is the mod's own config
gate, which this port does not carry, so it is recorded too.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blocks/coal_ore.json` (794 B) in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): `type hostilenetworks:block_data_model`, `block minecraft:coal_ore`,
`variants ["minecraft:deepslate_coal_ore"]`, `sim_cost` 256, input
`hostilenetworks:prediction_matrix`, `base_drop {id minecraft:cobblestone}`,
one row `minecraft:coal` x16. Model id settled at the gate: the port's flat
convention `hostilenetworks:coal_ore`; upstream's resource path is
`data/hostilenetworks/data_models/blocks/coal_ore.json`.

Gate evidence `../_shared/evidence/hostilenetworks-topup/gate-coal_ore.log`:
notes-tail goal quoted, jar JSON, `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never
an Add"), manifest 0.2.38 at the gate, delivered package 82,457 B sha256
`215ca35c…f4b6`, registry `main` entry head **0.2.38** (`215ca35c…f4b6`), no open
PR (PR #2890, `Update hostilenetworks 0.2.37`, state MERGED `mergedAt`
2026-12-19T17:37:59Z), and 0.2.39 unused. No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `COAL_ORE` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move), plus the table
  test `the_coal_ore_model_carries_upstreams_table` (name "Coal Ore", sim_cost
  256, matrix input, cobblestone x1 base drop, exactly one fab row coal x16 and
  no second).
- `tools/e2e.sh`: phase 45 - the chamber is charged to its 2,000,000 cap first;
  the base-drop slot holds the sheep runs' `overworld_prediction` x17 and a
  coal_ore run banks `minecraft:cobblestone` - a different item, so the slot
  cannot merge (the start gate would answer `fail output`): the sheep stack is
  parked and the cobblestone count read as the base. The one earlier output
  stack (the sheep's mutton x32) moves to the inventory first and is asserted
  there. A self-aware coal_ore model (1254 data) runs inference twice:
  `2000000 -> 1938816 -> 1877632` FE, exactly 61,184 less each run (239 x 256),
  with the base slot at `cobblestone x1` then `x2` (`base_before + row + 1`).
  Each prediction is carried with the held-stack discipline (`putcoal0/1: Put
  hostilenetworks:prediction x1 in slot 0`) and fabricates row 0: `coal x16`,
  then `coal x32` (the two rows merge in one slot) - `fabricator outputs ok
  (1 checked)` both times. The header's phase list gained item 45 and the PASS
  summary line gained the coal_ore clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.38 -> 0.2.39. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50540039718** (GitHub hosted, push-triggered by `prepare`,
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`): fmt
  `EXIT:0`, 67 tests ran, the designed failure
  `the_coal_ore_model_carries_upstreams_table ... FAILED` (`coal_ore is
  carried`, runtime.rs:2157:58), `test result: FAILED. 66 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **50540546031** (GitHub hosted, push-triggered; same ROUTE_DECISION
  shape; Sengi and Groundbox reported unavailable at dispatch - credits/quota
  exhausted - so GitHub stayed primary): conclusion **success**, fmt/clippy
  `EXIT:0` (0 warnings), unit **67 passed** `EXIT:0`, `BUILD_CMP=identical`
  (82,717 B, both builds
  `5a40d60f93520557ab6c1e74ea88edf65242e3267383d92e94458b42fd103b5f`), check
  `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`.

In-game coal_ore leg (mirrored `run-50540546031/e2e-human.log`):
`== a coal_ore block model runs the same loop twice (gap 3 subset, 0.2.39) ==`;
`has(20,101,1) hostilenetworks:overworld_prediction x17: ok`; `coal_ore model
set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference,
fail input, model hostilenetworks:coal_ore, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1]`; runs 0-1 read `1938816` and `1877632` FE -
exactly 61,184 less each (239 x 256) - with the base slot at `minecraft:cobblestone
x1`, `x2`; `putcoal0/1: Put hostilenetworks:prediction x1 in slot 0`; the
fabricator after row 0 reads `[minecraft:coal x16]` and after row 1
`[minecraft:coal x32]` (`fabricator outputs ok (1 checked)` both times), and the
phase ends `has(22,101,1) hostilenetworks:prediction x0: ok`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at
20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},
{"count":1,"item":"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the
observed slots.

Visual: screenshots read-open 1 frame(s), sha256 e7c4ac22e2509305b043fdb855214273570491c33c16318a3d79abf4091dba78, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50540546031`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50540546031/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`,
`fail input`, the inventory grid and hotbar, and the chat readout behind it
(`self_aware, data 1254`, the base-drop and prediction items) - matching the
parsed menu/FE/runtime/tier-data assertions of the same leg. Read-open by the
agent, verdict in `shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **82,717 B**, sha256
`5a40d60f93520557ab6c1e74ea88edf65242e3267383d92e94458b42fd103b5f`, version-inside 0.2.39
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted), `verify-sdk-package.py hostilenetworks` 1/1. Receipt:
`RECEIPT.md`. No local build ran (hosted-only ladder ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - coal_ore tested (unit table test + e2e
phase 45 above) as the first **block** model beside the 36 entity models (zombie ...
hoglin, sheep); the remaining 41 of the jar's 77 data-model rows remain not ported (eight
more block ores, the conditioned `bat`, and the twilightforest/thermal/conditional
subfolder rows). Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the variant and the two conditions are recorded, not defects).

## Next slice

Gap 3 continues in the block family: the next row from "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**copper_ore** (jar `blocks/copper_ore.json`: type `hostilenetworks:block_data_model`,
block `minecraft:copper_ore` with the `minecraft:deepslate_copper_ore` variant (not
carried), `sim_cost` 256, Prediction Matrix input, `minecraft:cobblestone` x1 base drop,
one fabricator row `minecraft:raw_copper` x16, the `not_silk_touch` upgrade condition and
the `block_data_models_enabled` condition recorded, not modelled; re-derive all values
from the jar at the gate). Tier fit: `machines` - one built-in table row in `runtime.rs`
(`MODELS`), no new content, the same chamber/fabricator assertions (sim_cost 256, so FE
falls by 239 x 256 = 61,184 per run; the chamber is charged to its 2,000,000 cap first).
In-game assertion: a self-aware copper_ore model (`modelset ... 1254
hostilenetworks:copper_ore`, readout exact including `model hostilenetworks:copper_ore,
tier self_aware, data 1254`) runs inference twice (FE -239x256 exactly each), the
base-drop slot is read first (it holds the coal_ore runs' cobblestone x2 - same item, so
it merges: assert `base_before + row + 1`), and the two predictions fabricate
`minecraft:raw_copper` x16 each (merging to x32) while every earlier output is asserted
unchanged, with SELFTEST inversion still exiting 1 naming the observed slots.

## Upstream defects fixed (0.2.39)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.39 (2026-12-20)

> **0.2.39 - the coal_ore block model.** Gains a thirty-seventh data model and the
> first **block** model, hostilenetworks:coal_ore (from the jar's
> blocks/coal_ore.json: sim cost 256 FE/t, Prediction Matrix input, cobblestone x1
> base drop; one fabricator row coal x16 - its deepslate variant is not carried,
> so attunement stays blocked, and the not_silk_touch upgrade condition and the
> block_data_models_enabled config gate are recorded, not modelled). 67 unit
> tests; in game a self-aware coal_ore model ran inference twice (the chamber
> charged to its 2,000,000 cap first, FE fell by exactly 239 x 256 = 61,184 each
> run), the base-drop slot parked first (the sheep runs' overworld_prediction
> x17, a different item than its cobblestone, so it cannot merge) and each run's
> base drop asserted base_before + row + 1, and its two predictions fabricated
> coal x16 each (merged x32) while the sheep's mutton stack was asserted unchanged
> in the inventory, with the inverted SELFTEST leg failing as required. Still not
> ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining
> models, the Deep Learner, the Data Center, Queue and redstone modes.

## Slice - copper_ore block model row (0.2.40, 2026-12-20)

Gap 3 continues in the block family: the thirty-eighth model and the **second block
model**, `hostilenetworks:copper_ore`. Carried: `sim_cost` 256, Prediction Matrix
input, `minecraft:cobblestone` x1 base drop (no count field upstream), one
non-optional fabricator row `minecraft:raw_copper` x16. The
`minecraft:deepslate_copper_ore` variant is not carried (attunement stays blocked,
as with every entity variant); the `not_silk_touch` `upgrade_conditions` entry
belongs to the break side, which is gap 1, so it is recorded, not modelled; the
`block_data_models_enabled` `neoforge:conditions` entry is the mod's own config
gate, which this port does not carry, so it is recorded too.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blocks/copper_ore.json` (806 B) in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): `type hostilenetworks:block_data_model`, `block minecraft:copper_ore`,
`variants ["minecraft:deepslate_copper_ore"]`, `sim_cost` 256, input
`hostilenetworks:prediction_matrix`, `base_drop {id minecraft:cobblestone}`,
one row `minecraft:raw_copper` x16. The jar's `blocks/` census is 9 JSONs (coal,
copper, diamond, emerald, gold, iron, lapis, nether_quartz, redstone ores).

Gate evidence `../_shared/evidence/hostilenetworks-topup/gate-copper_ore.log`:
notes-tail goal quoted, jar JSON, `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never
an Add"), manifest 0.2.39 at the gate, delivered package 82,717 B sha256
`5a40d60f…b5f`, registry `main` entry head **0.2.39** (`5a40d60f…b5f`), no open
PR, and 0.2.40 unused.

What changed:
- `src/runtime.rs`: the `COPPER_ORE` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move), plus the table
  test `the_copper_ore_model_carries_upstreams_table` (name "Copper Ore",
  sim_cost 256, matrix input, cobblestone x1 base drop, exactly one fab row
  raw_copper x16 and no second).
- `tools/e2e.sh`: phase 46 - the chamber is charged to its 2,000,000 cap first;
  the base-drop slot holds the coal_ore runs' `minecraft:cobblestone` x2 and a
  copper_ore run banks the **same** item, so the slot merges and each run's base
  drop is asserted `base_before + row + 1`. A self-aware copper_ore model (1254
  data) runs inference twice: `2000000 -> 1938816 -> 1877632` FE, exactly
  61,184 less each run (239 x 256), the base slot at x3 then x4. Each prediction
  is carried with the held-stack discipline (`putcopper0/1: Put
  hostilenetworks:prediction x1 in slot 0`) and fabricates row 0: `raw_copper
  x16`, then `raw_copper x32` (the one row merges in one slot), with the coal
  stack from the coal_ore runs asserted x32 unchanged in the same read
  (`expect_fab`). The header's phase list gained item 46 and the PASS summary
  line gained the copper_ore clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.39 -> 0.2.40. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50546397203** (GitHub hosted, push-triggered by `prepare`;
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` - the
  explicit `dispatch` was refused admission at the queue backlog, so the push
  twin carried the red bytes): fmt `EXIT:0`, 68 tests ran, the designed failure
  `the_copper_ore_model_carries_upstreams_table ... FAILED` (`copper_ore is
  carried`, runtime.rs:2191:62), `test result: FAILED. 67 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **50547367769** (GitHub hosted, push-triggered; same
  ROUTE_DECISION shape, GH core 81% at dispatch): conclusion **success**,
  fmt/clippy `EXIT:0` (0 warnings), unit **68 passed** `EXIT:0`,
  `BUILD_CMP=identical` (82,834 B, both builds
  `f3ccd5d97b9527aaf8accf0a3f2c1fb360658756e65080d21ca9cb1365fec16e`), check
  `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`.

In-game copper_ore leg (mirrored `run-50547367769/e2e-human.log`):
`== a copper_ore block model runs the same loop twice (gap 3 subset, 0.2.40) ==`;
`base-drop slot before the copper_ore runs: minecraft:cobblestone x2`;
`copper_ore model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1,
mode inference, fail input, model hostilenetworks:copper_ore, tier self_aware,
data 1254, slots [hostilenetworks:data_model x1, minecraft:cobblestone x2]`; runs
0-1 read `1938816` and `1877632` FE - exactly 61,184 less each (239 x 256) - with
the base slot at `minecraft:cobblestone x3`, `x4`; `putcopper0/1: Put
hostilenetworks:prediction x1 in slot 0`; the fabricator after row 0 reads
`[minecraft:coal x32, minecraft:raw_copper x16]` and after row 1
`[minecraft:coal x32, minecraft:raw_copper x32]` (`fabricator outputs ok
(2 checked)` both times), and the phase ends `has(22,101,1)
hostilenetworks:prediction x0: ok`. SELFTEST leg (`e2e-selftest.log`): `FAIL:
expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 68968056965e7fa6248542f3684073ad83f992385251bf3c9576402fa8f768c4, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50547367769`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50547367769/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`,
`fail input`, the inventory grid and hotbar, and the chat readout behind it
(`self_aware, data 1254`, the base-drop and prediction items) - matching the
parsed menu/FE/runtime/tier-data assertions of the same leg. Read-open by the
agent, verdict in `shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **82,834 B**, sha256
`f3ccd5d97b9527aaf8accf0a3f2c1fb360658756e65080d21ca9cb1365fec16e`, version-inside 0.2.40
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - copper_ore tested (unit table test +
e2e phase 46 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime,
cow, squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem,
iron_golem, evoker, vindicator, polar_bear, guardian, elder_guardian, rabbit, blaze,
magma_cube, ghast, shulker, wither_skeleton, wither, enderman, ender_dragon, warden,
zombified_piglin, hoglin, sheep and coal_ore; the jar's 77 data-model JSONs were
re-counted this slice (`unzip -l`), so **39 remain not ported** (seven more block ores,
the conditioned `bat`, the allthemodium/ars_nouveau/artifacts rows, and the
thermal/twilightforest subfolder rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the variant and the two conditions are recorded, not defects).

## Next slice

Gap 3 continues in the block family: the next row from "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**diamond_ore** (jar `blocks/diamond_ore.json`: type `hostilenetworks:block_data_model`,
block `minecraft:diamond_ore` with the `minecraft:deepslate_diamond_ore` variant (not
carried), `sim_cost` 256, Prediction Matrix input, `minecraft:cobblestone` x1 base drop,
one fabricator row `minecraft:diamond` x6, the `not_silk_touch` upgrade condition and
the `block_data_models_enabled` condition recorded, not modelled; re-derive all values
from the jar at the gate). Tier fit: `machines` - one built-in table row in `runtime.rs`
(`MODELS`), no new content, the same chamber/fabricator assertions (sim_cost 256, so FE
falls by 239 x 256 = 61,184 per run; the chamber is charged to its 2,000,000 cap first).
In-game assertion: a self-aware diamond_ore model (`modelset ... 1254
hostilenetworks:diamond_ore`, readout exact including `model hostilenetworks:diamond_ore,
tier self_aware, data 1254`) runs inference twice (FE -239x256 exactly each), the
base-drop slot is read first (it holds the copper_ore runs' cobblestone x4 - same item,
so it merges: assert `base_before + row + 1`), and the two predictions fabricate
`minecraft:diamond` x6 each (merging to x12) while every earlier output is asserted
unchanged, with SELFTEST inversion still exiting 1 naming the observed slots.

## Upstream defects fixed (0.2.40)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.40 (2026-12-20)

> **0.2.40 - the copper_ore block model.** Gains a thirty-eighth data model and the
> second **block** model, hostilenetworks:copper_ore (from the jar's
> blocks/copper_ore.json: sim cost 256 FE/t, Prediction Matrix input, cobblestone x1
> base drop; one fabricator row raw_copper x16 - its deepslate variant is not carried,
> so attunement stays blocked, and the not_silk_touch upgrade condition and the
> block_data_models_enabled config gate are recorded, not modelled). 68 unit tests;
> in game a self-aware copper_ore model ran inference twice (the chamber charged to
> its 2,000,000 cap first, FE fell by exactly 239 x 256 = 61,184 each run) merging its
> cobblestone into the base-drop slot that already held the coal_ore runs' x2
> (asserted base_before + row + 1), and its two predictions fabricated raw_copper x16
> each (merged x32) while the coal stack and every earlier output stayed unchanged,
> with the inverted SELFTEST leg failing as required. Still not ported: kill-driven
> model data, attunement (still blocked(no-player-handle-on-entity-interact) at this
> pin), the remaining models, the Deep Learner, the Data Center, Queue and redstone
> modes.

## Next slice

Gap 3 continues in the block family: the next row from "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**emerald_ore** (jar `blocks/emerald_ore.json`: type `hostilenetworks:block_data_model`,
block `minecraft:emerald_ore` with the `minecraft:deepslate_emerald_ore` variant (not
carried), `sim_cost` 256, Prediction Matrix input, `minecraft:cobblestone` x1 base drop,
one fabricator row `minecraft:emerald` x6, the `not_silk_touch` upgrade condition and
the `block_data_models_enabled` condition recorded, not modelled; re-derive all values
from the jar at the gate). Tier fit: `machines` - one built-in table row in `runtime.rs`
(`MODELS`), no new content, the same chamber/fabricator assertions (sim_cost 256, so FE
falls by 239 x 256 = 61,184 per run; the chamber is charged to its 2,000,000 cap first).
In-game assertion: a self-aware emerald_ore model (`modelset ... 1254
hostilenetworks:emerald_ore`, readout exact including `model hostilenetworks:emerald_ore,
tier self_aware, data 1254`) runs inference twice (FE -239x256 exactly each), the
base-drop slot is read first (it holds the diamond_ore runs' cobblestone x6 - same item,
so it merges: assert `base_before + row + 1`), and the two predictions fabricate
`minecraft:emerald` x6 each (merging to x12) while every earlier output is asserted
unchanged, with SELFTEST inversion still exiting 1 naming the observed slots.

## Slice - diamond_ore block model row (0.2.41, 2026-12-20)

Gap 3 continues in the block family: the thirty-ninth model and the **third block
model**, `hostilenetworks:diamond_ore`. Carried: `sim_cost` 256, Prediction Matrix
input, `minecraft:cobblestone` x1 base drop (no count field upstream), one
non-optional fabricator row `minecraft:diamond` x6. The
`minecraft:deepslate_diamond_ore` variant is not carried (attunement stays blocked,
as with every entity variant); the `not_silk_touch` `upgrade_conditions` entry
belongs to the break side, which is gap 1, so it is recorded, not modelled; the
`block_data_models_enabled` `neoforge:conditions` entry is the mod's own config
gate, which this port does not carry, so it is recorded too.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blocks/diamond_ore.json` (805 B) in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): `type hostilenetworks:block_data_model`, `block minecraft:diamond_ore`,
`variants ["minecraft:deepslate_diamond_ore"]`, `sim_cost` 256, input
`hostilenetworks:prediction_matrix`, `base_drop {id minecraft:cobblestone}`,
one row `minecraft:diamond` x6. The jar's `blocks/` census is 9 JSONs (coal,
copper, diamond, emerald, gold, iron, lapis, nether_quartz, redstone ores).

Gate evidence `../_shared/evidence/hostilenetworks-topup/gate-diamond_ore.log`:
notes-tail goal quoted, jar JSON, `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never
an Add"), manifest 0.2.40 at the gate, delivered package 82,834 B sha256
`f3ccd5d9…c16e`, registry `main` entry head **0.2.40** (`f3ccd5d9…c16e`), no open
PR, and 0.2.41 unused.

What changed:
- `src/runtime.rs`: the `DIAMOND_ORE` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move), plus the table
  test `the_diamond_ore_model_carries_upstreams_table` (name "Diamond Ore",
  sim_cost 256, matrix input, cobblestone x1 base drop, exactly one fab row
  diamond x6 and no second).
- `tools/e2e.sh`: phase 47 - the chamber is charged to its 2,000,000 cap first;
  the base-drop slot holds the copper_ore runs' `minecraft:cobblestone` x4 and a
  diamond_ore run banks the **same** item, so the slot merges and each run's base
  drop is asserted `base_before + row + 1`. A self-aware diamond_ore model (1254
  data) runs inference twice: `2000000 -> 1938816 -> 1877632` FE, exactly
  61,184 less each run (239 x 256), the base slot at x5 then x6. Each prediction
  is carried with the held-stack discipline (`putdiamond0/1: Put
  hostilenetworks:prediction x1 in slot 0`) and fabricates row 0: `diamond x6`,
  then `diamond x12` (the one row merges in one slot), with the coal x32 and
  raw_copper x32 stacks from the earlier block-model runs asserted unchanged in
  the same read (`expect_fab`, 3 checked). The header's phase list gained item
  47 and the PASS summary line gained the diamond_ore clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.40 -> 0.2.41. No content file changed
  (`CONTENT.md` records it); no new SDK symbol. `README.md` was refreshed (test
  and model counts, the run-id pointer) before the final prepare so the package
  embeds the same bytes the tree carries.

TDD record (hosted, one RED then GREEN):
- RED run **50564401512** (GitHub hosted, push-triggered by `prepare`;
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`): fmt
  `EXIT:0`, 69 tests ran, the designed failure
  `the_diamond_ore_model_carries_upstreams_table ... FAILED` (`diamond_ore is
  carried`, runtime.rs:2225:64), `test result: FAILED. 68 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **50565241547** (GitHub hosted, push-triggered; same ROUTE_DECISION
  shape): conclusion **success**, fmt/clippy `EXIT:0` (0 warnings), unit **69
  passed** `EXIT:0`, `BUILD_CMP=identical` (83,122 B, both builds
  `7046b3166aad08a7f6bcaacdb5ffbf4339feb4caa493d810f111314f577aeee6`), check
  `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`.

In-game diamond_ore leg (mirrored `run-50565241547/e2e-human.log`):
`== a diamond_ore block model runs the same loop twice (gap 3 subset, 0.2.41) ==`;
`base-drop slot before the diamond_ore runs: minecraft:cobblestone x4`;
`diamond_ore model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1,
mode inference, fail input, model hostilenetworks:diamond_ore, tier self_aware,
data 1254, slots [hostilenetworks:data_model x1, minecraft:cobblestone x4]`; runs
0-1 read `1938816` and `1877632` FE - exactly 61,184 less each (239 x 256) - with
the base slot at `minecraft:cobblestone x5`, `x6`; `putdiamond0/1: Put
hostilenetworks:prediction x1 in slot 0`; the fabricator after row 0 reads
`[minecraft:coal x32, minecraft:raw_copper x32, minecraft:diamond x6]` and after
row 1 `[minecraft:coal x32, minecraft:raw_copper x32, minecraft:diamond x12]`
(`fabricator outputs ok (3 checked)` both times), and the phase ends
`has(22,101,1) hostilenetworks:prediction x0: ok`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at
20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},
{"count":1,"item":"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the
observed slots.

Visual: screenshots read-open 1 frame(s), sha256 5300519ae2784802bcd33fb02a23896b37a32d9f57c7ba72d8f8e79fc3152de7, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50565241547`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50565241547/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`,
`fail input`, the inventory grid and hotbar, and the chat readout behind it
(`self_aware, data 1254`, the base-drop and prediction items) - matching the
parsed menu/FE/runtime/tier-data assertions of the same leg. Read-open by the
agent, verdict in `shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **83,122 B**, sha256
`7046b3166aad08a7f6bcaacdb5ffbf4339feb4caa493d810f111314f577aeee6`, version-inside 0.2.41
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - diamond_ore tested (unit table test +
e2e phase 47 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime,
cow, squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem,
iron_golem, evoker, vindicator, polar_bear, guardian, elder_guardian, rabbit, blaze,
magma_cube, ghast, shulker, wither_skeleton, wither, enderman, ender_dragon, warden,
zombified_piglin, hoglin, sheep, coal_ore and copper_ore; the remaining 38 of the jar's
77 data-model rows remain not ported (six more block ores, the conditioned `bat`, and
the allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows). Gap 1
stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the variant and the two conditions are recorded, not defects).

## Upstream defects fixed (0.2.41)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.41 (2026-12-20)

> **0.2.41 - the diamond_ore block model.** Gains a thirty-ninth data model and the
> third **block** model, hostilenetworks:diamond_ore (from the jar's
> blocks/diamond_ore.json: sim cost 256 FE/t, Prediction Matrix input, cobblestone x1
> base drop; one fabricator row diamond x6 - its deepslate variant is not carried,
> so attunement stays blocked, and the not_silk_touch upgrade condition and the
> block_data_models_enabled config gate are recorded, not modelled). 69 unit tests;
> in game a self-aware diamond_ore model ran inference twice (the chamber charged to
> its 2,000,000 cap first, FE fell by exactly 239 x 256 = 61,184 each run) merging its
> cobblestone into the base-drop slot that already held the copper_ore runs' x4
> (asserted base_before + row + 1), and its two predictions fabricated diamond x6 each
> (merged x12) while the coal and raw_copper stacks and every earlier output stayed
> unchanged, with the inverted SELFTEST leg failing as required. Still not ported:
> kill-driven model data, attunement (still blocked(no-player-handle-on-entity-interact)
> at this pin), the remaining models, the Deep Learner, the Data Center, Queue and
> redstone modes.

## Next slice

Gap 3 continues in the block family: the next row from "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**gold_ore** (jar `blocks/gold_ore.json`: type `hostilenetworks:block_data_model`,
block `minecraft:gold_ore` with the `minecraft:deepslate_gold_ore` and
`minecraft:nether_gold_ore` variants (not carried), `sim_cost` 256, Prediction
Matrix input, `minecraft:cobblestone` x1 base drop, one fabricator row
`minecraft:raw_gold` x12, the `not_silk_touch` upgrade condition and the
`block_data_models_enabled` condition recorded, not modelled; re-derive all values
from the jar at the gate). Tier fit: `machines` - one built-in table row in
`runtime.rs` (`MODELS`), no new content, the same chamber/fabricator assertions
(sim_cost 256, so FE falls by 239 x 256 = 61,184 per run; the chamber is charged to
its 2,000,000 cap first). In-game assertion: a self-aware gold_ore model
(`modelset ... 1254 hostilenetworks:gold_ore`, readout exact including `model
hostilenetworks:gold_ore, tier self_aware, data 1254`) runs inference twice
(FE -239x256 exactly each), the base-drop slot is read first (it holds the
emerald_ore runs' cobblestone x8 - same item, so it merges: assert
`base_before + row + 1`), and the two predictions fabricate `minecraft:raw_gold`
x12 each (merging to x24) while every earlier output is asserted unchanged, with
SELFTEST inversion still exiting 1 naming the observed slots.

## Slice - emerald_ore block model row (0.2.42, 2026-12-20)

Gap 3 continues in the block family: the fortieth model and the **fourth block
model**, `hostilenetworks:emerald_ore`. Carried: `sim_cost` 256, Prediction Matrix
input, `minecraft:cobblestone` x1 base drop (no count field upstream), one
non-optional fabricator row `minecraft:emerald` x6. The
`minecraft:deepslate_emerald_ore` variant is not carried (attunement stays blocked,
as with every entity variant); the `not_silk_touch` `upgrade_conditions` entry
belongs to the break side, which is gap 1, so it is recorded, not modelled; the
`block_data_models_enabled` `neoforge:conditions` entry is the mod's own config
gate, which this port does not carry, so it is recorded too.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blocks/emerald_ore.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): `type hostilenetworks:block_data_model`, `block minecraft:emerald_ore`,
`variants ["minecraft:deepslate_emerald_ore"]`, `sim_cost` 256, input
`hostilenetworks:prediction_matrix`, `base_drop {id minecraft:cobblestone}`,
one row `minecraft:emerald` x6. The jar's `blocks/` census is 9 JSONs (coal,
copper, diamond, emerald, gold, iron, lapis, nether_quartz, redstone ores).

Gate evidence `../_shared/evidence/hostilenetworks-topup/gate-emerald_ore.log`:
notes-tail goal quoted, jar JSON, `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never
an Add"), manifest 0.2.41 at the gate, delivered package 83,122 B sha256
`7046b316…aeee6`, registry `main` entry head **0.2.40** (`f3ccd5d9…c16e`),
open PR **#3164** (`Update hostilenetworks 0.2.41`, state OPEN, mergedAt null),
and 0.2.42 unused.

What changed:
- `src/runtime.rs`: the `EMERALD_ORE` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move), plus the table
  test `the_emerald_ore_model_carries_upstreams_table` (name "Emerald Ore",
  sim_cost 256, matrix input, cobblestone x1 base drop, exactly one fab row
  emerald x6 and no second).
- `tools/e2e.sh`: phase 48 - the chamber is charged to its 2,000,000 cap first;
  the base-drop slot holds the diamond_ore runs' `minecraft:cobblestone` x6 and an
  emerald_ore run banks the **same** item, so the slot merges and each run's base
  drop is asserted `base_before + row + 1`. A self-aware emerald_ore model (1254
  data) runs inference twice: `2000000 -> 1938816 -> 1877632` FE, exactly
  61,184 less each run (239 x 256), the base slot at x7 then x8. Each prediction
  is carried with the held-stack discipline (`putemerald0/1: Put
  hostilenetworks:prediction x1 in slot 0`) and fabricates row 0: `emerald x6`,
  then `emerald x12` (the one row merges in one slot), with the coal x32,
  raw_copper x32 and diamond x12 stacks from the earlier block-model runs asserted
  unchanged in the same read (`expect_fab`, 4 checked). The header's phase list
  gained item 48 and the PASS summary line gained the emerald_ore clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.41 -> 0.2.42. No content file changed
  (`CONTENT.md` records it); no new SDK symbol. `README.md` was refreshed (test
  and model counts) before the final prepare so the package embeds the same
  bytes the tree carries.

TDD record (hosted, one RED then GREEN):
- RED run **50570992116** (GitHub hosted, push-triggered by `prepare`;
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`): fmt
  `EXIT:0`, 70 tests ran, the designed failure
  `the_emerald_ore_model_carries_upstreams_table ... FAILED` (`emerald_ore is
  carried`, runtime.rs:2259:64), `test result: FAILED. 69 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **50571732176** (GitHub hosted, push-triggered; same
  ROUTE_DECISION shape): conclusion **success**, fmt/clippy `EXIT:0` (0
  warnings), unit **70 passed** `EXIT:0`, `BUILD_CMP=identical` (83,250 B, both
  builds `b95e3bc6d46e079fd98c7c1ec14c79e6fa7f574777630189396bbc2c12ae54b6`),
  check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`,
  SELFTEST `EXIT:1`.

In-game emerald_ore leg (mirrored `run-50571732176/e2e-human.log`):
`== an emerald_ore block model runs the same loop twice (gap 3 subset, 0.2.42) ==`;
`base-drop slot before the emerald_ore runs: minecraft:cobblestone x6`;
`emerald_ore model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1,
mode inference, fail input, model hostilenetworks:emerald_ore, tier self_aware,
data 1254, slots [hostilenetworks:data_model x1, minecraft:cobblestone x6]`; runs
0-1 read `1938816` and `1877632` FE - exactly 61,184 less each (239 x 256) - with
the base slot at `minecraft:cobblestone x7`, `x8` (asserted
`base_before + row + 1`); `putemerald0/1: Put hostilenetworks:prediction x1 in
slot 0`; the fabricator after row 0 reads `[minecraft:coal x32,
minecraft:raw_copper x32, minecraft:diamond x12, minecraft:emerald x6]` and after
row 1 the same list with `minecraft:emerald x12` (`fabricator outputs ok (4
checked)` both times); the phase ends `has(22,101,1) hostilenetworks:prediction
x0: ok`. SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 772a97cc5adba1e7dcecaffc13ddfe573b633cd17c5310882360ebfb72d74c66, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50571732176`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50571732176/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`,
`fail input`, the inventory grid and hotbar, and the chat readout behind it
(`self_aware, data 1254`, the base-drop and prediction items) - matching the
parsed menu/FE/runtime/tier-data assertions of the same leg. Read-open by the
agent, verdict in `shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **83,250 B**, sha256
`b95e3bc6d46e079fd98c7c1ec14c79e6fa7f574777630189396bbc2c12ae54b6`, version-inside 0.2.42
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - emerald_ore tested (unit table test +
e2e phase 48 above) beside zombie, skeleton, creeper, spider, drowned, phantom, slime,
cow, squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom, snow_golem,
iron_golem, evoker, vindicator, polar_bear, guardian, elder_guardian, rabbit, blaze,
magma_cube, ghast, shulker, wither_skeleton, wither, enderman, ender_dragon, warden,
zombified_piglin, hoglin, sheep, coal_ore, copper_ore and diamond_ore; the remaining 37
of the jar's 77 data-model rows remain not ported (five more block ores, the conditioned
`bat`, and the allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows).
Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in
this row (the variant and the two conditions are recorded, not defects).

## Upstream defects fixed (0.2.42)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.42 (2026-12-20)

> **0.2.42 - the emerald_ore block model.** Gains a fortieth data model and the
> fourth **block** model, hostilenetworks:emerald_ore (from the jar's
> blocks/emerald_ore.json: sim cost 256 FE/t, Prediction Matrix input, cobblestone x1
> base drop; one fabricator row emerald x6 - its deepslate variant is not carried,
> so attunement stays blocked, and the not_silk_touch upgrade condition and the
> block_data_models_enabled config gate are recorded, not modelled). 70 unit tests;
> in game a self-aware emerald_ore model ran inference twice (the chamber charged to
> its 2,000,000 cap first, FE fell by exactly 239 x 256 = 61,184 each run) merging its
> cobblestone into the base-drop slot that already held the diamond_ore runs' x6
> (asserted base_before + row + 1), and its two predictions fabricated emerald x6 each
> (merged x12) while the coal, raw_copper and diamond stacks and every earlier output
> stayed unchanged, with the inverted SELFTEST leg failing as required. Still not
> ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models,
> the Deep Learner, the Data Center, Queue and redstone modes.

## Slice - gold_ore block model row (0.2.43, 2026-12-20)

Gap 3 continues in the block family: the forty-first model and the **fifth block
model**, `hostilenetworks:gold_ore`. Carried: `sim_cost` 256, Prediction Matrix
input, `minecraft:cobblestone` x1 base drop (no count field upstream), one
non-optional fabricator row `minecraft:raw_gold` x12. The
`minecraft:deepslate_gold_ore` and `minecraft:nether_gold_ore` variants are not
carried (attunement stays blocked, as with every entity variant); the
`not_silk_touch` `upgrade_conditions` entry belongs to the break side, which is
gap 1, so it is recorded, not modelled; the `block_data_models_enabled`
`neoforge:conditions` entry is the mod's own config gate, which this port does
not carry, so it is recorded too.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blocks/gold_ore.json` (827 B) in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): `type hostilenetworks:block_data_model`, `block minecraft:gold_ore`,
`variants ["minecraft:deepslate_gold_ore", "minecraft:nether_gold_ore"]`,
`sim_cost` 256, input `hostilenetworks:prediction_matrix`, `base_drop {id
minecraft:cobblestone}`, one row `minecraft:raw_gold` x12. The jar's `blocks/`
census is 9 JSONs (coal, copper, diamond, emerald, gold, iron, lapis,
nether_quartz, redstone ores).

Gate evidence `../_shared/evidence/hostilenetworks-topup/gate-gold_ore.log`:
notes-tail goal quoted, jar JSON, `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never
an Add"), manifest 0.2.42 at the gate, delivered package 83,250 B sha256
`b95e3bc6…54b6`, registry `main` entry head **0.2.42** (`b95e3bc6…54b6`; PR
#3191 `Update hostilenetworks 0.2.42` MERGED 2026-12-20T03:45:14Z), no open PR,
and 0.2.43 unused.

What changed:
- `src/runtime.rs`: the `GOLD_ORE` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move), plus the table
  test `the_gold_ore_model_carries_upstreams_table` (name "Gold Ore", sim_cost
  256, matrix input, cobblestone x1 base drop, exactly one fab row raw_gold x12
  and no second).
- `tools/e2e.sh`: phase 49 - the chamber is charged to its 2,000,000 cap first;
  the base-drop slot holds the emerald_ore runs' `minecraft:cobblestone` x8 and
  a gold_ore run banks the **same** item, so the slot merges and each run's base
  drop is asserted `base_before + row + 1`. A self-aware gold_ore model (1254
  data) runs inference twice: `2000000 -> 1938816 -> 1877632` FE, exactly
  61,184 less each run (239 x 256), the base slot at x9 then x10. Each
  prediction is carried with the held-stack discipline (`putgold0/1: Put
  hostilenetworks:prediction x1 in slot 0`) and fabricates row 0: `raw_gold
  x12`, then `x24` (the one row merges in one slot), with the coal x32,
  raw_copper x32, diamond x12 and emerald x12 stacks from the earlier
  block-model runs asserted unchanged in the same read (`expect_fab`, 5
  checked). The header's phase list gained item 49 and the PASS summary line
  gained the gold_ore clause.
- The survival loot differential was hardened: item pickup after a break is
  timing-dependent on the hosted runner (two runs in a row lost one drop), so
  each read now retries a bounded five times (tp, wait 20, re-read) through the
  new `pickup` helper; the assertion is unchanged and still fails when nothing
  drops (it prints the ground items near the block then).
- `horizon-mod.toml` and `Cargo.toml`: 0.2.42 -> 0.2.43. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50577517833** (GitHub hosted, push-triggered by `prepare`;
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`): fmt
  `EXIT:0`, 71 tests ran, the designed failure
  `the_gold_ore_model_carries_upstreams_table ... FAILED` (`gold_ore is
  carried`, runtime.rs:2293:58), `test result: FAILED. 70 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN attempts 1-2 (product green, harness red): run **50578130435** had a
  green ladder (71 passed, package 83,403 B `635af0f2…`) but its e2e failed in
  the pre-existing survival stone differential (`FAIL: the vanilla stone
  differential dropped nothing: 0 -> 0`); run **50582676614** (manual
  `gh workflow run` fallback - the dispatch admission was circuit-refused and
  Sengi/Groundbox were out of quota) failed the same phase on the
  loot_fabricator drop (`FAIL: hostilenetworks:loot_fabricator's loot table
  dropped nothing: 0 -> 0`). Both runs' gold_ore phases had already passed
  every assertion; the pickup retry above was added and the branch re-prepared.
- GREEN final run **50587585253** (GitHub hosted, push-triggered;
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`):
  conclusion **success**, fmt/clippy `EXIT:0` (0 warnings), unit **71 passed**
  `EXIT:0`, `BUILD_CMP=identical` (83,403 B, both builds
  `635af0f2f35b6c1664c01403a0677e690e39b1dc04baf8839c47a50cb079d0ab`), check
  `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`.

In-game gold_ore leg (mirrored `run-50587585253/e2e-human.log`):
`== a gold_ore block model runs the same loop twice (gap 3 subset, 0.2.43) ==`;
`base-drop slot before the gold_ore runs: minecraft:cobblestone x8`; `gold_ore
model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:gold_ore, tier self_aware, data
1254, slots [hostilenetworks:data_model x1, minecraft:cobblestone x8]`; runs 0-1
read `1938816` and `1877632` FE - exactly 61,184 less each (239 x 256) - with
the base slot at `minecraft:cobblestone x9`, `x10`; `putgold0/1: Put
hostilenetworks:prediction x1 in slot 0`; the fabricator after row 0 reads
`[minecraft:coal x32, minecraft:raw_copper x32, minecraft:diamond x12,
minecraft:emerald x12, minecraft:raw_gold x12]` and after row 1 the same list
with `minecraft:raw_gold x24` (`fabricator outputs ok (5 checked)` both times);
the phase ends `has(22,101,1) hostilenetworks:prediction x0: ok`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at
20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},
{"count":1,"item":"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the
observed slots.

Visual: screenshots read-open 1 frame(s), sha256 87efd5d0c5d964b98ae3c398960974688c5f867f6f3fee7bdd1fc9299cc1c091, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50587585253`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50587585253/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`,
`fail input`, the inventory grid and hotbar, and the chat readout behind it
(`self_aware, data 1254`, the base-drop and prediction items) - matching the
parsed menu/FE/runtime/tier-data assertions of the same leg. Read-open by the
agent, verdict in `shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`),
and deployed by `gh-slice.sh mirror` to the port root: **83,403 B**, sha256
`635af0f2f35b6c1664c01403a0677e690e39b1dc04baf8839c47a50cb079d0ab`, version-inside
0.2.43 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` is kept at the author
repository's bytes: the hosted package embeds the branch README and
`verify-sdk-package` refuses a tree that differs from it, so this section,
`CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - gold_ore tested (unit table test +
e2e phase 49 above) beside zombie, skeleton, creeper, spider, drowned, phantom,
slime, cow, squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom,
snow_golem, iron_golem, evoker, vindicator, polar_bear, guardian, elder_guardian,
rabbit, blaze, magma_cube, ghast, shulker, wither_skeleton, wither, enderman,
ender_dragon, warden, zombified_piglin, hoglin, sheep, coal_ore, copper_ore,
diamond_ore and emerald_ore; the remaining 36 of the jar's 77 data-model rows
remain not ported (four more block ores, the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows). Gap 1
stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row (the variants and the two conditions are recorded, not defects).

## Upstream defects fixed (0.2.43)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.43 (2026-12-20)

> **0.2.43 - the gold_ore block model.** Gains a forty-first data model and the
> fifth **block** model, hostilenetworks:gold_ore (from the jar's
> blocks/gold_ore.json: sim cost 256 FE/t, Prediction Matrix input, cobblestone x1
> base drop; one fabricator row raw_gold x12 - its deepslate and nether variants
> are not carried, so attunement stays blocked, and the not_silk_touch upgrade
> condition and the block_data_models_enabled config gate are recorded, not
> modelled). 71 unit tests; in game a self-aware gold_ore model ran inference
> twice (the chamber charged to its 2,000,000 cap first, FE fell by exactly
> 239 x 256 = 61,184 each run) merging its cobblestone into the base-drop slot
> that already held the emerald_ore runs' x8 (asserted base_before + row + 1),
> and its two predictions fabricated raw_gold x12 each (merged x24) while the
> coal, raw_copper, diamond and emerald stacks and every earlier output stayed
> unchanged, with the inverted SELFTEST leg failing as required. The survival
> loot differential now retries a bounded five times for the timing-dependent
> item pickup. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining
> models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the block family: the next row from "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**iron_ore** (jar `blocks/iron_ore.json`: type `hostilenetworks:block_data_model`,
block `minecraft:iron_ore` with the `minecraft:deepslate_iron_ore` variant (not
carried), `sim_cost` 256, Prediction Matrix input, `minecraft:cobblestone` x1 base
drop, one fabricator row `minecraft:raw_iron` x12, the `not_silk_touch` upgrade
condition and the `block_data_models_enabled` condition recorded, not modelled;
re-derive all values from the jar at the gate). Tier fit: `machines` - one
built-in table row in `runtime.rs` (`MODELS`), no new content, the same
chamber/fabricator assertions (sim_cost 256, so FE falls by 239 x 256 = 61,184
per run; the chamber is charged to its 2,000,000 cap first). In-game assertion:
a self-aware iron_ore model (`modelset ... 1254 hostilenetworks:iron_ore`,
readout exact including `model hostilenetworks:iron_ore, tier self_aware, data
1254`) runs inference twice (FE -239x256 exactly each), the base-drop slot is
read first (it holds the gold_ore runs' cobblestone x10 - same item, so it
merges: assert `base_before + row + 1`), and the two predictions fabricate
`minecraft:raw_iron` x12 each (merging to x24) while every earlier output is
asserted unchanged, with SELFTEST inversion still exiting 1 naming the observed
slots.

## Slice - iron_ore block model row (0.2.44, 2026-12-20)

Gap 3 continues in the block family: the forty-second model and the **sixth block
model**, `hostilenetworks:iron_ore`. Carried: `sim_cost` 256, Prediction Matrix
input, `minecraft:cobblestone` x1 base drop (no count field upstream), one
non-optional fabricator row `minecraft:raw_iron` x12. The
`minecraft:deepslate_iron_ore` variant is not carried (attunement stays blocked,
as with every entity variant); the `not_silk_touch` `upgrade_conditions` entry
belongs to the break side, which is gap 1, so it is recorded, not modelled; the
`block_data_models_enabled` `neoforge:conditions` entry is the mod's own config
gate, which this port does not carry, so it is recorded too.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blocks/iron_ore.json` (798 B) in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): `type hostilenetworks:block_data_model`, `block minecraft:iron_ore`,
`variants ["minecraft:deepslate_iron_ore"]`, `sim_cost` 256, input
`hostilenetworks:prediction_matrix`, `base_drop {id minecraft:cobblestone}`, one
row `minecraft:raw_iron` x12. The jar's `blocks/` census is 9 JSONs (coal,
copper, diamond, emerald, gold, iron, lapis, nether_quartz, redstone ores); the
whole data-model census is 77 rows.

Gate evidence `../_shared/evidence/hostilenetworks-topup/gate-iron_ore.log`:
notes-tail goal quoted, jar JSON, `LICENCE_GATE_EXIT:0` (MIT rank 0),
`DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never
an Add"), manifest 0.2.43 at the gate, delivered package 83,403 B sha256
`635af0f2…d0ab`, registry `main` entry head **0.2.43** (published 2026-12-20), no
open PR, and 0.2.44 unused.

What changed:
- `src/runtime.rs`: the `IRON_ORE` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move), plus the table
  test `the_iron_ore_model_carries_upstreams_table` (name "Iron Ore", sim_cost
  256, matrix input, cobblestone x1 base drop, exactly one fab row raw_iron x12
  and no second).
- `tools/e2e.sh`: phase 50 - the chamber is charged to its 2,000,000 cap first;
  the base-drop slot holds the gold_ore runs' `minecraft:cobblestone` x10 and an
  iron_ore run banks the **same** item, so the slot merges and each run's base
  drop is asserted `base_before + row + 1`. A self-aware iron_ore model (1254
  data) runs inference twice: `2000000 -> 1938816 -> 1877632` FE, exactly
  61,184 less each run (239 x 256), the base slot at x11 then x12. Each
  prediction is carried with the held-stack discipline (`putiron0/1: Put
  hostilenetworks:prediction x1 in slot 0`) and fabricates row 0: `raw_iron
  x12`, then `x24` (the one row merges in one slot), with the coal x32,
  raw_copper x32, diamond x12, emerald x12 and raw_gold x24 stacks from the
  earlier block-model runs asserted unchanged in the same read (`expect_fab`, 6
  checked). The header's phase list gained item 50 and the PASS summary line
  gained the iron_ore clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.43 -> 0.2.44. No content file changed
  (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50593991027** (GitHub hosted, push-triggered by `prepare`;
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`): fmt
  `EXIT:0`, 72 tests ran, the designed failure
  `the_iron_ore_model_carries_upstreams_table ... FAILED` (`iron_ore is
  carried`, runtime.rs:2328:58), `test result: FAILED. 71 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **50594642276** (GitHub hosted, push-triggered;
  `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`):
  conclusion **success**, fmt/clippy `EXIT:0` (0 warnings), unit **72 passed**
  `EXIT:0`, `BUILD_CMP=identical` (83,536 B, both builds
  `b7694dcd99b3c3f6ed3dd05ad47d546d392f192b8e578229acef5d51e3064c94`), check
  `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`, native-build on the released launcher `EXIT:0`
  (`native-7ec3f5b-015892b835c5 built and selected for its instance`).

In-game iron_ore leg (mirrored `run-50594642276/e2e-human.log`):
`== an iron_ore block model runs the same loop twice (gap 3 subset, 0.2.44) ==`;
`base-drop slot before the iron_ore runs: minecraft:cobblestone x10`; `iron_ore
model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:iron_ore, tier self_aware, data
1254, slots [hostilenetworks:data_model x1, minecraft:cobblestone x10]`; runs 0-1
read `1938816` and `1877632` FE - exactly 61,184 less each (239 x 256) - with
the base slot at `minecraft:cobblestone x11`, `x12`; `putiron0/1: Put
hostilenetworks:prediction x1 in slot 0`; the fabricator after row 0 reads
`[minecraft:coal x32, minecraft:raw_copper x32, minecraft:diamond x12,
minecraft:emerald x12, minecraft:raw_gold x24, minecraft:raw_iron x12]` and after
row 1 the same list with `minecraft:raw_iron x24` (`fabricator outputs ok (6
checked)` both times); the phase ends `has(22,101,1) hostilenetworks:prediction
x0: ok`. SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},
{"count":1,"item":"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the
observed slots.

Visual: screenshots read-open 1 frame(s), sha256 a7d857e4012fcf1201ba97290833df9ef82bb57cd19d1e1c08f62c7d00fcf6ae, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50594642276`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50594642276/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`,
`fail input`, the inventory grid and hotbar, and the chat readout behind it
(`self_aware, data 1254`, the base-drop and prediction items) - matching the
parsed menu/FE/runtime/tier-data assertions of the same leg. Read-open by the
agent, verdict in `shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`),
and deployed by `gh-slice.sh mirror` to the port root: **83,536 B**, sha256
`b7694dcd99b3c3f6ed3dd05ad47d546d392f192b8e578229acef5d51e3064c94`, version-inside
0.2.44 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` is kept at the author
repository's bytes: the hosted package embeds the branch README and
`verify-sdk-package` refuses a tree that differs from it, so this section,
`CONTENT.md` and `RECEIPT.md` carry the accurate counts.

Coverage delta: gap-3 family row "other models" - iron_ore tested (unit table test +
e2e phase 50 above) beside zombie, skeleton, creeper, spider, drowned, phantom,
slime, cow, squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom,
snow_golem, iron_golem, evoker, vindicator, polar_bear, guardian, elder_guardian,
rabbit, blaze, magma_cube, ghast, shulker, wither_skeleton, wither, enderman,
ender_dragon, warden, zombified_piglin, hoglin, sheep, coal_ore, copper_ore,
diamond_ore, emerald_ore and gold_ore; the remaining 35 of the jar's 77
data-model rows remain not ported (three more block ores, the conditioned `bat`,
and the allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows).
Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row (the variant and the two conditions are recorded, not defects).

## Upstream defects fixed (0.2.44)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.44 (2026-12-20)

> **0.2.44 - the iron_ore block model.** Gains a forty-second data model and the
> sixth **block** model, hostilenetworks:iron_ore (from the jar's
> blocks/iron_ore.json: sim cost 256 FE/t, Prediction Matrix input, cobblestone x1
> base drop; one fabricator row raw_iron x12 - its deepslate variant is not
> carried, so attunement stays blocked, and the not_silk_touch upgrade condition
> and the block_data_models_enabled config gate are recorded, not modelled). 72
> unit tests; in game a self-aware iron_ore model ran inference twice (the
> chamber charged to its 2,000,000 cap first, FE fell by exactly 239 x 256 =
> 61,184 each run) merging its cobblestone into the base-drop slot that already
> held the gold_ore runs' x10 (asserted base_before + row + 1), and its two
> predictions fabricated raw_iron x12 each (merged x24) while the coal,
> raw_copper, diamond, emerald and raw_gold stacks and every earlier output
> stayed unchanged, with the inverted SELFTEST leg failing as required. Still
> not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining
> models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the block family: the next row from "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**lapis_ore** (jar `blocks/lapis_ore.json`: type `hostilenetworks:block_data_model`,
block `minecraft:lapis_ore` with the `minecraft:deepslate_lapis_ore` variant (not
carried), `sim_cost` 256, Prediction Matrix input, `minecraft:cobblestone` x1 base
drop, one fabricator row `minecraft:lapis_lazuli` x16, the `not_silk_touch` upgrade
condition and the `block_data_models_enabled` condition recorded, not modelled;
re-derive all values from the jar at the gate). Tier fit: `machines` - one
built-in table row in `runtime.rs` (`MODELS`), no new content, the same
chamber/fabricator assertions (sim_cost 256, so FE falls by 239 x 256 = 61,184
per run; the chamber is charged to its 2,000,000 cap first). In-game assertion:
a self-aware lapis_ore model (`modelset ... 1254 hostilenetworks:lapis_ore`,
readout exact including `model hostilenetworks:lapis_ore, tier self_aware, data
1254`) runs inference twice (FE -239x256 exactly each), the base-drop slot is
read first (it holds the iron_ore runs' cobblestone x12 - same item, so it
merges: assert `base_before + row + 1`), and the two predictions fabricate
`minecraft:lapis_lazuli` x16 each (merging to x32) while every earlier output is
asserted unchanged, with SELFTEST inversion still exiting 1 naming the observed
slots.

## Slice - lapis_ore block model row (0.2.45, 2026-12-20)

Gap 3 continues in the block family: the forty-third model and the **seventh block
model**, `hostilenetworks:lapis_ore`. Carried: `sim_cost` 256, Prediction Matrix
input, `minecraft:cobblestone` x1 base drop (no count field upstream), one
non-optional fabricator row `minecraft:lapis_lazuli` x16. The
`minecraft:deepslate_lapis_ore` variant is not carried (attunement stays blocked,
as with every entity variant); the `not_silk_touch` `upgrade_conditions` entry
belongs to the break side, which is gap 1, so it is recorded, not modelled; the
`block_data_models_enabled` `neoforge:conditions` entry is the mod's own config
gate, which this port does not carry, so it is recorded too.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blocks/lapis_ore.json` (805 B) in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): `type hostilenetworks:block_data_model`, `block minecraft:lapis_ore`,
`variants ["minecraft:deepslate_lapis_ore"]`, `sim_cost` 256, input
`hostilenetworks:prediction_matrix`, `base_drop {id minecraft:cobblestone}`, one
row `minecraft:lapis_lazuli` x16. The jar's `blocks/` census is 9 JSONs (coal,
copper, diamond, emerald, gold, iron, lapis, nether_quartz, redstone ores); the
whole data-model census is 77 rows.

Gate evidence: `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), manifest
0.2.44 at the gate, delivered package 83,536 B sha256 `b7694dcd…4c94`, registry
`main` entry head **0.2.43** (published 2026-12-20), open PR **#3256** carrying
0.2.44 (`submit/hostilenetworks-0.2.44`), and 0.2.45 unused.

What changed:
- `src/runtime.rs`: the `LAPIS_ORE` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move), plus the table
  test `the_lapis_ore_model_carries_upstreams_table` (name "Lapis Ore", sim_cost
  256, matrix input, cobblestone x1 base drop, exactly one fab row
  lapis_lazuli x16 and no second).
- `tools/e2e.sh`: phase 51 - the chamber is charged to its 2,000,000 cap first;
  the base-drop slot holds the iron_ore runs' `minecraft:cobblestone` x12 and a
  lapis_ore run banks the **same** item, so the slot merges and each run's base
  drop is asserted `base_before + row + 1`. A self-aware lapis_ore model (1254
  data) runs inference twice: `2000000 -> 1938816 -> 1877632` FE, exactly
  61,184 less each run (239 x 256), the base slot at x13 then x14. Each
  prediction is carried with the held-stack discipline (`putlapis0/1: Put
  hostilenetworks:prediction x1 in slot 0`) and fabricates row 0:
  `lapis_lazuli x16`, then `x32` (the one row merges in one slot), with the coal
  x32, raw_copper x32, diamond x12, emerald x12, raw_gold x24 and raw_iron x24
  stacks from the earlier block-model runs asserted unchanged in the same read
  (`expect_fab`, 7 checked). The header's phase list gained item 51 and the PASS
  summary line gained the lapis_ore clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.44 -> 0.2.45. `README.md` refreshed
  (43 model tables, 63 runtime tests, 34 of 77 rows remaining). No content file
  changed (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50600380907** (GitHub hosted, push-triggered by `prepare`, runner
  `ubuntu-24.04`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50600380907/`):
  fmt `EXIT:0`, 73 tests ran, the designed failure
  `the_lapis_ore_model_carries_upstreams_table ... FAILED` (`lapis_ore is
  carried`, runtime.rs:2362:60), `test result: FAILED. 72 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **50601263155** (GitHub hosted, push-triggered; mirrored under
  `run-50601263155/`): conclusion **success**, fmt/clippy `EXIT:0` (0 warnings),
  unit **73 passed** `EXIT:0`, `BUILD_CMP=identical` (83,700 B, both builds
  `538562bc9a5fbb5cf6a9ec07b7ddcc4050a77e8c6567e109962117febe47f77b`), check
  `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`, native-build on the released launcher `EXIT:0`
  (`native-7ec3f5b-f249770c6553 built and selected for its instance`).

In-game lapis_ore leg (mirrored `run-50601263155/e2e-human.log`):
`== a lapis_ore block model runs the same loop twice (gap 3 subset, 0.2.45) ==`;
`base-drop slot before the lapis_ore runs: minecraft:cobblestone x12`; `lapis_ore
model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:lapis_ore, tier self_aware, data
1254, slots [hostilenetworks:data_model x1, minecraft:cobblestone x12]`; runs 0-1
read `1938816` and `1877632` FE - exactly 61,184 less each (239 x 256) - with
the base slot at `minecraft:cobblestone x13`, `x14`; `putlapis0/1: Put
hostilenetworks:prediction x1 in slot 0`; the fabricator after row 0 reads
`[minecraft:coal x32, minecraft:raw_copper x32, minecraft:diamond x12,
minecraft:emerald x12, minecraft:raw_gold x24, minecraft:raw_iron x24,
minecraft:lapis_lazuli x16]` and after row 1 the same list with
`minecraft:lapis_lazuli x32` (`fabricator outputs ok (7 checked)` both times);
the phase ends `has(22,101,1) hostilenetworks:prediction x0: ok`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at
20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},
{"count":1,"item":"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the
observed slots.

Visual: screenshots read-open 1 frame(s), sha256 adc76f57085415b1af705242607c5afe212ba00e5590569d0044d78713f04a2c, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50601263155`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50601263155/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`,
`fail input`, the inventory grid and hotbar, and the chat readout behind it
(`self_aware, data 1254`) - matching the parsed menu/FE/runtime/tier-data
assertions of the same leg. Read-open by the agent, verdict in
`shots-verdict.txt`, PNG deleted locally.

CI: backend=github (push-triggered on test/github-actions-hostilenetworks, runner ubuntu-24.04; route check ROUTE_BACKEND=github); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`),
and deployed by `gh-slice.sh mirror` to the port root: **83,700 B**, sha256
`538562bc9a5fbb5cf6a9ec07b7ddcc4050a77e8c6567e109962117febe47f77b`, version-inside
0.2.45 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` was refreshed in this slice
and travels the test branch, so the hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - lapis_ore tested (unit table test +
e2e phase 51 above) beside zombie, skeleton, creeper, spider, drowned, phantom,
slime, cow, squid, pig, breeze, chicken, cod, witch, glow_squid, mooshroom,
snow_golem, iron_golem, evoker, vindicator, polar_bear, guardian, elder_guardian,
rabbit, blaze, magma_cube, ghast, shulker, wither_skeleton, wither, enderman,
ender_dragon, warden, zombified_piglin, hoglin, sheep, coal_ore, copper_ore,
diamond_ore, emerald_ore, gold_ore and iron_ore; the remaining 34 of the jar's 77
data-model rows remain not ported (two more block ores, the conditioned `bat`,
and the allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows).
Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row (the variant and the two conditions are recorded, not defects).

## Upstream defects fixed (0.2.45)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.45 (2026-12-20)

> **0.2.45 - the lapis_ore block model.** Gains a forty-third data model and the
> seventh **block** model, hostilenetworks:lapis_ore (from the jar's
> blocks/lapis_ore.json: sim cost 256 FE/t, Prediction Matrix input, cobblestone x1
> base drop; one fabricator row lapis_lazuli x16 - its deepslate variant is not
> carried, so attunement stays blocked, and the not_silk_touch upgrade condition
> and the block_data_models_enabled config gate are recorded, not modelled). 73
> unit tests; in game a self-aware lapis_ore model ran inference twice (the
> chamber charged to its 2,000,000 cap first, FE fell by exactly 239 x 256 =
> 61,184 each run) merging its cobblestone into the base-drop slot that already
> held the iron_ore runs' x12 (asserted base_before + row + 1), and its two
> predictions fabricated lapis_lazuli x16 each (merged x32) while the coal,
> raw_copper, diamond, emerald, raw_gold and raw_iron stacks and every earlier
> output stayed unchanged, with the inverted SELFTEST leg failing as required.
> Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining
> models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the block family: the next row from "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**nether_quartz_ore** (jar `blocks/nether_quartz_ore.json`: type
`hostilenetworks:block_data_model`, block `minecraft:nether_quartz_ore` (no variant in
the JSON), `sim_cost` 256, Prediction Matrix input, `minecraft:netherrack` x1 base
drop, one fabricator row `minecraft:quartz` x12, the `not_silk_touch` upgrade
condition and the `block_data_models_enabled` condition recorded, not modelled;
re-derive all values from the jar at the gate). Tier fit: `machines` - one built-in
table row in `runtime.rs` (`MODELS`), no new content. In-game assertion: a self-aware
nether_quartz_ore model (`modelset ... 1254 hostilenetworks:nether_quartz_ore`,
readout exact including `model hostilenetworks:nether_quartz_ore, tier self_aware,
data 1254`) runs inference twice (FE -239x256 exactly each, the chamber charged to its
2,000,000 cap first) with the base-drop slot **emptied first** (its netherrack cannot
merge with the lapis_ore runs' cobblestone), each run's netherrack asserted x1 then x2,
and the two predictions fabricate `minecraft:quartz` x12 each (merging to x24) while
every earlier output is asserted unchanged, with SELFTEST inversion still exiting 1
naming the observed slots.

## Slice - nether_quartz_ore block model row (0.2.46, 2026-12-20)

Gap 3 continues in the block family: the forty-fourth model and the **eighth block
model**, `hostilenetworks:nether_quartz_ore`. Carried: `sim_cost` 256, Prediction
Matrix input, `minecraft:netherrack` x1 base drop (no count field upstream), one
non-optional fabricator row `minecraft:quartz` x12. The JSON declares no
`variants` key; the `not_silk_touch` `upgrade_conditions` entry belongs to the
break side, which is gap 1, so it is recorded, not modelled; the
`block_data_models_enabled` `neoforge:conditions` entry is the mod's own config
gate, which this port does not carry, so it is recorded too.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blocks/nether_quartz_ore.json` (762 B) in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): `type hostilenetworks:block_data_model`, `block minecraft:nether_quartz_ore`,
no variants, `sim_cost` 256, input `hostilenetworks:prediction_matrix`,
`base_drop {id minecraft:netherrack}`, one row `minecraft:quartz` x12. The jar's
`blocks/` census is 9 JSONs (coal, copper, diamond, emerald, gold, iron, lapis,
nether_quartz, redstone ores); the whole data-model census is 77 rows.

Gate evidence: `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), manifest
0.2.45 at the gate, delivered package 83,700 B sha256 `538562bc…f77b`, registry
`main` entry head **0.2.45** (published 2026-12-20), PR **#3256** carrying
0.2.44 **MERGED** (2026-12-20T08:09:12Z), no open `submit/hostilenetworks-*`
PR, and 0.2.46 unused.

What changed:
- `src/runtime.rs`: the `NETHER_QUARTZ_ORE` const and its `MODELS` entry
  (appended last, so the saved model indices of existing worlds do not move),
  plus the table test `the_nether_quartz_ore_model_carries_upstreams_table`
  (name "Nether Quartz Ore", sim_cost 256, matrix input, netherrack x1 base
  drop, exactly one fab row quartz x12 and no second).
- `tools/e2e.sh`: phase 52 - the base-drop slot is emptied first (the lapis_ore
  runs' `minecraft:cobblestone` x14 cannot merge with netherrack) and asserted
  `cobblestone x0`; the chamber is charged to its 2,000,000 cap first; a
  self-aware nether_quartz_ore model (1254 data) runs inference twice:
  `2000000 -> 1938816 -> 1877632` FE, exactly 61,184 less each run (239 x 256),
  the base slot at netherrack x1 then x2. Each prediction is carried with the
  held-stack discipline (`putquartz0/1: Put hostilenetworks:prediction x1 in
  slot 0`) and fabricates row 0: `quartz x12`, then `x24` (the one row merges
  in one slot), with the coal x32, raw_copper x32, diamond x12, emerald x12,
  raw_gold x24, raw_iron x24 and lapis_lazuli x32 stacks from the earlier
  block-model runs asserted unchanged in the same read (`expect_fab`, 8
  checked). The header's phase list gained item 52 and the PASS summary line
  gained the nether_quartz_ore clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.45 -> 0.2.46. `README.md` refreshed
  (44 model tables, 64 runtime tests, 33 of 77 rows remaining). No content file
  changed (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- An aborted RED push **50607220570** failed only at `cargo fmt --check` (one
  hand-wrapped `assert_eq!` in the new test); the assert was joined to one line
  and the push re-prepared. It is not the recorded RED.
- RED run **50608899998** (GitHub hosted, push-triggered by `prepare`, runner
  `ubuntu-24.04`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50608899998/`):
  fmt `EXIT:0`, 74 tests ran, the designed failure
  `the_nether_quartz_ore_model_carries_upstreams_table ... FAILED`
  (`nether_quartz_ore is carried`, runtime.rs:2397),
  `test result: FAILED. 73 passed; 1 failed`, unit `EXIT:101`; e2e skipped by
  the `needs: ladder` gate.
- GREEN run **50610268484** (GitHub hosted, push-triggered; mirrored under
  `run-50610268484/`): conclusion **success**, fmt/clippy `EXIT:0` (0
  warnings), unit **74 passed** `EXIT:0`, `BUILD_CMP=identical` (83,901 B, both
  builds `2d308c8d8e27690a271e6a730fb3e39fb2541b19849ecfb9ddcc15e231ec2926`),
  check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`,
  SELFTEST `EXIT:1`, native-build on the released launcher `EXIT:0`
  (`native-7ec3f5b-0a9581ea718a built and selected for its instance`).

In-game nether_quartz_ore leg (mirrored `run-50610268484/e2e-human.log`):
`== a nether_quartz_ore block model runs the same loop twice (gap 3 subset,
0.2.46) ==`; `has(20,101,1) minecraft:cobblestone x0: ok` (the base slot emptied
first); `nether_quartz_ore model set: Simulation Chamber: 2000000 FE, runtime 0,
predictions 1, mode inference, fail input, model
hostilenetworks:nether_quartz_ore, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1]`; runs 0-1 read `1938816` and `1877632` FE -
exactly 61,184 less each (239 x 256) - with the base slot at
`minecraft:netherrack x1`, `x2`; `putquartz0/1: Put hostilenetworks:prediction
x1 in slot 0`; the fabricator after row 0 reads `[minecraft:coal x32,
minecraft:raw_copper x32, minecraft:diamond x12, minecraft:emerald x12,
minecraft:raw_gold x24, minecraft:raw_iron x24, minecraft:lapis_lazuli x32,
minecraft:quartz x12]` and after row 1 the same list with `minecraft:quartz
x24` (`fabricator outputs ok (8 checked)` both times); the phase ends
`has(22,101,1) hostilenetworks:prediction x0: ok`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction
at 20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},
{"count":1,"item":"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming
the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 19595b2921a35e9541143e94e7bdf2346e3294489b34bd3be368ec2e5229fb90, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50610268484`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50610268484/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their
items, `1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this
run: 1`, `fail input`, the inventory grid and hotbar, and the chat readout
behind it (`self_aware, data 1254`) - matching the parsed menu/FE/runtime/
tier-data assertions of the same leg. Read-open by the agent, verdict in
`shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full; ROUTE_RUNNER_LABEL=ubuntu-24.04; ROUTE_RATIONALE=github primary, GH active 14/20, GH core 91%); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical
(`BUILD_CMP=identical`), and deployed by `gh-slice.sh mirror` to the port root:
**83,901 B**, sha256
`2d308c8d8e27690a271e6a730fb3e39fb2541b19849ecfb9ddcc15e231ec2926`,
version-inside 0.2.46 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted),
`fits --build 7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt:
`RECEIPT.md`. No local build ran (hosted-only ladder ruling 2026-12-17).
`README.md` was refreshed in this slice and travels the test branch, so the
hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - nether_quartz_ore tested
(unit table test + e2e phase 52 above) beside zombie, skeleton, creeper,
spider, drowned, phantom, slime, cow, squid, pig, breeze, chicken, cod, witch,
glow_squid, mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear,
guardian, elder_guardian, rabbit, blaze, magma_cube, ghast, shulker,
wither_skeleton, wither, enderman, ender_dragon, warden, zombified_piglin,
hoglin, sheep, coal_ore, copper_ore, diamond_ore, emerald_ore, gold_ore,
iron_ore and lapis_ore; the remaining 33 of the jar's 77 data-model rows remain
not ported (one more block ore, the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows).
Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row (the absent variant and the two conditions are recorded, not
defects).

## Upstream defects fixed (0.2.46)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.46 (2026-12-20)

> **0.2.46 - the nether_quartz_ore block model.** Gains a forty-fourth data
> model and the eighth **block** model, hostilenetworks:nether_quartz_ore (from
> the jar's blocks/nether_quartz_ore.json: sim cost 256 FE/t, Prediction Matrix
> input, netherrack x1 base drop; one fabricator row quartz x12 - the JSON
> declares no variant, and the not_silk_touch upgrade condition and the
> block_data_models_enabled config gate are recorded, not modelled). 74 unit
> tests; in game a self-aware nether_quartz_ore model ran inference twice (the
> chamber charged to its 2,000,000 cap first, FE fell by exactly 239 x 256 =
> 61,184 each run) with the base-drop slot emptied first (its netherrack cannot
> merge with the lapis_ore runs' cobblestone), the netherrack asserted x1 then
> x2, and its two predictions fabricated quartz x12 each (merged x24) while the
> coal, raw_copper, diamond, emerald, raw_gold, raw_iron and lapis_lazuli stacks
> and every earlier output stayed unchanged, with the inverted SELFTEST leg
> failing as required. Still not ported: kill-driven model data, attunement
> (still blocked(no-player-handle-on-entity-interact) at this pin), the
> remaining models, the Deep Learner, the Data Center, Queue and redstone
> modes.

## Next slice

Gap 3 continues in the block family: the next row from "3. The other entity and block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**redstone_ore** (jar `blocks/redstone_ore.json`: type
`hostilenetworks:block_data_model`, block `minecraft:redstone_ore`,
`variants ["minecraft:deepslate_redstone_ore"]`, `sim_cost` 256, Prediction Matrix
input, `minecraft:cobblestone` x1 base drop, **three** fabricator rows
`minecraft:redstone` x16, `minecraft:repeater` x4 and `minecraft:comparator` x4,
the `not_silk_touch` upgrade condition and the `block_data_models_enabled`
condition recorded, not modelled; re-derive all values from the jar at the gate).
Tier fit: `machines` - one built-in table row in `runtime.rs` (`MODELS`), no new
content. In-game assertion: a self-aware redstone_ore model (`modelset ... 1254
hostilenetworks:redstone_ore`, readout exact including `model
hostilenetworks:redstone_ore, tier self_aware, data 1254`) runs inference twice
(FE -239x256 exactly each, the chamber charged to its 2,000,000 cap first) with
the base-drop slot **emptied first** (its cobblestone cannot merge with the
nether_quartz_ore runs' netherrack), each run's cobblestone asserted x1 then x2,
and each prediction fabricates **all three rows by index** (`redstone x16`,
`repeater x4`, `comparator x4` per prediction, merged x2 after the second) while
every earlier output is asserted unchanged, with SELFTEST inversion still
exiting 1 naming the observed slots.

## Slice - redstone_ore block model row (0.2.47, 2026-12-20)

Gap 3 continues in the block family: the forty-fifth model and the **ninth block
model**, `hostilenetworks:redstone_ore`. Carried: `sim_cost` 256, Prediction
Matrix input, `minecraft:cobblestone` x1 base drop (no count field upstream),
three non-optional fabricator rows `minecraft:redstone` x16,
`minecraft:repeater` x4 and `minecraft:comparator` x4. The JSON declares
`variants ["minecraft:deepslate_redstone_ore"]`; the variant is not carried
(attunement stays blocked), the `not_silk_touch` `upgrade_conditions` entry
belongs to the break side (gap 1), and the `block_data_models_enabled`
`neoforge:conditions` entry is the mod's own config gate - both recorded, not
modelled.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/blocks/redstone_ore.json` (980 B) in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record): type `hostilenetworks:block_data_model`, block `minecraft:redstone_ore`,
`variants ["minecraft:deepslate_redstone_ore"]`, `sim_cost` 256, input
`hostilenetworks:prediction_matrix`, `base_drop {id minecraft:cobblestone}`
(no count), three fabricator rows `minecraft:redstone` x16,
`minecraft:repeater` x4, `minecraft:comparator` x4, the `not_silk_touch`
upgrade condition and the `block_data_models_enabled` condition. The jar's
`blocks/` census is 9 JSONs (coal, copper, diamond, emerald, gold, iron, lapis,
nether_quartz, redstone ores); the whole data-model census is 77 rows.

Gate evidence: `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), manifest
0.2.46 at the gate, delivered package 83,901 B sha256 `2d308c8d…2926`, registry
`main` entry head **0.2.45** (published 2026-12-20), PR **#3306** carrying
0.2.46 **OPEN**, and 0.2.47 unused.

What changed:
- `src/runtime.rs`: the `REDSTONE_ORE` const and its `MODELS` entry (appended
  last, so the saved model indices of existing worlds do not move), plus the
  table test `the_redstone_ore_model_carries_upstreams_table` (name "Redstone
  Ore", sim_cost 256, matrix input, cobblestone x1 base drop, exactly three fab
  rows redstone x16 / repeater x4 / comparator x4, and no fourth).
- `tools/e2e.sh`: phase 53 - the base-drop slot is emptied first (the
  nether_quartz_ore runs' `minecraft:netherrack` x2 cannot merge with
  cobblestone) and asserted `minecraft:netherrack x0`; both machines are
  charged to their caps; a self-aware redstone_ore model (1254 data) runs
  inference twice: `2000000 -> 1938816 -> 1877632` FE, exactly 61,184 less
  each run (239 x 256), the base slot at `minecraft:cobblestone x1`, `x2`.
  Each run's own prediction fabricates row 0, and a two-stack typed through the
  harness's own model control (`modelset` on the fabricator slot) fabricates
  rows 1 and 2: redstone x16, repeater x4, comparator x4 after round 0 and
  x32/x8/x8 after round 1, with the coal x32, raw_copper x32, diamond x12,
  emerald x12, raw_gold x24, raw_iron x24, lapis_lazuli x32 and quartz x24
  stacks from the earlier block-model runs asserted unchanged in the same read
  (`expect_fab`, 11 checked). The header's phase list gained item 53 and the
  PASS summary line gained the redstone_ore clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.46 -> 0.2.47. `README.md` refreshed
  (45 model tables, 65 runtime tests, 32 of 77 rows remaining). No content
  file changed (`CONTENT.md` records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50618064013** (GitHub hosted, push-triggered by `prepare`, runner
  `ubuntu-24.04`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50618064013/`):
  fmt `EXIT:0`, 75 tests ran, the designed failure
  `the_redstone_ore_model_carries_upstreams_table ... FAILED`
  (`redstone_ore is carried`, runtime.rs:2430),
  `test result: FAILED. 74 passed; 1 failed`, unit `EXIT:101`; e2e skipped by
  the `needs: ladder` gate.
- GREEN run **50618812734** (GitHub hosted, push-triggered; mirrored under
  `run-50618812734/`): conclusion **success**, fmt/clippy `EXIT:0` (0
  warnings), unit **75 passed** `EXIT:0`, `BUILD_CMP=identical` (84,090 B, both
  builds `ef47c036…6160`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`,
  e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, native-build `EXIT:0`.

In-game redstone_ore leg (mirrored `run-50618812734/e2e-human.log`):
`== a redstone_ore block model runs the same loop twice (gap 3 subset,
0.2.47) ==`; `has(20,101,1) minecraft:netherrack x0: ok` (the base slot emptied
first); `redstone_ore model set: Simulation Chamber: 2000000 FE, runtime 0,
predictions 1, mode inference, fail input, model
hostilenetworks:redstone_ore, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1]`; runs 0-1 read `1938816` and `1877632` FE -
exactly 61,184 less each (239 x 256) - with the base slot at
`minecraft:cobblestone x1`, `x2`; `putredstone0/1: Put
hostilenetworks:prediction x1 in slot 0`; `typed the prediction stack: Slot 0:
Redstone Ore Data Model, 1254 data`; the fabricator after round 0 reads
`[coal x32, raw_copper x32, diamond x12, emerald x12, raw_gold x24, raw_iron
x24, lapis_lazuli x32, quartz x24, redstone x16, repeater x4, comparator x4]`
and after round 1 the same list with `redstone x32, repeater x8, comparator
x8` (`fabricator outputs ok (11 checked)` both times); the phase ends
`has(22,101,1) hostilenetworks:prediction x0: ok`. SELFTEST leg
(`e2e-selftest.log`): the early chamber inversion
`SELFTEST=1: a chamber with no energy must have produced loot (it has not)` +
`EXIT:1`.

Visual: screenshots read-open 1 frame(s), sha256 01f3b24d3e726eeb9e1799112bbf79938a9c144f3934827974784a1dad70f831, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50618812734`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50618812734/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their
items, `1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this
run: 1`, `fail input`, the inventory grid and hotbar, and the chat readout
behind it (`self_aware, data 1254`) - matching the parsed menu/FE/runtime/
tier-data assertions of the same leg. Read-open by the agent, verdict in
`shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full; ROUTE_RUNNER_LABEL=ubuntu-24.04; push-triggered run 50618812734 so no dispatch route line was printed; route probe at record time: GH queued fallback, active 29 >= limit 20, GH core 99%, Cloudflare ineligible (platform boundary), Sengi credits-exhausted, Groundbox quota-exhausted, CircleCI token invalid/suspended); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical
(`BUILD_CMP=identical`), and deployed by `gh-slice.sh mirror` to the port root:
**84,090 B**, sha256
`ef47c0364ef6c8c35e1b56ac32eaa6f4807880c2486510cc824f251e1ef26160`,
version-inside 0.2.47 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted),
`fits --build 7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt:
`RECEIPT.md`. No local build ran (hosted-only ladder ruling 2026-12-17).
`README.md` was refreshed in this slice and travels the test branch, so the
hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - redstone_ore tested
(unit table test + e2e phase 53 above) beside zombie, skeleton, creeper,
spider, drowned, phantom, slime, cow, squid, pig, breeze, chicken, cod, witch,
glow_squid, mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear,
guardian, elder_guardian, rabbit, blaze, magma_cube, ghast, shulker,
wither_skeleton, wither, enderman, ender_dragon, warden, zombified_piglin,
hoglin, sheep, coal_ore, copper_ore, diamond_ore, emerald_ore, gold_ore,
iron_ore, lapis_ore and nether_quartz_ore; the block family is complete (9 of
the jar's 9 block models) and the remaining 32 of the jar's 77 data-model rows
remain not ported (the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows).
Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row (the deepslate variant and the two conditions are recorded,
not defects).

## Upstream defects fixed (0.2.47)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.47 (2026-12-20)

> **0.2.47 - the redstone_ore block model.** Gains a forty-fifth data model and
> the ninth **block** model, hostilenetworks:redstone_ore (from the jar's
> blocks/redstone_ore.json: sim cost 256 FE/t, Prediction Matrix input,
> cobblestone x1 base drop; three fabricator rows redstone x16, repeater x4 and
> comparator x4 - the deepslate variant is not carried, and the not_silk_touch
> upgrade condition and the block_data_models_enabled config gate are recorded,
> not modelled). 75 unit tests; in game a self-aware redstone_ore model ran
> inference twice (both machines charged to their caps first, FE fell by
> exactly 239 x 256 = 61,184 each run) with the base-drop slot emptied first
> (its cobblestone cannot merge with the nether_quartz_ore runs' netherrack),
> the cobblestone asserted x1 then x2, and its two predictions fabricated row 0
> (redstone x16 each, x32 merged) while a harness-typed two-stack fabricated
> rows 1 and 2 (repeater x4 and comparator x4 each, x8 merged) with the coal,
> raw_copper, diamond, emerald, raw_gold, raw_iron, lapis_lazuli and quartz
> stacks and every earlier output unchanged, with the inverted SELFTEST leg
> failing as required. Still not ported: kill-driven model data, attunement
> (still blocked(no-player-handle-on-entity-interact) at this pin), the
> remaining models, the Deep Learner, the Data Center, Queue and redstone
> modes.

## Next slice

Gap 3 continues in the entity family: the block family is complete (9/9), so
take the twilightforest subfolder row **wraith** (jar
`data_models/twilightforest/wraith.json`: `sim_cost` 512, Prediction Matrix
input, `hostilenetworks:twilight_prediction` x1 base drop, one fabricator row
`minecraft:glowstone_dust` x32; the `neoforge:mod_loaded(twilightforest)`
condition recorded, not modelled) together with the **`twilight_prediction`
item carry** (item definition, model, texture, lang and tab entry, the same
shape 0.2.27 carried for nether/end), since that base-drop item does not exist
yet. Tier fit: `machines` - one built-in table row plus one carried item, no
new code surface. In-game assertion: give `hostilenetworks:twilight_prediction`
and read it back, a self-aware wraith model (`modelset ... 1254
hostilenetworks:wraith`, readout exact) runs inference twice (FE -239x512
each, the chamber at its 2,000,000 cap first) with the base-drop slot emptied
first (a new item cannot merge with the redstone_ore runs' cobblestone), each
run's `hostilenetworks:twilight_prediction` asserted x1 then x2, and the two
predictions fabricate `minecraft:glowstone_dust` x32 each (x64 merged) while
every earlier output stays unchanged, with SELFTEST inversion still exiting 1.

## Slice - wraith model row + twilight_prediction item carry (0.2.48, 2026-12-20)

Gap 3 continues in the entity family, first from the jar's `twilightforest/`
subfolder: the forty-sixth model, `hostilenetworks:wraith`, together with the
`hostilenetworks:twilight_prediction` item its base drop names (gap 7 subset,
the same shape 0.2.27 carried for nether/end). Carried: `sim_cost` 512,
Prediction Matrix input, `hostilenetworks:twilight_prediction` x1 base drop,
one non-optional fabricator row `minecraft:glowstone_dust` x32. The JSON's
`neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
model table is built in), `variants` is `[]`, and `name_color`/`display`/
`trivia` are cosmetic fields the port does not carry (as with every earlier
model).

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/wraith.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record; sha256 `dd56c109…f545`): entity `twilightforest:wraith`, `variants: []`,
`sim_cost` 512, input `hostilenetworks:prediction_matrix`, base drop
`hostilenetworks:twilight_prediction` x1, one fabricator row
`minecraft:glowstone_dust` x32. The `twilight_prediction` item's jar assets are
`assets/hostilenetworks/models/item/twilight_prediction.json` (110 B) and
`assets/hostilenetworks/textures/item/twilight_prediction.png` (489 B, 16x16
RGBA), with `item.hostilenetworks.twilight_prediction = Generalized Twilight
Prediction` in the lang file. The jar's `twilightforest/` folder holds 24 model
JSONs; the whole data-model census stays 77 rows.

Gate evidence `../_shared/evidence/hostilenetworks-wraith/gate.log`:
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), registry `main` head
**0.2.47** (published 2026-12-20, sha256 `ef47c036…6160`), no open
hostilenetworks PR, delivered package 84,090 B sha256 `ef47c036…6160`, and
0.2.48 unused. No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `WRAITH` const and its `MODELS` entry (appended last,
  so the saved model indices of existing worlds do not move), plus the table
  test `the_wraith_model_carries_upstreams_table` (name "Wraith", sim_cost 512,
  matrix input, twilight_prediction x1 base drop, exactly one fab row
  glowstone_dust x32 and no second).
- The `twilight_prediction` item carry: `data/hostilenetworks/horizon/item/
  twilight_prediction.json` (template `minecraft:paper`), `assets/
  hostilenetworks/items/twilight_prediction.json` (the 26.3 item definition),
  the jar's item model and texture, the lang line and the creative-tab entry.
- `tools/e2e.sh`: phase 54 - the base-drop slot is emptied first (the
  redstone_ore runs' `minecraft:cobblestone` x2 cannot merge with
  twilight_prediction) and asserted `cobblestone x0`; the chamber is charged
  to its 2,000,000 cap first; a self-aware wraith model (1254 data) runs
  inference twice: `2000000 -> 1877632 -> 1755264` FE, exactly 122,368 less
  each run (239 x 512), the base slot at twilight_prediction x1 then x2. Each
  prediction is carried with the held-stack discipline (`putwraith0/1: Put
  hostilenetworks:prediction x1 in slot 0`) and fabricates the one row:
  glowstone_dust x32 then x64 (merged in one slot), with the coal x32,
  raw_copper x32, diamond x12, emerald x12, raw_gold x24, raw_iron x24,
  lapis_lazuli x32, quartz x24, redstone x32, repeater x8 and comparator x8
  stacks from the earlier runs asserted unchanged in the same read
  (`expect_fab`, 12 checked). The item phase also gives
  `hostilenetworks:twilight_prediction` and reads it back. The header's phase
  list gained item 54 and the PASS summary line gained the wraith clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.47 -> 0.2.48. `README.md` refreshed
  (46 model tables, 66 runtime tests, 31 of 77 rows remaining). `CONTENT.md`
  records the carried item files.

TDD record (hosted, one RED then GREEN):
- RED run **50628085679** (GitHub hosted, push-triggered by `prepare`, runner
  `ubuntu-24.04`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50628085679/`):
  fmt `EXIT:0`, 76 tests ran, the designed failure
  `the_wraith_model_carries_upstreams_table ... FAILED` (`wraith is carried`),
  `test result: FAILED. 75 passed; 1 failed`, unit `EXIT:101`; e2e skipped by
  the `needs: ladder` gate.
- GREEN run **50629202118** (GitHub hosted, push-triggered; mirrored under
  `run-50629202118/`): conclusion **success**, fmt/clippy `EXIT:0` (0
  warnings), unit **76 passed** `EXIT:0`, `BUILD_CMP=identical` (85,827 B, both
  builds `4c61c6661ce08314775e10cd94ad403437e72acbfc8cd7ae1fc5dee66559611c`),
  check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`,
  SELFTEST `EXIT:1`, native-build `EXIT:0`.

In-game wraith leg (mirrored `run-50629202118/e2e-human.log`):
`== a wraith model runs the same loop twice (gap 3 subset, 0.2.48) ==`;
`wraith model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1,
mode inference, fail input, model hostilenetworks:wraith, tier self_aware,
data 1254, slots [hostilenetworks:data_model x1]`; runs 0-1 read `1877632`
and `1755264` FE - exactly 122,368 less each (239 x 512) - with the base slot
at `hostilenetworks:twilight_prediction x1`, `x2`; `putwraith0/1: Put
hostilenetworks:prediction x1 in slot 0`; the fabricator after row 0 reads
`[minecraft:coal x32, minecraft:raw_copper x32, minecraft:diamond x12,
minecraft:emerald x12, minecraft:raw_gold x24, minecraft:raw_iron x24,
minecraft:lapis_lazuli x32, minecraft:quartz x24, minecraft:redstone x32,
minecraft:repeater x8, minecraft:comparator x8, minecraft:glowstone_dust x32]`
and after the second `minecraft:glowstone_dust x64` with every earlier stack
unchanged (`fabricator outputs ok (12 checked)` both times). The item phase
printed `hostilenetworks:twilight_prediction x1: ok`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction
at 20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},
{"count":1,"item":"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming
the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 5d39defb4be23ba8f24d72fe3c4dd7b059006213ba502ffab38ac1b7b2dfc712, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50629202118`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50629202118/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their
items, `1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this
run: 1`, `fail input`, the inventory grid and hotbar, and the chat readout
behind it (`self_aware, data 1254`) - matching the parsed menu/FE/runtime/
tier-data assertions of the same leg. Read-open by the agent, verdict in
`shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full; ROUTE_RUNNER_LABEL=ubuntu-24.04; ROUTE_RATIONALE=github primary, GH active 18/20, GH core 85%); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical
(`BUILD_CMP=identical`), and deployed by `gh-slice.sh mirror` to the port root:
**85,827 B**, sha256
`4c61c6661ce08314775e10cd94ad403437e72acbfc8cd7ae1fc5dee66559611c`,
version-inside 0.2.48 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted),
`fits --build 7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt:
`RECEIPT.md`. No local build ran (hosted-only ladder ruling 2026-12-17).
`README.md` was refreshed in this slice and travels the test branch, so the
hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - wraith tested (unit table
test + e2e phase 54 above) beside zombie, skeleton, creeper, spider, drowned,
phantom, slime, cow, squid, pig, breeze, chicken, cod, witch, glow_squid,
mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear, guardian,
elder_guardian, rabbit, blaze, magma_cube, ghast, shulker, wither_skeleton,
wither, enderman, ender_dragon, warden, zombified_piglin, hoglin, sheep,
coal_ore, copper_ore, diamond_ore, emerald_ore, gold_ore, iron_ore, lapis_ore,
nether_quartz_ore and redstone_ore; gap-7 family row - `twilight_prediction`
tested (item readback + wraith base drop). The remaining 31 of the jar's 77
data-model rows remain not ported (the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows).
Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row (the twilightforest condition is recorded, not a defect).

## Upstream defects fixed (0.2.48)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.48 (2026-12-20)

> **0.2.48 - the wraith model and the twilight_prediction item.** Gains a
> forty-sixth data model, hostilenetworks:wraith (the first from the jar's
> twilightforest subfolder: sim cost 512 FE/t, Prediction Matrix input,
> twilight_prediction x1 base drop; one fabricator row glowstone_dust x32 -
> the twilightforest-loaded condition is recorded, not modelled), and carries
> hostilenetworks:twilight_prediction as an ordinary item (jar item model and
> texture, 26.3 item definition, lang, creative tab). 76 unit tests; in game a
> self-aware wraith model ran inference twice (the chamber charged to its
> 2,000,000 cap first, FE fell by exactly 239 x 512 = 122,368 each run) with
> the base-drop slot emptied first (its twilight_prediction cannot merge with
> the redstone_ore runs' cobblestone), the twilight_prediction asserted x1
> then x2, and its two predictions fabricated glowstone_dust x32 each (x64
> merged) while every earlier output stayed unchanged, with the inverted
> SELFTEST leg failing as required. Still not ported: kill-driven model data,
> attunement (still blocked(no-player-handle-on-entity-interact) at this pin),
> the remaining models, the Deep Learner, the Data Center, Queue and redstone
> modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the
twilightforest subfolder (23 of its 24 rows remain; re-derive at the gate) -
take **fire_beetle** (jar `data_models/twilightforest/fire_beetle.json`:
`variants: []`, `sim_cost` 512, Prediction Matrix input,
`hostilenetworks:twilight_prediction` x1 base drop (now carried), one
non-optional fabricator row `minecraft:gunpowder` x32 and the optional
`reliquary:catalyzing_gland` x2 excluded - Reliquary is not ported). Tier fit:
`machines` - one built-in table row in `runtime.rs` (`MODELS`), no new content.
In-game assertion: a self-aware fire_beetle model (`modelset ... 1254
hostilenetworks:fire_beetle`, readout exact including `model
hostilenetworks:fire_beetle, tier self_aware, data 1254`) runs inference twice
(FE -239x512 exactly each, the chamber charged to its 2,000,000 cap first;
the base-drop slot is NOT emptied - the wraith runs' twilight_prediction x2
is the same item and merges, asserted base_before + row + 1) and its two
predictions fabricate gunpowder x32 each (x64 merged) while every earlier
output is asserted unchanged, with SELFTEST inversion still exiting 1 naming
the observed slots.

## Slice - fire_beetle model row (0.2.49, 2026-12-20)

Gap 3 continues in the entity family, second from the jar's `twilightforest/`
subfolder: the forty-seventh model, `hostilenetworks:fire_beetle`. Carried:
`sim_cost` 512, Prediction Matrix input, `hostilenetworks:twilight_prediction`
x1 base drop (carried since 0.2.48), one non-optional fabricator row
`minecraft:gunpowder` x32; the optional `reliquary:catalyzing_gland` x2 is
excluded (Reliquary is not ported). The JSON's
`neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
model table is built in), `variants` is `[]`, and `name_color`/`display`/
`trivia` are cosmetic fields the port does not carry (as with every earlier
model).

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/fire_beetle.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record; sha256 `dd56c109…f545`): entity `twilightforest:fire_beetle`,
`variants: []`, `sim_cost` 512, input `hostilenetworks:prediction_matrix`, base
drop `hostilenetworks:twilight_prediction` x1, fabricator rows
`minecraft:gunpowder` x32 (non-optional) and `reliquary:catalyzing_gland` x2
(`optional: true`, excluded). The jar's `twilightforest/` folder holds 24 model
JSONs; the whole data-model census stays 77 rows.

Gate evidence: `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), registry
`main` head **0.2.47**, open hostilenetworks PR **#3360** carrying **0.2.48**
(`submit/hostilenetworks-0.2.48`, "Update hostilenetworks 0.2.48"), delivered
package at the gate 85,827 B sha256 `4c61c666…611c`, and 0.2.49 unused. No PR
was opened or touched.

What changed:
- `src/runtime.rs`: the `FIRE_BEETLE` const and its `MODELS` entry (appended
  last, so the saved model indices of existing worlds do not move), plus the
  table test `the_fire_beetle_model_carries_upstreams_table` (name "Fire
  Beetle", sim_cost 512, matrix input, twilight_prediction x1 base drop,
  exactly one fab row gunpowder x32 and no second).
- `tools/e2e.sh`: phase 55 - the base-drop slot is NOT emptied (the wraith
  runs' twilight_prediction is the same item): `base_before` is asserted x2 and
  each run's count asserted `base_before + row + 1` (x3 then x4); the chamber is
  charged to its 2,000,000 cap first; a self-aware fire_beetle model (1254
  data) runs inference twice: `2000000 -> 1877632 -> 1755264` FE, exactly
  122,368 less each run (239 x 512). Each prediction is carried with the
  held-stack discipline (`putfirebeetle0/1: Put hostilenetworks:prediction x1
  in slot 0`) and fabricates the one row: gunpowder x32 then x64 (merged in one
  slot), with the coal x32, raw_copper x32, diamond x12, emerald x12, raw_gold
  x24, raw_iron x24, lapis_lazuli x32, quartz x24, redstone x32, repeater x8,
  comparator x8 and glowstone_dust x64 stacks from the earlier runs asserted in
  the same read (`expect_fab`, 13 checked). The header's phase list gained item
  55 and the PASS summary line gained the fire_beetle clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.48 -> 0.2.49. `README.md` refreshed
  (47 model tables, 67 runtime tests, 30 of 77 rows remaining). `CONTENT.md`
  records that no content file changed.

TDD record (hosted, one RED then GREEN):
- RED run **50638108704** (GitHub hosted, push-triggered by `prepare`, runner
  `ubuntu-24.04`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50638108704/`):
  fmt `EXIT:0`, 76 tests ran, the designed failure
  `the_fire_beetle_model_carries_upstreams_table ... FAILED` (`fire_beetle is
  carried`), `test result: FAILED. 76 passed; 1 failed`, unit `EXIT:101`; e2e
  skipped by the `needs: ladder` gate.
- GREEN run **50639349303** (GitHub hosted, push-triggered; mirrored under
  `run-50639349303/`): conclusion **success**, fmt/clippy `EXIT:0` (0
  warnings), unit **77 passed** `EXIT:0`, `BUILD_CMP=identical` (86,059 B, both
  builds `9094d812…a8f0`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`,
  e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, native-build `EXIT:0`.

In-game fire_beetle leg (mirrored `run-50639349303/e2e-human.log`):
`== a fire_beetle model runs the same loop twice (gap 3 subset, 0.2.49) ==`;
`fire_beetle model set: Simulation Chamber: 2000000 FE, runtime 0, predictions
1, mode inference, fail input, model hostilenetworks:fire_beetle, tier
self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x2]`; runs 0-1 read `1877632` and
`1755264` FE - exactly 122,368 less each (239 x 512) - with the base slot at
`hostilenetworks:twilight_prediction x3`, `x4`; `putfirebeetle0/1: Put
hostilenetworks:prediction x1 in slot 0`; the fabricator after row 0 carries
`minecraft:glowstone_dust x64, minecraft:gunpowder x32` and after the second
`minecraft:gunpowder x64` with every earlier stack unchanged (`fabricator
outputs ok (13 checked)` both times). SELFTEST leg (`e2e-selftest.log`):
`FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 51e0c3d56866b7fc8724e6b1dfb0da82fa2fcb483874a2ee64524cd71e2dda9b, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50639349303`, downloaded
to `../_shared/evidence/hostilenetworks/shots-50639349303/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their
items, `1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this
run: 1`, `fail input`, the inventory grid and hotbar, and the chat readout
behind it - matching the parsed menu/FE/runtime assertions of the same leg.
Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted locally.

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical
(`BUILD_CMP=identical`), and deployed by `gh-slice.sh mirror` to the port root:
**86,059 B**, sha256
`9094d812f67e15aa377cd094db15ba2d12471d965628de6c4b5673950cf9a8f0`,
version-inside 0.2.49 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted),
`fits --build 7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt:
`RECEIPT.md`. No local build ran (hosted-only ladder ruling 2026-12-17).
`README.md` was refreshed in this slice and travels the test branch, so the
hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - fire_beetle tested (unit
table test + e2e phase 55 above) beside zombie, skeleton, creeper, spider,
drowned, phantom, slime, cow, squid, pig, breeze, chicken, cod, witch,
glow_squid, mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear,
guardian, elder_guardian, rabbit, blaze, magma_cube, ghast, shulker,
wither_skeleton, wither, enderman, ender_dragon, warden, zombified_piglin,
hoglin, sheep, wraith, coal_ore, copper_ore, diamond_ore, emerald_ore, gold_ore,
iron_ore, lapis_ore, nether_quartz_ore and redstone_ore; gap-7 family row
unchanged (`twilight_prediction` already tested). The remaining 30 of the jar's
77 data-model rows remain not ported (the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows).
Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row.

## Upstream defects fixed (0.2.49)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.49 (2026-12-20)

> **0.2.49 - the fire_beetle model.** Gains a forty-seventh data model,
> hostilenetworks:fire_beetle (the second from the jar's twilightforest
> subfolder: sim cost 512 FE/t, Prediction Matrix input, twilight_prediction x1
> base drop; one fabricator row gunpowder x32 - the twilightforest-loaded
> condition is recorded, not modelled, and the optional reliquary row is left
> out). 77 unit tests; in game a self-aware fire_beetle model ran inference
> twice (the chamber charged to its 2,000,000 cap first, FE fell by exactly
> 239 x 512 = 122,368 each run) merging its twilight_prediction into the
> base-drop slot the wraith runs left at x2 (asserted x3 then x4), its two
> predictions fabricating gunpowder x32 each (x64 merged) while every earlier
> output stayed unchanged, with the inverted SELFTEST leg failing as required.
> Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining
> models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next row from the twilightforest
subfolder (22 of its 24 remain; re-derive at the gate) - take **kobold** (jar
`data_models/twilightforest/kobold.json`: `variants: []`, `sim_cost` 512,
Prediction Matrix input, `hostilenetworks:twilight_prediction` x1 base drop,
three non-optional fabricator rows `minecraft:wheat` x32, `minecraft:gold_nugget`
x16, `minecraft:candle` x8 - all vanilla items, no new content). Tier fit:
`machines` - one built-in table row in `runtime.rs` (`MODELS`), no new content.
In-game assertion: a self-aware kobold model (`modelset ... 1254
hostilenetworks:kobold`, readout exact including `model hostilenetworks:kobold,
tier self_aware, data 1254`) runs inference twice (FE -239x512 exactly each,
the chamber charged to its 2,000,000 cap first; the base-drop slot is NOT
emptied - the wraith/fire_beetle runs' twilight_prediction is the same item,
asserted base_before + row + 1) and its predictions fabricate wheat x32 each
(x64 merged), then a harness-typed prediction fabricates rows 1 and 2
(gold_nugget x16, candle x8), with every earlier output unchanged, and
SELFTEST inversion still exiting 1 naming the observed slots.

## Slice - kobold model row (0.2.50, 2026-12-20)

Gap 3 continues in the entity family, third from the jar's `twilightforest/`
subfolder: the forty-eighth model, `hostilenetworks:kobold`. Carried: `sim_cost`
512, Prediction Matrix input, `hostilenetworks:twilight_prediction` x1 base drop
(carried since 0.2.48), three non-optional fabricator rows `minecraft:wheat`
x32, `minecraft:gold_nugget` x16, `minecraft:candle` x8 - all vanilla items. The
JSON's `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled
(the model table is built in), `variants` is `[]`, and `name_color`/`display`/
`trivia` are cosmetic fields the port does not carry (as with every earlier
model).

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/kobold.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record; sha256 `dd56c109…f545`): entity `twilightforest:kobold`,
`variants: []`, `sim_cost` 512, input `hostilenetworks:prediction_matrix`, base
drop `hostilenetworks:twilight_prediction` x1, fabricator rows
`minecraft:wheat` x32, `minecraft:gold_nugget` x16, `minecraft:candle` x8 (all
non-optional). The jar's `twilightforest/` folder holds 24 model JSONs; the
whole data-model census stays 77 rows.

Gate evidence: `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), registry
`main` head **0.2.48**, open hostilenetworks PR **#3380** carrying **0.2.49**
(`submit/hostilenetworks-0.2.49`, "Update hostilenetworks 0.2.49"), delivered
package at the gate 86,059 B sha256 `9094d812…a8f0`, manifest 0.2.49, and
0.2.50 unused. No PR was opened or touched.

Dispatch admission: the GitHub circuit was open on a foreign queue-stalled run
(`50643681387`, no run created); after it expired the first dispatch was
refused on queue backlog (20/20 queued) and was dispatched with the operator
bypass `GHSLICE_ADMISSION_BYPASS=1` (`ROUTE_ADMISSION backend=github
allowed=yes reason=queue-backlog-bypassed`), `ROUTE_DECISION backend=github
kind=full runner_label=ubuntu-24.04`.

What changed:
- `src/runtime.rs`: the `KOBOLD` const and its `MODELS` entry (appended last, so
  the saved model indices of existing worlds do not move), plus the table test
  `the_kobold_model_carries_upstreams_table` (name "Kobold", sim_cost 512,
  matrix input, twilight_prediction x1 base drop, exactly three fab rows - wheat
  x32, gold_nugget x16, candle x8 - and none at index 3).
- `tools/e2e.sh`: phase 56 - the base-drop slot is NOT emptied (the fire_beetle
  runs' twilight_prediction is the same item): `base_before` is asserted x4 and
  each run's count asserted `base_before + row + 1` (x5 then x6); both machines
  are charged to their caps first; a self-aware kobold model (1254 data) runs
  inference twice: `2000000 -> 1877632 -> 1755264` FE, exactly 122,368 less each
  run (239 x 512). Each run's prediction is carried with the held-stack
  discipline (`putkobold0/1: Put hostilenetworks:prediction x1 in slot 0`) and
  fabricates row 0 (wheat x32 then x64); a harness-typed two-stack then
  fabricates rows 1 and 2 (gold_nugget x16 then x32, candle x8 then x16), with
  the coal x32, raw_copper x32, diamond x12, emerald x12, raw_gold x24,
  raw_iron x24, lapis_lazuli x32, quartz x24, redstone x32, repeater x8,
  comparator x8, glowstone_dust x64 and gunpowder x64 stacks from the earlier
  runs asserted in the same read (`expect_fab`, 16 checked). The header's phase
  list gained item 56 and the PASS summary line gained the kobold clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.49 -> 0.2.50. `README.md` refreshed
  (48 model tables, 68 runtime tests, 29 of 77 rows remaining). `CONTENT.md`
  records that no content file changed.

TDD record (hosted, one RED then GREEN):
- RED run **50647133704** (GitHub hosted, push-triggered by `prepare`, runner
  `ubuntu-24.04`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50647133704/`):
  fmt `EXIT:0`, 78 tests ran, the designed failure
  `the_kobold_model_carries_upstreams_table ... FAILED` (`kobold is carried`,
  panicked at src/runtime.rs:2546), `test result: FAILED. 77 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **50648960276** (GitHub hosted, push-triggered; mirrored under
  `run-50648960276/`): conclusion **success**, fmt/clippy `EXIT:0` (0
  warnings), unit **78 passed** `EXIT:0`, `BUILD_CMP=identical` (86,285 B, both
  builds `fdcde9c6…6abac`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`,
  e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, native-build `EXIT:0`.

In-game kobold leg (mirrored `run-50648960276/e2e-human.log`):
`== a kobold model runs the same loop twice (gap 3 subset, 0.2.50) ==`;
`kobold model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1,
mode inference, fail input, model hostilenetworks:kobold, tier self_aware, data
1254, slots [hostilenetworks:data_model x1, hostilenetworks:twilight_prediction
x4]`; runs 0-1 read `1877632` and `1755264` FE - exactly 122,368 less each
(239 x 512) - with the base slot at `hostilenetworks:twilight_prediction x5`,
`x6`; `putkobold0/1: Put hostilenetworks:prediction x1 in slot 0`; `typed the
prediction stack: Slot 0: Kobold Data Model, 1254 data`; the fabricator after
round 0 carries `fabricator outputs ok (16 checked)` ending `minecraft:wheat
x32, minecraft:gold_nugget x16, minecraft:candle x8` and after round 1
`minecraft:wheat x64, minecraft:gold_nugget x32, minecraft:candle x16` with
every earlier stack unchanged. SELFTEST leg (`e2e-selftest.log`): `FAIL:
expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 c05b324d1207f1d40c8e294e5af80df677bc61a0e24882d09679d124b605aee4, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50648960276`, downloaded
to `../_shared/evidence/hostilenetworks/shots-50648960276/`): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their
items, `1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this
run: 1`, `fail input`, the inventory grid and hotbar, and the chat readout
behind it - matching the parsed menu/FE/runtime assertions of the same leg (the
zombie run at 1,969,408 FE). Read-open by the agent, verdict in
`shots-verdict.txt`, PNG deleted locally (manifest + verdict file are the text
record).

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical
(`BUILD_CMP=identical`), and deployed by `gh-slice.sh mirror` to the port root:
**86,285 B**, sha256
`fdcde9c63dd33b144648582dbe05b17b29bdcac42d89077f1c34257c4cb6abac`,
version-inside 0.2.50 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted),
`fits --build 7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt:
`RECEIPT.md`. No local build ran (hosted-only ladder ruling 2026-12-17).
`README.md` was refreshed in this slice and travels the test branch, so the
hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - kobold tested (unit table
test + e2e phase 56 above) beside zombie, skeleton, creeper, spider, drowned,
phantom, slime, cow, squid, pig, breeze, chicken, cod, witch, glow_squid,
mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear, guardian,
elder_guardian, rabbit, blaze, magma_cube, ghast, shulker, wither_skeleton,
wither, enderman, ender_dragon, warden, zombified_piglin, hoglin, sheep, wraith,
fire_beetle, coal_ore, copper_ore, diamond_ore, emerald_ore, gold_ore, iron_ore,
lapis_ore, nether_quartz_ore and redstone_ore; gap-7 family row unchanged
(`twilight_prediction` already tested). The remaining 29 of the jar's 77
data-model rows remain not ported (the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal/twilightforest subfolder rows).
Gap 1 stays `blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row.

## Upstream defects fixed (0.2.50)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.50 (2026-12-20)

> **0.2.50 - the kobold model.** Gains a forty-eighth data model,
> hostilenetworks:kobold (the third from the jar's twilightforest subfolder:
> sim cost 512 FE/t, Prediction Matrix input, twilight_prediction x1 base drop;
> three fabricator rows, all vanilla - wheat x32, gold nugget x16, candle x8 -
> and the twilightforest-loaded condition is recorded, not modelled). 78 unit
> tests; in game a self-aware kobold model ran inference twice (both machines
> charged to their caps first, FE fell by exactly 239 x 512 = 122,368 each run)
> merging its twilight_prediction into the base-drop slot the fire_beetle runs
> left at x4 (asserted x5 then x6), its two predictions fabricating wheat x32
> each (x64 merged), then a harness-typed prediction fabricated rows 1 and 2
> (gold nugget x16, candle x8, each doubled after the second round) while every
> earlier output stayed unchanged, with the inverted SELFTEST leg failing as
> required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining
> models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next row from the twilightforest
subfolder (21 of its 24 remain; re-derive at the gate) - take **redcap** (jar
`data_models/twilightforest/redcap.json`: `variants:
["twilightforest:redcap_sapper"]` not carried, `sim_cost` 512, Prediction
Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, two
non-optional fabricator rows `minecraft:coal` x32 and `minecraft:iron_pickaxe`
x1 - all vanilla items, no new content). Tier fit: `machines` - one built-in
table row in `runtime.rs` (`MODELS`), no new content. In-game assertion: a
self-aware redcap model (`modelset ... 1254 hostilenetworks:redcap`, readout
exact including `model hostilenetworks:redcap, tier self_aware, data 1254`)
runs inference twice (FE -239x512 exactly each, the chamber charged to its
2,000,000 cap first; the base-drop slot is NOT emptied - the kobold runs'
twilight_prediction is the same item, asserted base_before + row + 1) and its
predictions fabricate coal x32 each (merging with the coal_ore runs' x32 into
x64 then x96), then a harness-typed prediction fabricates row 1 (iron_pickaxe
x1 each, x2 merged), with every earlier output unchanged, and SELFTEST
inversion still exiting 1 naming the observed slots.

## Slice - redcap model row (0.2.51, 2026-12-20)

Gap 3 continued in the entity family, fourth from the jar's `twilightforest/`
subfolder: the forty-ninth model, `hostilenetworks:redcap`. Carried: `sim_cost`
512, Prediction Matrix input, `hostilenetworks:twilight_prediction` x1 base drop,
two non-optional fabricator rows `minecraft:coal` x32 and `minecraft:iron_pickaxe`
x1 - all vanilla items. The JSON's `neoforge:mod_loaded(twilightforest)` condition
is recorded, not modelled (the model table is built in), `variants`
(`twilightforest:redcap_sapper`) are not carried, and `name_color`/`display`/
`trivia` are cosmetic fields the port does not carry (as with every earlier model).

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/redcap.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
entity `twilightforest:redcap`, `variants: ["twilightforest:redcap_sapper"]`,
`sim_cost` 512, input `hostilenetworks:prediction_matrix`, base drop
`hostilenetworks:twilight_prediction` x1, fabricator rows `minecraft:coal` x32 and
`minecraft:iron_pickaxe` x1 (both non-optional). The jar's `twilightforest/`
folder holds 24 model JSONs (20 remain uncarried); the whole data-model census
stays 77 rows.

Gate evidence `../_shared/evidence/hostilenetworks-redcap/gate.log`:
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already
ported - a continuation slice), registry `main` head **0.2.50** (the kobold
slice has merged; no open hostilenetworks PR), delivered package at the gate
86,285 B sha256 `fdcde9c6…6abac`, manifest 0.2.50, and 0.2.51 unused.

What changed:
- `src/runtime.rs`: the `REDCAP` const and its `MODELS` entry (appended last, so
  the saved model indices of existing worlds do not move), plus the table test
  `the_redcap_model_carries_upstreams_table` (name "Redcap", sim_cost 512,
  matrix input, twilight_prediction x1 base drop, exactly two fab rows - coal
  x32, iron_pickaxe x1 - and none at index 2).
- `tools/e2e.sh`: phase 57 - a self-aware redcap model (1254 data) runs
  inference twice, each asserted at exactly -239 x 512 FE, both machines charged
  to their caps first; the base-drop slot is NOT emptied (the kobold runs'
  twilight_prediction is the same item): `base_before` asserted x6 and each run
  `base_before + row + 1` (x7, x8); each run's prediction fabricates row 0 (coal
  x32: x64 then x96 split across two slots); the wheat, candle and gunpowder
  stacks are parked in the inventory first (asserted there) so the split and two
  pickaxe slots have room; a harness-typed two-stack fabricates row 1 twice
  (iron_pickaxe x1 per slot, x2 summed). The header's phase list gained item 57
  and the PASS summary line gained the redcap clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.50 -> 0.2.51. `README.md` refreshed
  (49 model tables, 69 runtime tests, 28 of 77 rows remaining). `CONTENT.md`
  records that no content file changed.

TDD record (hosted, one RED then three GREEN attempts, the last green):
- RED run **50657466274** (GitHub hosted, push-triggered by `prepare`, runner
  `ubuntu-24.04`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50657466274/`):
  fmt `EXIT:0`, 79 tests ran, the designed failure
  `the_redcap_model_carries_upstreams_table ... FAILED` (`redcap is carried`,
  panicked at src/runtime.rs:2593), `test result: FAILED. 78 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN attempt 1 run **50658464936**: ladder green (79 passed), e2e failed in
  the new phase - round 1's coal fabrication was refused (`fail output`) because
  the 16-slot grid was full and the coal stack already held 64: the brief's
  "x96 merged" needs a free slot. Harness fix: park two kobold stacks first.
- GREEN attempt 2 run **50665956939**: ladder green, e2e failed again - the
  second iron_pickaxe fabrication had no slot: a pickaxe is unstackable (max 1),
  so the brief's "x1 each, x2 merged" is two slots, not one merge. Harness fix:
  park three stacks, fabricate row 1 twice, assert x1 per slot and x2 summed.
- GREEN run **50672747982** (GitHub hosted, push-triggered; mirrored under
  `run-50672747982/`): conclusion **success**, fmt/clippy `EXIT:0` (0 warnings),
  unit **79 passed** `EXIT:0`, `BUILD_CMP=identical` (86,474 B, both builds
  `d598d37d…3954`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e
  `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, native-build `EXIT:0`.

In-game redcap leg (mirrored `run-50672747982/e2e-human.log`):
`== a redcap model runs the same loop twice (gap 3 subset, 0.2.51) ==`;
`redcap model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:redcap, tier self_aware, data 1254,
slots [hostilenetworks:data_model x1, hostilenetworks:twilight_prediction x6]`;
runs read `1877632` and `1755264` FE - exactly 122,368 less each (239 x 512) -
with the base slot at `twilight_prediction x7` then `x8`; `putredcap0/1: Put
hostilenetworks:prediction x1 in slot 0`; `typed the prediction stack: Slot 0:
Redcap Data Model, 1254 data`; the fabricator carried coal x64 then x96 (two
slots) and iron_pickaxe x1 then x2 (two slots), every earlier stack unchanged;
prediction x0 at the end. SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 b26f9c505d7733ae97c5659a3d220d911d20dafaa40b2486bd14be4a155c9c57, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50672747982`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50672747982/`, 90,022 B): the
Simulation Chamber's own screen rendered - the title, the four slot boxes with
their items, `1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions
this run: 1`, `fail input`, the inventory grid and hotbar, and the chat readout
behind it - matching the parsed menu/FE/runtime assertions of the same leg (the
zombie run at 1,969,408 FE). Read-open by the agent, verdict in
`shots-verdict.txt`, PNG deleted locally (manifest + verdict file are the text
record).

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical
(`BUILD_CMP=identical`), and deployed by `gh-slice.sh mirror` to the port root:
**86,474 B**, sha256
`d598d37d21c42f24a5d3bd6e2e6f1a2d7ddd7a951541615492dc36185c6b3954`, version-inside
0.2.51 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build
7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local
build ran (hosted-only ladder ruling 2026-12-17). `README.md` was refreshed in
this slice and travels the test branch, so the hosted package embeds the same
bytes.

Coverage delta: gap-3 family row "other models" - redcap tested (unit table
test + e2e phase 57 above) beside zombie, skeleton, creeper, spider, drowned,
phantom, slime, cow, squid, pig, breeze, chicken, cod, witch, glow_squid,
mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear, guardian,
elder_guardian, rabbit, blaze, magma_cube, ghast, shulker, wither_skeleton,
wither, enderman, ender_dragon, warden, zombified_piglin, hoglin, sheep, wraith,
fire_beetle and kobold; the remaining 28 of the jar's 77 data-model rows remain
not ported (20 of the twilightforest subfolder's 24, the conditioned `bat`, and
the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row (the two harness fixes above were the brief's arithmetic, not
the mod).

## Upstream defects fixed (0.2.51)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.51 (2026-12-20)

> **0.2.51 - the redcap model.** Gains a forty-ninth data model,
> hostilenetworks:redcap (the fourth from the jar's twilightforest subfolder: sim
> cost 512 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; two
> fabricator rows, both vanilla - coal x32, iron pickaxe x1 - and the
> twilightforest-loaded condition recorded, not modelled). 79 unit tests; in game
> a self-aware redcap model ran inference twice (both machines charged to their
> caps first, FE fell by exactly 239 x 512 = 122,368 each run) merging its
> twilight_prediction into the base-drop slot the kobold runs left at x6
> (asserted x7 then x8), its two predictions fabricating coal x32 each (x64 then
> x96 split across two slots), then a harness-typed prediction fabricated row 1
> twice into two slots (iron pickaxe x1 each, x2 summed) while every earlier
> output stayed unchanged, with the inverted SELFTEST leg failing as required.
> Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining
> models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next row from the twilightforest
subfolder (20 of its 24 remain; re-derive at the gate) - take **stable_ice_core**
(jar `data_models/twilightforest/stable_ice_core.json`: `variants:
["twilightforest:ice_crystal", "twilightforest:unstable_ice_core"]` not carried,
`sim_cost` 256, Prediction Matrix input, `hostilenetworks:twilight_prediction`
x1 base drop, two non-optional fabricator rows `minecraft:snowball` x32 and
`minecraft:ice` x8 - all vanilla items, no new content). Tier fit: `machines` -
one built-in table row in `runtime.rs` (`MODELS`), no new content. In-game
assertion: a self-aware stable_ice_core model (`modelset ... 1254
hostilenetworks:stable_ice_core`, readout exact including `model
hostilenetworks:stable_ice_core, tier self_aware, data 1254`) runs inference
twice (FE -239x256 exactly each, the chamber charged to its 2,000,000 cap first;
the base-drop slot is NOT emptied - the redcap runs' twilight_prediction is the
same item, asserted base_before + row + 1) and each round's prediction fabricates
row 0 (snowball x32) and row 1 (ice x8), merging across the two rounds into x64
and x16 when the slots have room, with every earlier output unchanged, and
SELFTEST inversion still exiting 1 naming the observed slots.

## Slice - stable_ice_core model row (0.2.52, 2026-12-21)

Gap 3 continues in the entity family, fifth from the jar's `twilightforest/`
subfolder: the fiftieth model, `hostilenetworks:stable_ice_core`. Carried:
`sim_cost` 256, Prediction Matrix input, `hostilenetworks:twilight_prediction`
x1 base drop (carried since 0.2.48), two non-optional fabricator rows
`minecraft:snowball` x32 and `minecraft:ice` x8 - both vanilla items. The JSON's
`neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
model table is built in); its `variants` (`twilightforest:ice_crystal`,
`twilightforest:unstable_ice_core`) are not carried, and `name_color`/`display`/
`trivia` are cosmetic fields the port does not carry (as with every earlier
model). The jar's display name is `name.hostilenetworks.twilight_ice` ->
"Twilight Ice Elemental", carried as the model name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/stable_ice_core.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack
record; sha256 `dd56c109…f545`): entity `twilightforest:stable_ice_core`,
`variants: ["twilightforest:ice_crystal", "twilightforest:unstable_ice_core"]`,
`sim_cost` 256, input `hostilenetworks:prediction_matrix`, base drop
`hostilenetworks:twilight_prediction` x1, fabricator rows `minecraft:snowball`
x32 and `minecraft:ice` x8 (both non-optional). The jar's `twilightforest/`
folder holds 24 model JSONs (19 remain uncarried); the whole data-model census
stays 77 rows.

Gate evidence `../_shared/evidence/hostilenetworks-stable_ice_core/gate.log`:
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already
ported - a continuation slice), registry `main` head **0.2.50**, open
hostilenetworks PR **#3448** carrying **0.2.51**
(`submit/hostilenetworks-0.2.51`), delivered package at the gate 86,474 B
sha256 `d598d37d…3954`, manifest 0.2.51, and 0.2.52 unused. No PR was opened or
touched.

What changed:
- `src/runtime.rs`: the `STABLE_ICE_CORE` const and its `MODELS` entry
  (appended last, so the saved model indices of existing worlds do not move),
  plus the table test `the_stable_ice_core_model_carries_upstreams_table` (name
  "Twilight Ice Elemental", sim_cost 256, matrix input, twilight_prediction x1
  base drop, exactly two fab rows - snowball x32, ice x8 - and none at index 2).
- `tools/e2e.sh`: phase 58 - a self-aware stable_ice_core model (1254 data) runs
  inference twice, each asserted at exactly -239 x 256 FE, both machines charged
  to their caps first; the base-drop slot is NOT emptied (the redcap runs'
  twilight_prediction is the same item): `base_before` asserted x8 and each run
  `base_before + row + 1` (x9, x10); each run's prediction fabricates row 0
  (snowball x32: two 16-stacks per round, x64 summed after the second round),
  and a harness-typed prediction fabricates row 1 (ice x8 each, x16 merged)
  because one prediction fabricates one row; six slots (glowstone_dust x64,
  gold_nugget x32, coal x64 + x32, two iron_pickaxe x1) are parked in the
  inventory first and asserted there so both rounds' rows have room. The
  header's phase list gained item 58 and the PASS summary line gained the
  stable_ice_core clause.
- `horizon-mod.toml` and `Cargo.toml`: 0.2.51 -> 0.2.52. `README.md` refreshed
  (50 model tables, 70 runtime tests, 27 of 77 rows remaining). `CONTENT.md`
  records that no content file changed.

TDD record (hosted, one RED then two GREEN attempts, the last green):
- RED run **50681508296** (GitHub hosted, push-triggered by `prepare`, runner
  `ubuntu-24.04`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50681508296/`):
  fmt `EXIT:0`, 80 tests ran, the designed failure
  `the_stable_ice_core_model_carries_upstreams_table ... FAILED`
  (`stable_ice_core is carried`, panicked at src/runtime.rs:2633), `test
  result: FAILED. 79 passed; 1 failed`, unit `EXIT:101`; e2e skipped by the
  `needs: ladder` gate.
- GREEN attempt 1 run **50682406054**: ladder green (80 passed), e2e failed in
  the new phase - after the snowball row the second `fab 1` had no prediction
  left (`selection -1`) and the ice row did not appear: one prediction
  fabricates one row. Harness fix: type a second prediction for row 1.
- GREEN run **50698624199** (GitHub hosted, push-triggered; mirrored under
  `run-50698624199/`): conclusion **success**, fmt/clippy `EXIT:0` (0
  warnings), unit **80 passed** `EXIT:0`, `BUILD_CMP=identical` (86,771 B, both
  builds `9519dd1d…e571`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`,
  e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, native-build `EXIT:0`.

In-game stable_ice_core leg (mirrored `run-50698624199/e2e-human.log`):
`== a stable_ice_core model runs the same loop twice (gap 3 subset, 0.2.52) ==`;
`stable_ice_core model set: Simulation Chamber: 2000000 FE, runtime 0,
predictions 1, mode inference, fail input, model hostilenetworks:stable_ice_core,
tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x8]`; runs read `1938816` and `1877632` FE -
exactly 61,184 less each (239 x 256) - with the base slot at
`twilight_prediction x9` then `x10`; `putstableicecore0/1: Put
hostilenetworks:prediction x1 in slot 0`; `typed the prediction stack: Slot 0:
Twilight Ice Elemental Data Model, 1254 data`; the fabricator carried
`minecraft:snowball x32` (two 16-stacks) and `minecraft:ice x8` after round 0,
`minecraft:snowball x64` (four 16-stacks) and `minecraft:ice x16` after round 1,
with every earlier stack unchanged; prediction x0 at the end. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction
at 20,101,1; got 0 ([{"count":1,"item":"hostilenetworks:data_model"},
{"count":1,"item":"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming
the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 d98d6e69aeb9489c17bca680f935857f2a6107fe838bea627faa3c184d040562, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50698624199`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50698624199/`, 94,683 B): the
Simulation Chamber's own screen rendered - the title, the four slot boxes with
their items, `1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions
this run: 1`, `fail input`, the inventory grid and hotbar, and the chat readout
behind it - matching the parsed menu/FE/runtime assertions of the same leg (the
zombie run at 1,969,408 FE). Read-open by the agent, verdict in
`shots-verdict.txt`, PNG deleted locally (manifest + verdict file are the text
record).

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the dispatch attempt was admission-refused on a foreign queue-stalled run, so the recorded runs are the prepare push-triggered twins); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical
(`BUILD_CMP=identical`), and deployed by `gh-slice.sh mirror` to the port root:
**86,771 B**, sha256
`9519dd1de29d9e3e71107c872aa3a95e5d954379f39a4bb1cff9b025f3ece571`,
version-inside 0.2.52 at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted),
`fits --build 7ec3f5b` answers `7ec3f5b  made for` (hosted). Receipt:
`RECEIPT.md`. No local build ran (hosted-only ladder ruling 2026-12-17).
`README.md` was refreshed in this slice and travels the test branch, so the
hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - stable_ice_core tested (unit
table test + e2e phase 58 above) beside zombie, skeleton, creeper, spider,
drowned, phantom, slime, cow, squid, pig, breeze, chicken, cod, witch,
glow_squid, mooshroom, snow_golem, iron_golem, evoker, vindicator, polar_bear,
guardian, elder_guardian, rabbit, blaze, magma_cube, ghast, shulker,
wither_skeleton, wither, enderman, ender_dragon, warden, zombified_piglin,
hoglin, sheep, wraith, fire_beetle, kobold and redcap; the remaining 27 of the
jar's 77 data-model rows remain not ported (19 of the twilightforest
subfolder's 24, the conditioned `bat`, and the allthemodium/ars_nouveau/
artifacts/thermal rows). Gap 1 stays `blocked(no-deep-learner-item-container)`,
gap 2 stays `blocked(no-player-handle-on-entity-interact)` at this pin. No
upstream defect found in this row (the GREEN attempt 1 failure was the
harness's assumption that one prediction can fabricate two rows, not the mod).

## Upstream defects fixed (0.2.52)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.52 (2026-12-21)

> **0.2.52 - the stable_ice_core model.** Gains a fiftieth data model,
> hostilenetworks:stable_ice_core (the fifth from the jar's twilightforest
> subfolder: sim cost 256 FE/t, Prediction Matrix input, twilight_prediction x1
> base drop; two fabricator rows, both vanilla - snowball x32, ice x8 - and the
> twilightforest-loaded condition recorded, not modelled). 80 unit tests; in
> game a self-aware stable_ice_core model ran inference twice (both machines
> charged to their caps first, FE fell by exactly 239 x 256 = 61,184 each run)
> merging its twilight_prediction into the base-drop slot the redcap runs left
> at x8 (asserted x9 then x10), its two predictions fabricating snowball x32
> each (x64 summed after the second round) with a harness-typed prediction
> fabricating ice x8 each (x16 merged), while every earlier output stayed
> unchanged, with the inverted SELFTEST leg failing as required. Still not
> ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining
> models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the remaining twilightforest rows all name
at least one `twilightforest:*` item the port cannot carry (no twilightforest
jar asset source; the campaign does not port it), so take the cheapest such row
**deer** (jar `data_models/twilightforest/deer.json`, re-derive at the gate:
`sim_cost` 128, Prediction Matrix input, `hostilenetworks:twilight_prediction`
x1 base drop, two non-optional fabricator rows - `twilightforest:raw_venison`
x32, not carriable, and `minecraft:leather` x24, vanilla). Tier fit: `machines` -
one built-in table row in `runtime.rs` (`MODELS`) plus an honest decision on the
raw_venison row. In-game assertion: a self-aware deer model (`modelset ... 1254
hostilenetworks:deer`, readout exact including `model hostilenetworks:deer, tier
self_aware, data 1254`) runs inference twice (FE -239x128 exactly each, the
chamber charged to its 2,000,000 cap first; the base-drop slot is NOT emptied -
the stable_ice_core runs' twilight_prediction is the same item, asserted
base_before + row + 1), the fabricator's leather row (row 1) fabricates leather
x24 each round (x48 merged) with every earlier output unchanged, and the
raw_venison row is asserted to match whichever behaviour the brief rules at the
gate - carried as a data string only if the in-game readback proves the game
refuses the unknown item id (an empty slot), never a ghost item; SELFTEST
inversion still exiting 1 naming the observed slots. If the gate finds a
different clean row, the row from the jar wins.

## Slice - deer model row (0.2.53, 2026-12-21)

Gap 3 continues (the "other 36 entity and 10 block models" line): the twenty-fifth carried
model, `hostilenetworks:deer`, the sixth from the jar's `twilightforest/` subfolder. Carried:
`sim_cost` 128, Prediction Matrix input, `hostilenetworks:twilight_prediction` x1 base drop,
row 0 `twilightforest:raw_venison` x32 (carried as data only - that item does not exist in
this world) and row 1 `minecraft:leather` x24. The `naturalist:deer` variant is not carried
(attunement stays blocked) and the three optional rows (`hexerei:animal_fat` x16,
`naturalist:venison` x32, `naturalist:antler` x16) are excluded because their mods are not
ported.

Jar re-derivation at the gate (the authority, not the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/deer.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:deer`, L9-11
`variants: ["naturalist:deer"]`, L12 `name_color`, L13 `display`, L14 `sim_cost` 128,
L15-17 input `hostilenetworks:prediction_matrix`, L18-21 base drop
`hostilenetworks:twilight_prediction` x1, L22 `trivia`, L23-47 five fabricator rows -
raw_venison x32, leather x24, then the three optional ones. There is no `name` field, so
the entity's description "Deer" is the name.

Gate evidence `../_shared/evidence/hostilenetworks-deer/gate.log`: notes-tail goal quoted,
jar JSON, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported - a
continuation slice), manifest 0.2.52 at the gate, delivered package 86,771 B sha256
`9519dd1d…e571`, registry main head 0.2.50 (`mods/hostilenetworks.toml`), open PR #3448
(`Update hostilenetworks 0.2.51`), and 0.2.53 unused everywhere.

The `raw_venison` row - the gate decision: the jar declares it non-optional, so the row is
kept as data (the palette still lists it and leather keeps the jar's row index 1); since
`twilightforest:raw_venison` is not an item in this world, `support.rs`'s `new_stack`
refuses it and the fabricator consumes the prediction while writing nothing. The slice's
in-game leg proves exactly that (every output slot unchanged, the prediction consumed) and
that the game refuses the id - never a ghost item. A player who fabricates row 0 loses the
prediction; that is recorded here as the honest cost of carrying the jar's row instead of
renumbering leather to row 0.

What changed:
- `src/runtime.rs`: the `DEER` const and its `MODELS` entry, plus the table test
  `the_deer_model_carries_upstreams_table` (name "Deer", sim_cost 128, matrix input,
  twilight base drop, exactly two fab rows raw_venison x32 / leather x24 and no third).
- `tools/e2e.sh`: phase 59 - the chamber is charged to its 2,000,000 cap, a self-aware deer
  model (1254 data) runs inference twice (each run asserted at exactly -239 x 128 FE, the
  base-drop slot merging into the stable_ice_core stack, asserted base_before + row + 1),
  and each prediction fabricates row 1: leather x24 then x48 merged in one slot, with every
  other output asserted unchanged (leather and ice parked in the inventory first, so the
  second round has a slot to split into). Then a harness-typed prediction fabricates row 0
  (`raw_venison`): the prediction is consumed and every output slot is byte-identical
  before/after, and `ctl give twilightforest:raw_venison` is refused. The PASS summary line
  gained the deer clause.
- `README.md`: the runtime test count and the model list.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.52 -> 0.2.53 (the manifest description's stale
  "68 other models" became "the remaining data models"). No content file changed; no new
  SDK symbol.

TDD record (hosted, one RED then GREEN with one formatting re-run):
- RED run **50712325680** (GitHub; `ROUTE_DECISION backend=github kind=full
  runner_label=ubuntu-24.04`): fmt EXIT:0, baseline **80 passed**, the designed failure
  `the_deer_model_carries_upstreams_table ... FAILED` (`deer is carried`,
  runtime.rs:2674:50), unit **EXIT:101**. Its e2e job was skipped by the `needs: ladder`
  gate; red-first was the unit test.
- Intermediate run **50713388928** failed at `cargo fmt --check` only: the two-element
  `fab_drops` array needed one entry per line (rustfmt `array_width`). Formatting fixed;
  no logic changed.
- GREEN run **50717045370** (GitHub-hosted `ubuntu-24.04`; the dispatch attempt was
  admission-refused on the GH queue backlog/circuit, so this is the prepare push-triggered
  twin): conclusion **success**, fmt EXIT:0, clippy EXIT:0, unit **81 passed** EXIT:0,
  e2e PASS + EXIT:0, SELFTEST FAIL + EXIT:1.

In-game deer leg (mirrored `run-50717045370/e2e-human.log`):
`== a deer model runs the same loop twice (gap 3 subset, 0.2.53) ==`;
`typed the chamber model: Slot 0: Deer Data Model, 1254 data`; `deer model set: Simulation
Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:deer, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x10]`; `parked in the inventory: leather x0, ice x16`
(an earlier phase had already parked the leather, so the park loop found none - the log
line is exact); `after the deer run 0: Simulation Chamber: 1969408 FE, …` and `after the
deer run 1: Simulation Chamber: 1938816 FE, …` - exactly 30,592 FE less each run
(239 x 128) - with `hostilenetworks:twilight_prediction x11` then `x12`; `putdeer0: Put
hostilenetworks:prediction x1 in slot 0` / `putdeer1: …`; `has(22,101,1) minecraft:leather
x24: ok` then `x48: ok`; the raw_venison leg printed `typed the prediction stack: Slot 0:
Deer Data Model, 1254 data`, kept every output slot unchanged, and ended
`twilightforest:raw_venison: refused (not an item in this world)`. SELFTEST leg: `FAIL:
expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])`
+ EXIT:1, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 da6b0ddde9d3015dc178b632f741b41185146d47c502de6df2de983bafcad66a, verdict recorded, PNGs deleted

`hostilenetworks-chamber.png` from the `e2e-shots-50717045370` artifact (89,894 B,
mirrored to `../_shared/evidence/hostilenetworks/shots-50717045370/`): the chamber's own
screen rendered - the title, the four slot boxes with their items, `1969408 / 2000000 FE`,
`240/240 ticks (inference)`, `Predictions this run: 1`, `fail input`, the inventory grid
and hotbar, and the chat readout behind it - matching the parsed `menu slots: 4` assertion
of the same leg. Read-open by the agent, verdict in
`../_shared/evidence/hostilenetworks/shots-verdict-deer-50717045370.txt`, PNG deleted
locally; the manifest and this hash line are the text record.

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the dispatch attempt was admission-refused on the GH queue backlog/circuit, so the recorded run is the prepare push-triggered twin); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`,
BUILD1_SHA256 = BUILD2_SHA256), and deployed by `gh-slice.sh mirror` to the port root:
**87,134 B**, sha256
`824cd38985a8e9e9151d2045fb2a9c6ab8a5abca79d3f27e0356a0823b900ec3`, version-inside 0.2.53
at `7ec3f5b`, 88 entries, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`.

Coverage delta: gap-3 family row "other models" - deer tested (unit table test + e2e phase
59 above) beside the fifty models landed before it; the remaining 26 of the jar's 77
data-model rows are not ported. Gap 1 stays `blocked(no-deep-learner-item-container)`, gap
2 stays `blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect
found in this row (the optional rows are dependency exclusions; the dangling raw_venison
row is a port-subset limitation, recorded above, not an upstream defect).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.53 (2026-12-21)

> **0.2.53 - the deer model.** Gains the fifty-first data model,
> hostilenetworks:deer (sim cost 128 FE/t, Prediction Matrix input,
> twilight_prediction x1 base drop; row 0 twilightforest:raw_venison x32 - carried as
> data, that item is not in this world - and row 1 leather x24, the three optional rows
> left out). 81 unit tests; in game a self-aware deer model ran inference twice (FE fell
> by exactly 239 x 128 = 30,592 each run, the chamber charged to its cap first) merging
> its twilight_prediction into the base-drop slot (asserted base_before + row + 1), its
> two predictions fabricated leather x24 each (x48 merged in one slot) with every other
> output unchanged, and the raw_venison row was fabricated from a harness-typed
> prediction: it consumed the prediction and wrote nothing (the game refuses the item -
> never a ghost item). Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the
> Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues: the next row from the Gaps list line "3. The other 26 entity and 10 block
models, their optional drops and the silk-touch `upgrade_conditions`." - take
**death_tome** (jar `data/hostilenetworks/data_models/twilightforest/death_tome.json`:
`sim_cost` 256, Prediction Matrix input, `twilight_prediction` x1 base drop, four rows -
`minecraft:paper` x32, `minecraft:book` x16, `minecraft:writable_book` x4 (all vanilla)
and `twilightforest:magic_map_focus` x1 (not carriable); re-derive all values from the jar
at the gate, do not copy blindly - `raven` is the same 256 cost with a single
twilight-only row, so death_tome is preferred for its three carriable rows). Tier fit:
`machines` - one built-in table row in `runtime.rs` (`MODELS`), no new content, the same
chamber/fabricator assertions (sim_cost 256, so FE falls by 239 x 256 = 61,184 per run).
In-game assertion: a self-aware death_tome model (`modelset ... 1254
hostilenetworks:death_tome`, readout exact including `model hostilenetworks:death_tome,
tier self_aware, data 1254`) runs inference four times (FE -61,184 each, both machines
charged to their caps first; the base-drop slot merges into the stable_ice_core/deer
twilight_prediction stack, asserted base_before + row + 1), its predictions fabricate rows
0-2 (paper x32, book x16, writable_book x4) while every earlier output stays unchanged,
and row 3 (`magic_map_focus`) is fabricated from a harness-typed prediction that it
consumes with every output slot unchanged (the game refuses the id); SELFTEST inversion
still exits 1 naming the observed slots.

## Slice - death_tome model row (0.2.54, 2026-12-21)

Gap 3 continues in the entity family, seventh from the jar's `twilightforest/` subfolder: the
fifty-second model, `hostilenetworks:death_tome`. Carried: `sim_cost` 256, Prediction Matrix
input, `hostilenetworks:twilight_prediction` x1 base drop, four non-optional fabricator rows -
`minecraft:paper` x32, `minecraft:book` x16, `minecraft:writable_book` x4 (all vanilla) and
`twilightforest:magic_map_focus` x1 (carried as data: that item is not in this world, so the
fabricator consumes the prediction and writes nothing, never a ghost item). The JSON's
`neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the model table is
built in), `variants` is `[]`, and `name_color`/`display`/`trivia` are cosmetic fields the port
does not carry (as with every earlier model). Preferred over the equally cheap `raven`, whose
only row is twilight-only.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/death_tome.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:death_tome`, L9
`variants: []`, L12 `sim_cost` 256, L13-15 input `hostilenetworks:prediction_matrix`,
L16-19 base drop `hostilenetworks:twilight_prediction` x1, L21-38 four fabricator rows -
paper x32, book x16, writable_book x4, `twilightforest:magic_map_focus` x1. No `optional` row.
The jar's `twilightforest/` folder holds **25** model JSONs (the earlier "24" was a miscount,
re-derived at this gate) and the whole data-model census is 77 rows.

Gate evidence: `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), registry `main` entry head **0.2.50**
(`mods/hostilenetworks.toml`), open hostilenetworks PR **#3448** ("Update hostilenetworks
0.2.52", branch `submit/hostilenetworks-0.2.51`, its diff carrying 0.2.51 and 0.2.52), the
delivered package at the gate 87,134 B sha256 `824cd389…ec3`, manifest 0.2.53, and 0.2.54
unused everywhere. No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `DEATH_TOME` const and its `MODELS` entry (appended last, so the saved
  model indices of existing worlds do not move), plus the table test
  `the_death_tome_model_carries_upstreams_table` (name "Death Tome", sim_cost 256, matrix
  input, twilight_prediction x1 base drop, exactly four fab rows - paper x32, book x16,
  writable_book x4, magic_map_focus x1 - and none at index 4).
- `tools/e2e.sh`: phase 60 - the chamber is charged to its 2,000,000 cap first, a self-aware
  death_tome model (1254 data) runs inference four times, each asserted at exactly
  -239 x 256 FE, the base-drop slot merging into the deer runs' twilight_prediction stack
  (asserted base_before + row + 1). Six output stacks are parked in the inventory first
  (writable book's max stack size is 1, so its x4 row needs four slots). The predictions
  fabricate paper x32 twice (merged to x64), book x16 and writable book x4 with every earlier
  output asserted; then a harness-typed prediction fabricates the magic_map_focus row: the
  prediction is consumed and every output slot is byte-identical before/after, and
  `ctl give twilightforest:magic_map_focus` is refused. The header's phase list gained item 60
  and the PASS summary line gained the death_tome clause.
- `README.md`: the runtime test count and the model list.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.53 -> 0.2.54. No content file changed (`CONTENT.md`
  records it); no new SDK symbol.

TDD record (hosted, one RED then GREEN):
- RED run **50729018303** (GitHub hosted, push-triggered by `prepare`, runner `ubuntu-24.04`;
  mirrored under `../_shared/evidence/github-actions-probes/hostilenetworks/run-50729018303/`):
  fmt `EXIT:0`, 82 tests ran, the designed failure
  `the_death_tome_model_carries_upstreams_table ... FAILED` (`death_tome is carried`,
  runtime.rs:2720:62), `test result: FAILED. 81 passed; 1 failed`, unit `EXIT:101`; e2e
  skipped by the `needs: ladder` gate.
- GREEN run **50730790743** (GitHub hosted, push-triggered; mirrored under
  `run-50730790743/`): conclusion **success**, fmt/clippy `EXIT:0` (0 warnings), unit
  **82 passed** `EXIT:0`, `BUILD_CMP=identical` (87,516 B, both builds
  `b05e6fbf…a8e0`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`,
  SELFTEST `EXIT:1`, native-build `EXIT:0`, `SHOT_GATE=PASS` frames=1.

In-game death_tome leg (mirrored `run-50730790743/e2e-human.log`):
`== a death_tome model runs the same loop four times (gap 3 subset, 0.2.54) ==`;
`typed the chamber model: Slot 0: Death Tome Data Model, 1254 data`; `death_tome model set:
Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:death_tome, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x12]`; the four run readouts are `1938816`, `1877632`,
`1816448` and `1755264` FE - exactly 61,184 less each (239 x 256) - with the base slot at
`twilight_prediction x13`, `x14`, `x15`, `x16`; `parked in the inventory: minecraft:snowball
minecraft:raw_copper minecraft:diamond minecraft:emerald minecraft:raw_gold minecraft:raw_iron
(16 32 12 12 24 24)`; `putdeathtome0..3: Put hostilenetworks:prediction x1 in slot 0`; the
fabricator reads `paper x32`, then `paper x32, book x16`, then `paper x32, book x16,
writable_book x1 x4`, then `paper x64` with book x16 and the four writable books unchanged;
`typed the prediction stack: Slot 0: Death Tome Data Model, 1254 data`;
`has(22,101,1) twilightforest:magic_map_focus x0: ok` and
`twilightforest:magic_map_focus: refused (not an item in this world)`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1;
got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 566c3fdb325e25ab50100caed46251de6e1c7bd8edfb8ed1a9693c008a2195ad, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50730790743`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50730790743/`, 89,898 B): the Simulation
Chamber's own screen rendered - the title, the four slot boxes with their items,
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, `fail input`,
the inventory grid and hotbar, and the chat readout behind it - matching the parsed
`menu slots: 4` and FE/tier-data assertions of the same leg. Read-open by the agent, verdict in
`shots-verdict.txt`, PNG deleted locally (manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full; prepare push-triggered runs, no dispatch attempted; route dry-run before the push: GH queued fallback, active jobs over the 20-job limit); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **87,516 B**, sha256
`b05e6fbfa3458f08935372180f8adafdfe1245d5320659d6c6387311a94ca8e0`, version-inside 0.2.54
at `7ec3f5b`, 88 files, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` was refreshed in this slice and travels
the test branch, so the hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - death_tome tested (unit table test + e2e
phase 60 above) beside the fifty-one models landed before it; the remaining 25 of the jar's
77 data-model rows are not ported (18 of the twilightforest subfolder's 25, the conditioned
`bat`, and the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in this
row (the dangling magic_map_focus row is a port-subset limitation, recorded above, not an
upstream defect).

## Upstream defects fixed (0.2.54)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.54 (2026-12-21)

> **0.2.54 - the death_tome model.** Gains a fifty-second data model,
> hostilenetworks:death_tome (the seventh from the jar's twilightforest subfolder: sim cost
> 256 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; rows paper x32, book
> x16, writable book x4 - all vanilla - and twilightforest:magic_map_focus x1, carried as
> data since that item is not in this world; the twilightforest-loaded condition recorded,
> not modelled). 82 unit tests; in game a self-aware death_tome model ran inference four
> times (both machines charged to their caps first, FE fell by exactly 239 x 256 = 61,184
> each run) merging its twilight_prediction into the base-drop slot the deer runs left at
> x12 (asserted base_before + row + 1), its predictions fabricating paper x32 twice (x64
> merged), book x16 and writable book x4 with every earlier output unchanged, and its
> magic_map_focus row fabricated from a harness-typed prediction that it consumed with every
> output slot unchanged (the game refuses the id - never a ghost item), with the inverted
> SELFTEST leg failing as required. Still not ported: kill-driven model data, attunement
> (still blocked(no-player-handle-on-entity-interact) at this pin), the remaining models,
> the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next row from the twilightforest subfolder (18 of
its 25 remain; re-derive at the gate) - take **skeleton_druid** (jar
`data_models/twilightforest/skeleton_druid.json`: `variants: []`, `sim_cost` 512, Prediction
Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, three non-optional rows -
`twilightforest:torchberries` x32 (not carriable), `minecraft:bone` x32,
`minecraft:skeleton_skull` x4 - and the optional `reliquary:rib_bone` x2 excluded, Reliquary
not being ported). Tier fit: `machines` - one built-in table row in `runtime.rs` (`MODELS`),
no new content. In-game assertion: a self-aware skeleton_druid model (`modelset ... 1254
hostilenetworks:skeleton_druid`, readout exact including `model hostilenetworks:skeleton_druid,
tier self_aware, data 1254`) runs inference twice (FE -239x512 exactly each, the chamber
charged to its 2,000,000 cap first; the base-drop slot is NOT emptied - the death_tome runs'
twilight_prediction is the same item, asserted base_before + row + 1), its predictions
fabricate bone x32 (x64 merged after the second) and a harness-typed prediction fabricates
the skull row (skeleton_skull x4), while every earlier output stays unchanged, then the
torchberries row is asserted to consume its typed prediction writing nothing (the game
refuses the id); SELFTEST inversion still exits 1 naming the observed slots.

## Slice - skeleton_druid model row (0.2.55, 2026-12-21)

Gap 3 continues in the entity family, eighth from the jar's `twilightforest/` subfolder: the
fifty-third model, `hostilenetworks:skeleton_druid`. Carried: `sim_cost` 512, Prediction Matrix
input, `hostilenetworks:twilight_prediction` x1 base drop, three non-optional fabricator rows -
`twilightforest:torchberries` x32 (not carriable), `minecraft:bone` x32 and
`minecraft:skeleton_skull` x4 - with the optional `reliquary:rib_bone` x2 excluded (Reliquary is
not ported). `variants` is `[]`; the JSON's `neoforge:mod_loaded(twilightforest)` condition is
recorded, not modelled (the model table is built in), and `name_color`/`display`/`trivia` are
cosmetic fields the port does not carry. The jar has no `name`, so the entity's description
"Skeleton Druid" (`entity.twilightforest.skeleton_druid` in the Twilight Forest lang) is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/skeleton_druid.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:skeleton_druid`, L9
`variants: []`, L12 `sim_cost` 512, L13-15 input `hostilenetworks:prediction_matrix`, L16-19
base drop `hostilenetworks:twilight_prediction` x1, L21-39 three fabricator rows - torchberries
x32, bone x32, skeleton_skull x4 - plus L34-38 the optional `reliquary:rib_bone` x2. The whole
data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence `../_shared/evidence/hostilenetworks-skeleton_druid/gate.log`: notes-tail goal
quoted, jar JSON lines, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on
main (status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported - a
continuation slice), manifest 0.2.54 at the gate, delivered package 87,516 B sha256
`b05e6fbf…a8e0`, registry main entry head 0.2.50, open PR #3448 `OPEN` `mergedAt: null`
("Update hostilenetworks 0.2.53", branch `submit/hostilenetworks-0.2.51`, its entry carrying
0.2.51-0.2.53), 0.2.54 delivered locally only and 0.2.55 unused.

What changed:
- `src/runtime.rs`: the `SKELETON_DRUID` const and its `MODELS` entry (appended last, so the
  saved model indices of existing worlds do not move), plus the table test
  `the_skeleton_druid_model_carries_upstreams_table` (name "Skeleton Druid", sim_cost 512, matrix
  input, twilight_prediction x1 base drop, exactly three fab rows - torchberries x32, bone x32,
  skeleton_skull x4 - and none at index 3).
- `tools/e2e.sh`: phase 61 - the chamber is charged to its 2,000,000 cap first, a self-aware
  skeleton_druid model (1254 data) runs inference twice, each asserted at exactly -239 x 512 FE,
  the base-drop slot merging into the death_tome runs' twilight_prediction stack (asserted
  base_before + row + 1). Output stacks are parked in the inventory until the bone stack is out
  and three output slots are free; the two predictions fabricate bone x32 each (asserted x32
  then x64, one merged slot) with every other output compared before/after, then harness-typed
  predictions fabricate skeleton_skull x4 and consume the torchberries row writing nothing
  (outputs identical, `ctl give twilightforest:torchberries` refused). The header's phase list
  gained item 61 and the PASS summary line gained the skeleton_druid clause.
- `README.md`: the runtime test count and the model list.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.54 -> 0.2.55. No content file changed (`CONTENT.md`
  records it); no new SDK symbol.

TDD record (hosted, one RED then three GREEN attempts):
- RED run **50746755268** (GitHub hosted, push-triggered by `prepare`, runner `ubuntu-24.04`;
  mirrored under `../_shared/evidence/github-actions-probes/hostilenetworks/run-50746755268/`):
  fmt `EXIT:0`, 82 tests ran, the designed failure
  `the_skeleton_druid_model_carries_upstreams_table ... FAILED` (`skeleton_druid is carried`,
  runtime.rs:2781:53), `test result: FAILED. 82 passed; 1 failed`, unit `EXIT:101`; e2e
  skipped by the `needs: ladder` gate.
- GREEN attempt 1 run **50761857144**: ladder success (fmt/clippy `EXIT:0`, 83 passed), package
  x2 identical and deployed, e2e failed in the new phase at
  `FAIL: expected 0 x hostilenetworks:prediction at 22,101,1; got 1` - the torchberries row
  never started because all 16 outputs were full (a row that writes nothing still needs a free
  output slot). Harness fix: park until three output slots are free.
- GREEN attempt 2 run **50775895580**: ladder success, e2e failed at `FAIL: the torchberries
  row wrote something: [... pred ...] -> [... null ...]` - the before/after compared the whole
  container including the prediction slot, which the row correctly consumed. Harness fix:
  compare the output slots only.
- GREEN final run **50791794352** (mirrored under `run-50791794352/`): conclusion **success**,
  fmt/clippy `EXIT:0` (0 warnings), unit **83 passed** `EXIT:0`, `BUILD_CMP=identical`
  (87,815 B, both builds `e02c19ea…010c`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`,
  e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, `SHOT_GATE=PASS` frames=1. The package bytes are
  identical in all three GREEN attempts (harness-only fixes).

In-game skeleton_druid leg (mirrored `run-50791794352/e2e-human.log`):
`== a skeleton_druid model runs the same loop twice (gap 3 subset, 0.2.55) ==`;
`typed the chamber model: Slot 0: Skeleton Druid Data Model, 1254 data`; `skeleton_druid model
set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:skeleton_druid, tier self_aware, data 1254, slots [hostilenetworks:data_model
x1, hostilenetworks:twilight_prediction x16]`; the two run readouts are `1877632` and `1755264`
FE - exactly 122,368 less each (239 x 512) - with the base slot at `twilight_prediction x17`
then `x18`; `parked in the inventory: minecraft:paper minecraft:book (64 16)`;
`putskeletondruid0/1: Put hostilenetworks:prediction x1 in slot 0`; the fabricator reads
`bone x32` then `bone x64` (one merged slot) with every other output unchanged; the
harness-typed skull row reads `minecraft:skeleton_skull x4` with bone still x64; the
torchberries row consumes its typed prediction with every output slot unchanged, and
`twilightforest:torchberries: refused (not an item in this world)`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1;
got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 fb45a3c2af3525bb81d444afc7ad44b0a6741b953ae7f21e8abaf88e10243aae, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50791794352`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50791794352/`, 95,080 B): the Simulation
Chamber's own screen rendered - the title, the four slot boxes, `1969408 / 2000000 FE`,
`240/240 ticks (inference)`, `Predictions this run: 1`, `fail input`, the inventory grid and
hotbar, and the chat readout behind it - matching the parsed `menu slots: 4` and the same
leg's FE/fail assertions. Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted
locally (manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full; prepare push-triggered runs, no dispatch attempted); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **87,815 B**, sha256
`e02c19eabcc8293e1d77bbc5ad28bd251c69fde8a79bf57e89c674f94f98010c`, version-inside 0.2.55
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` was refreshed in this slice and travels
the test branch, so the hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - skeleton_druid tested (unit table test + e2e
phase 61 above) beside the fifty-two models landed before it; the remaining 24 of the jar's
77 data-model rows are not ported (17 of the twilightforest subfolder's 25, the conditioned
`bat`, and the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in this
row (the torchberries row writing nothing is a port-subset limitation, recorded above, not an
upstream defect).

## Upstream defects fixed (0.2.55)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.55 (2026-12-21)

> **0.2.55 - the skeleton_druid model.** Gains a fifty-third data model,
> hostilenetworks:skeleton_druid (the eighth from the jar's twilightforest subfolder: sim cost
> 512 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; rows torchberries x32
> - not an item in this world, carried as data and consumed with nothing written - bone x32 and
> skeleton skull x4, the optional reliquary row excluded). 83 unit tests; in game a self-aware
> skeleton_druid model ran inference twice (both machines charged to their caps first, FE fell
> by exactly 239 x 512 = 122,368 each run) merging its twilight_prediction into the base-drop
> slot the death_tome runs left at x16 (asserted base_before + row + 1), its predictions
> fabricating bone x32 each (x64 merged in one slot) with every other output unchanged, and
> harness-typed predictions fabricating skeleton_skull x4 and consuming the carried
> torchberries row with every output slot unchanged (the game refuses the id - never a ghost
> item), with the inverted SELFTEST leg failing as required. Still not ported: kill-driven
> model data, attunement (still blocked(no-player-handle-on-entity-interact) at this pin), the
> remaining models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the twilightforest subfolder
(17 of its 25 remain; re-derive at the gate) - take **carminite_golem** (jar
`data_models/twilightforest/carminite_golem.json`: `variants: []`, `sim_cost` 512,
Prediction Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, two
non-optional rows - `twilightforest:towerwood` x32 (not carriable) and
`minecraft:iron_ingot` x16). Tier fit: `machines` - one built-in table row in `runtime.rs`
(`MODELS`), no new content. In-game assertion: a self-aware carminite_golem model
(`modelset ... 1254 hostilenetworks:carminite_golem`, readout exact including `model
hostilenetworks:carminite_golem, tier self_aware, data 1254`) runs inference twice (FE
-239x512 exactly each, both machines charged to their caps first; the base-drop slot is NOT
emptied - the skeleton_druid runs' twilight_prediction is the same item, asserted
base_before + row + 1), its two predictions fabricate row 1 (iron_ingot x16 each, merging
into the iron_golem runs' iron_ingot x32 - asserted x48 after the second) with every other
output unchanged, then the towerwood row is asserted to consume its typed prediction
writing nothing (the game refuses the id); SELFTEST inversion still exits 1 naming the
observed slots.

## Slice - carminite_golem model row (0.2.56, 2026-12-21)

Gap 3 continues in the entity family, ninth from the jar's `twilightforest/` subfolder: the
fifty-fourth model, `hostilenetworks:carminite_golem`. Carried: `sim_cost` 512, Prediction
Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, two non-optional fabricator
rows - `twilightforest:towerwood` x32 (not carriable) and `minecraft:iron_ingot` x16.
`variants` is `[]`; the JSON's `neoforge:mod_loaded(twilightforest)` condition is recorded, not
modelled (the model table is built in), and `name_color`/`display`/`trivia` are cosmetic fields
the port does not carry. The jar has no `name`, so the entity's description "Carminite Golem"
(`entity.twilightforest.carminite_golem` in the Twilight Forest lang) is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/carminite_golem.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:carminite_golem`, L9
`variants: []`, L10 `name_color`, L11-13 `display.scale` 0.9, L14 `sim_cost` 512, L15-17 input
`hostilenetworks:prediction_matrix`, L18-21 base drop `hostilenetworks:twilight_prediction` x1,
L22 `trivia`, L23-32 two fabricator rows - towerwood x32 (L25-26) and iron_ingot x16
(L29-30). The whole data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence `../_shared/evidence/hostilenetworks-carminite_golem/gate.log`: notes-tail goal
quoted, jar JSON lines, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on
main (status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported - a
continuation slice), manifest 0.2.55 at the gate, delivered package 87,815 B sha256
`e02c19ea…010c`, registry main entry head 0.2.50, open PR #3448 `OPEN` `mergedAt: null`
("Update hostilenetworks 0.2.54", branch `submit/hostilenetworks-0.2.51`, its entry carrying
0.2.51-0.2.54), 0.2.55 delivered locally only and 0.2.56 unused.

What changed:
- `src/runtime.rs`: the `CARMINITE_GOLEM` const and its `MODELS` entry (appended last, so the
  saved model indices of existing worlds do not move), plus the table test
  `the_carminite_golem_model_carries_upstreams_table` (name "Carminite Golem", sim_cost 512,
  matrix input, twilight_prediction x1 base drop, exactly two fab rows - towerwood x32,
  iron_ingot x16 - and none at index 2).
- `tools/e2e.sh`: phase 62 - both machines are charged to their caps first, a self-aware
  carminite_golem model (1254 data) runs inference twice, each asserted at exactly -239 x 512
  FE, the base-drop slot merging into the skeleton_druid runs' twilight_prediction stack
  (asserted base_before + row + 1: x18 -> x19 -> x20). Output stacks are parked in the
  inventory (asserted there) until two output slots are free; the two predictions fabricate
  iron_ingot x16 each (read as 0 -> x16 -> x32, one merged slot) with every other output
  compared before/after, then a harness-typed prediction consumes the towerwood row writing
  nothing (outputs identical, `ctl give twilightforest:towerwood` refused). The header's phase
  list gained item 62 and the PASS summary line gained the carminite_golem clause.
- `README.md`: the runtime test count, the model list (54 tables: 45 entity + 9 block) and the
  remaining row count.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.55 -> 0.2.56. No content file changed (`CONTENT.md`
  records it); no new SDK symbol.

TDD record (hosted, one RED then one GREEN):
- RED run **50812145324** (GitHub hosted, push-triggered by `prepare`, runner `ubuntu-24.04`;
  mirrored under `../_shared/evidence/github-actions-probes/hostilenetworks/run-50812145324/`):
  fmt `EXIT:0`, 84 tests ran, the designed failure
  `the_carminite_golem_model_carries_upstreams_table ... FAILED` (`carminite_golem is carried`,
  runtime.rs:2837), `test result: FAILED. 83 passed; 1 failed`, unit `EXIT:101`; e2e skipped by
  the `needs: ladder` gate.
- GREEN run **50816864612** (mirrored under `run-50816864612/`): conclusion **success**,
  fmt/clippy `EXIT:0` (0 warnings), unit **84 passed** `EXIT:0`, `BUILD_CMP=identical`
  (88,032 B, both builds `d28c597f…45ab`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`,
  e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, `SHOT_GATE=PASS` frames=1.

In-game carminite_golem leg (mirrored `run-50816864612/e2e-human.log`):
`== a carminite_golem model runs the same loop twice (gap 3 subset, 0.2.56) ==`;
`carminite_golem model set: Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:carminite_golem, tier self_aware, data 1254,
slots [hostilenetworks:data_model x1, hostilenetworks:twilight_prediction x18]`; `parked in
the inventory: minecraft:bone (64)`; `iron_ingot before the two runs: 0`; the two run readouts
are `1877632` and `1755264` FE - exactly 122,368 less each (239 x 512) - with the base slot at
`x19` then `x20`; `putcarminite0/1: Put hostilenetworks:prediction x1 in slot 0`; the
fabricator reads `iron_ingot x16` then `iron_ingot x32` (one merged slot) with every other
output unchanged; the towerwood row consumes its typed prediction with every output slot
unchanged, and `twilightforest:towerwood: refused (not an item in this world)`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1;
got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 81c6ee73cfa323a061e40ce2fd5792c2348cccb72a7c6c5ebe3b5b18b6f59f07, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50816864612`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50816864612/`, 95,026 B): the Simulation
Chamber's own screen rendered - the title, the four slot boxes, `1969408 / 2000000 FE`,
`240/240 ticks (inference)`, `Predictions this run: 1`, `fail input`, the inventory grid and
hotbar, and the chat readout behind it - matching the parsed `menu slots: 4` and the same
leg's FE/fail assertions. Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted
locally (manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full; prepare push-triggered runs, no dispatch attempted); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **88,032 B**, sha256
`d28c597fa09877f857a28c75caa6b1c61684f9acf67690009119a69bedbf45ab`, version-inside 0.2.56
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` was refreshed in this slice and travels
the test branch, so the hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - carminite_golem tested (unit table test +
e2e phase 62 above) beside the fifty-three models landed before it; the remaining 23 of the
jar's 77 data-model rows are not ported (16 of the twilightforest subfolder's 25, the
conditioned `bat`, and the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in this
row (the towerwood row writing nothing is a port-subset limitation, recorded above, not an
upstream defect).

## Upstream defects fixed (0.2.56)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.56 (2026-12-21)

> **0.2.56 - the carminite_golem model.** Gains a fifty-fourth data model,
> hostilenetworks:carminite_golem (the ninth from the jar's twilightforest subfolder: sim cost
> 512 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; rows towerwood x32
> - not an item in this world, carried as data and consumed with nothing written - and iron
> ingot x16). 84 unit tests; in game a self-aware carminite_golem model ran inference twice
> (both machines charged to their caps first, FE fell by exactly 239 x 512 = 122,368 each run)
> merging its twilight_prediction into the base-drop slot the skeleton_druid runs left at
> x18 (asserted base_before + row + 1), its predictions fabricating iron_ingot x16 each (x32
> merged in one slot) with every other output unchanged, and a harness-typed prediction
> consuming the carried towerwood row with every output slot unchanged (the game refuses the
> id - never a ghost item), with the inverted SELFTEST leg failing as required. Still not
> ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the Deep
> Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the twilightforest subfolder
(16 of its 25 remain; re-derive at the gate). Take **helmet_crab** (jar
`data_models/twilightforest/helmet_crab.json`: `variants: []`, `sim_cost` 512, Prediction
Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, rows
`twilightforest:armor_shard` x8 (not carriable) and `minecraft:cod` x24). Tier fit:
`machines` - one built-in table row in `runtime.rs` (`MODELS`), no new content. In-game
assertion: a self-aware helmet_crab model (`modelset ... 1254 hostilenetworks:helmet_crab`,
readout exact including `model hostilenetworks:helmet_crab, tier self_aware, data 1254`)
runs inference twice (FE -239x512 exactly each, both machines charged to their caps first;
the base-drop slot is NOT emptied - the carminite_golem runs' twilight_prediction is the
same item, asserted base_before + row + 1), its two predictions fabricate row 1 (cod x24
each, merging where a previous cod stack allows it) with every other output unchanged,
then the armor_shard row is asserted to consume its typed prediction writing nothing (the
game refuses the id); SELFTEST inversion still exits 1 naming the observed slots.

## Slice - helmet_crab model row (0.2.57, 2026-12-21)

Gap 3 continues in the entity family, tenth from the jar's `twilightforest/` subfolder: the
fifty-fifth model, `hostilenetworks:helmet_crab`. Carried: `sim_cost` 512, Prediction Matrix
input, `hostilenetworks:twilight_prediction` x1 base drop, two non-optional fabricator rows -
`twilightforest:armor_shard` x8 (not carriable) and `minecraft:cod` x24. `variants` is `[]`;
the JSON's `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the model
table is built in), and `name_color`/`display`/`trivia` are cosmetic fields the port does not
carry. The jar has no `name`, so the entity's description "Helmet Crab" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/helmet_crab.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:helmet_crab`, L9
`variants: []`, L10 `name_color`, L11 `display: {}`, L12 `sim_cost` 512, L13-15 input
`hostilenetworks:prediction_matrix`, L16-19 base drop `hostilenetworks:twilight_prediction` x1,
L20 `trivia`, L21-30 two fabricator rows - armor_shard x8 (L22-25) and cod x24 (L26-29). The
whole data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence `../_shared/evidence/hostilenetworks-helmet_crab/gate.log`: `LICENCE_GATE_EXIT:0`
(MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported): publish an Update, never
an Add"), `PRECHECK_EXIT:3` (already ported - a continuation slice), registry main entry head
**0.2.50** (`mods/hostilenetworks.toml`, published 2026-12-20), open PR **#3448** `OPEN`
("Update hostilenetworks 0.2.56", branch `submit/hostilenetworks-0.2.51`), manifest 0.2.57 and
delivered package 88,236 B sha256 `27f1089a…d41d` at the gate (0.2.57 built by the preceding
hosted attempt of this same slice); 0.2.58 unused. No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `HELMET_CRAB` const, its `MODELS` entry (appended last, so the saved
  model indices of existing worlds do not move), plus the table test
  `the_helmet_crab_model_carries_upstreams_table` (name "Helmet Crab", sim_cost 512, matrix
  input, twilight_prediction x1 base drop, exactly two fab rows - armor_shard x8, cod x24 -
  and none at index 2).
- `tools/e2e.sh`: phase 63 - both machines are charged to their caps first, a self-aware
  helmet_crab model (1254 data) runs inference twice, each asserted at exactly -239 x 512 FE,
  the base-drop slot merging into the carminite_golem runs' twilight_prediction stack
  (asserted base_before + row + 1: x20 -> x21 -> x22). The two predictions fabricate row 1
  (cod x24 each, read 0 -> x24 -> x48 in one merged slot) with every other output compared
  before/after, then a harness-typed prediction consumes the armor_shard row writing nothing
  (outputs identical, `ctl give twilightforest:armor_shard` refused). One output stack is
  parked in the inventory (asserted there) first: with all 16 outputs full the produce step is
  gated on output room (`fab_action`) and the row would idle on `fail output`, never consuming
  its prediction. The header's phase list gained item 63 and the PASS summary line gained the
  helmet_crab clause.
- `README.md`: the runtime test count (75) and the model list (55 tables: 46 entity + 9
  block). `horizon-mod.toml`/`Cargo.toml`: 0.2.56 -> 0.2.57. `CONTENT.md` records the
  no-content change. No content file changed; no new SDK symbol.

TDD record (hosted):
- RED run **50835671396** (push-triggered by `prepare`, mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50835671396/`): fmt `EXIT:0`,
  85 tests ran, the designed failure
  `runtime::tests::the_helmet_crab_model_carries_upstreams_table ... FAILED`
  (`helmet_crab is carried`, runtime.rs:2885:64), `test result: FAILED. 84 passed; 1 failed`,
  unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- First green-ladder attempt **50838034185**: ladder `success`, e2e **failure** -
  `FAIL: expected 0 x hostilenetworks:prediction at 22,101,1; got 1` after the armor_shard
  fabrication: the 16 outputs were full, so the row never consumed its prediction. Fixed in
  the harness (the park step above); its package (88,236 B, `27f1089a…d41d`) is the one the
  gate held, but the run is not a green record.
- GREEN run **50854925728** (mirrored under `run-50854925728/`): conclusion **success**,
  fmt/clippy `EXIT:0` (0 warnings), unit **85 passed** `EXIT:0`, `BUILD_CMP=identical`
  (88,236 B, `27f1089a…d41d`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS`
  + `EXIT:0`, SELFTEST `EXIT:1`, native-build `EXIT:0`, `SHOT_GATE=PASS` frames=1.

In-game helmet_crab leg (mirrored `run-50854925728/e2e-human.log`):
`== a helmet_crab model runs the same loop twice (gap 3 subset, 0.2.57) ==`;
`typed the chamber model: Slot 0: Helmet Crab Data Model, 1254 data`; `helmet_crab model set:
Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:helmet_crab, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x20]`; `cod before the two runs: 0`; the two run readouts
are `1877632` and `1755264` FE - exactly 122,368 less each (239 x 512) - with the base slot at
`x21` then `x22`; `puthelmet0/1: Put hostilenetworks:prediction x1 in slot 0`; the fabricator
reads `cod x24` then `cod x48` (one merged slot) with every other output unchanged;
`parked in the inventory for the armor_shard row: minecraft:iron_ingot (32)`; the armor_shard
row consumes its typed prediction with every output slot unchanged and
`twilightforest:armor_shard: refused (not an item in this world)`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1;
got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 dd958bfded1b8361c95821f8af635cb74f2d04ea3013fc5e3b60d5acd2ae7215, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50854925728`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50854925728/`): the Simulation Chamber's own screen
rendered - the title, the four slot boxes with their items, `1969408 / 2000000 FE`, `240/240
ticks (inference)`, `Predictions this run: 1`, the mode line `inference`, the inventory grid
and hotbar, and the chat readout behind it - matching the parsed `menu slots: 4` and the same
leg's FE/fail assertions. Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted
locally (manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full; prepare push-triggered runs, no dispatch attempted); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **88,236 B**, sha256
`27f1089ad4add40cb26aefbf3d2e2d2453d2da45d4d562086d1f7d27fa29d41d`, version-inside 0.2.57
at `7ec3f5b`, 88 files, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` was refreshed in this slice and travels
the test branch, so the hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - helmet_crab tested (unit table test + e2e
phase 63 above) beside the fifty-four models landed before it; the remaining 22 of the jar's
77 data-model rows are not ported (15 of the twilightforest subfolder's 25, the conditioned
`bat`, and the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in this
row (the armor_shard row writing nothing is a port-subset limitation, recorded above, not an
upstream defect).

## Upstream defects fixed (0.2.57)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.57 (2026-12-21)

> **0.2.57 - the helmet_crab model.** Gains a fifty-fifth data model,
> hostilenetworks:helmet_crab (the tenth from the jar's twilightforest subfolder: sim cost
> 512 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; rows
> twilightforest:armor_shard x8 - not an item in this world, carried as data and consumed
> with nothing written - and minecraft:cod x24). 85 unit tests; in game a self-aware
> helmet_crab model ran inference twice (both machines charged to their caps first, FE fell
> by exactly 239 x 512 = 122,368 each run) merging its twilight_prediction into the
> base-drop slot the carminite_golem runs left at x20 (asserted base_before + row + 1), its
> two predictions fabricating cod x24 each (x48 merged in one slot) with every other output
> unchanged, and a harness-typed prediction consuming the carried armor_shard row with every
> output slot unchanged (the game refuses the id - never a ghost item), with the inverted
> SELFTEST leg failing as required. Still not ported: kill-driven model data, attunement
> (still blocked(no-player-handle-on-entity-interact) at this pin), the remaining models,
> the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the twilightforest subfolder
(15 of its 25 remain; re-derive at the gate). Take **snow_queen** (jar
`data_models/twilightforest/snow_queen.json`: `variants: []`, `sim_cost` 4096, Prediction
Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, rows `minecraft:snowball`
x32, `minecraft:packed_ice` x24 (both carriable), then `twilightforest:snow_queen_trophy` x4
and `twilightforest:triple_bow` x1 - not carriable). Tier fit: `machines` - one built-in
table row in `runtime.rs` (`MODELS`), no new content. In-game assertion: a self-aware
snow_queen model (`modelset ... 1254 hostilenetworks:snow_queen`, readout exact including
`model hostilenetworks:snow_queen, tier self_aware, data 1254`) runs inference twice (FE
2,000,000 -> 1,022,016 -> 44,032, exactly -239 x 4096 = 977,984 each; both machines charged
to their caps first; the base-drop slot is NOT emptied - the helmet_crab runs'
twilight_prediction is the same item, asserted base_before + row + 1), its two predictions
fabricate row 0 (snowball x32 each, x64 merged in one slot) with every other output
unchanged, then a harness-typed prediction fabricates row 1 (packed_ice x24) and another
consumes row 2 (`twilightforest:snow_queen_trophy`, not an item in this world) writing
nothing with every output slot unchanged; SELFTEST inversion still exits 1 naming the
observed slots.

## Slice - snow_queen model row (0.2.58, 2026-12-21)

Gap 3 continues in the entity family, eleventh from the jar's `twilightforest/` subfolder: the
fifty-sixth model, `hostilenetworks:snow_queen`. Carried: `sim_cost` 4096, Prediction Matrix
input, `hostilenetworks:twilight_prediction` x1 base drop, four non-optional fabricator rows -
`minecraft:snowball` x32 and `minecraft:packed_ice` x24 (both vanilla), then
`twilightforest:snow_queen_trophy` x4 and `twilightforest:triple_bow` x1 (both carried as data:
they are not items in this world, so the fabricator consumes the prediction and writes nothing,
never a ghost item). `variants` is `[]`; the JSON's `neoforge:mod_loaded(twilightforest)`
condition is recorded, not modelled (the model table is built in), and
`name_color`/`display`/`trivia` are cosmetic fields the port does not carry. The jar has no
`name`, so the entity's description "Snow Queen" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/snow_queen.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:snow_queen`, L9
`variants: []`, L10 `name_color`, L11 `display: {}`, L12 `sim_cost` 4096, L13-15 input
`hostilenetworks:prediction_matrix`, L16-19 base drop `hostilenetworks:twilight_prediction` x1,
L20 `trivia`, L21-38 four fabricator rows - snowball x32, packed_ice x24, snow_queen_trophy x4,
triple_bow x1. The whole data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence `../_shared/evidence/hostilenetworks-snow_queen/gate.log`: notes-tail goal
quoted, jar JSON lines 1-43, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0`
("OURS on main (status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3`
(already ported - a continuation slice), registry main entry head **0.2.50**, open PR
**#3448** `OPEN` `mergedAt: null` ("Update hostilenetworks 0.2.56", branch
`submit/hostilenetworks-0.2.51`, its diff carrying 0.2.51-0.2.56), delivered package
0.2.57 (88,236 B sha256 `27f1089a…d41d`) queued for append, and 0.2.58 unused everywhere.
No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `SNOW_QUEEN` const and its `MODELS` entry (appended last, so the saved
  model indices of existing worlds do not move), plus the table test
  `the_snow_queen_model_carries_upstreams_table` (name "Snow Queen", sim_cost 4096, matrix
  input, twilight_prediction x1 base drop, exactly four fab rows - snowball x32, packed_ice x24,
  snow_queen_trophy x4, triple_bow x1 - and none at index 4).
- `tools/e2e.sh`: phase 64 - both machines are charged to their caps first, a self-aware
  snow_queen model (1254 data) runs inference twice, each asserted at exactly -239 x 4096 FE,
  the base-drop slot merging into the helmet_crab runs' twilight_prediction stack (asserted
  base_before + row + 1: x22 -> x23 -> x24). The two predictions fabricate row 0 (snowball x32
  each - the item's max stack is 16, so four 16-stacks after the second round, never one
  invalid 32-stack, asserted by a max-stack read) with every other output compared
  before/after; then a harness-typed prediction fabricates row 1 (packed_ice x24) and another
  consumes row 2 (snow_queen_trophy) writing nothing (outputs identical, `ctl give
  twilightforest:snow_queen_trophy` refused). Output stacks are parked in the inventory
  (asserted there) until five slots are free - four for the snowball 16-stacks, one for the
  packed ice, one spare for the trophy row, which gates on output room even though it writes
  nothing. The header's phase list gained item 64 and the PASS summary line gained the
  snow_queen clause.
- `README.md`: the runtime test count (76), the model list (56 tables: 47 entity + 9 block) and
  the remaining row count (21).
- `horizon-mod.toml`/`Cargo.toml`: 0.2.57 -> 0.2.58. No content file changed (`CONTENT.md`
  records it); no new SDK symbol.

TDD record (hosted, one RED then one GREEN):
- RED run **50923495677** (GitHub hosted, push-triggered by `prepare`, runner `ubuntu-24.04`;
  mirrored under `../_shared/evidence/github-actions-probes/hostilenetworks/run-50923495677/`):
  fmt `EXIT:0`, 86 tests ran, the designed failure
  `the_snow_queen_model_carries_upstreams_table ... FAILED` (`snow_queen is carried`,
  runtime.rs:2930:62), `test result: FAILED. 85 passed; 1 failed`, unit `EXIT:101`; e2e
  skipped by the `needs: ladder` gate.
- GREEN run **50926554818** (GitHub hosted, push-triggered; mirrored under `run-50926554818/`):
  conclusion **success**, fmt/clippy `EXIT:0` (0 warnings), unit **86 passed** `EXIT:0`,
  `BUILD_CMP=identical` (88,581 B, both builds `df32c00d…48c9`), check `EXIT:0`, fits
  `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, `SHOT_GATE=PASS`
  frames=1.

In-game snow_queen leg (mirrored `run-50926554818/e2e-human.log`):
`== a snow_queen model runs the same loop twice (gap 3 subset, 0.2.58) ==`;
`typed the chamber model: Slot 0: Snow Queen Data Model, 1254 data`; `snow_queen model set:
Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:snow_queen, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x22]`; parked `minecraft:skeleton_skull (4)` and three
`minecraft:writable_book (1)` stacks (five free output slots); `snowball before the two runs:
48`; the two run readouts are `1021056` and `42112` FE - exactly 978,944 less each
(239 x 4096) - with the base slot at `x23` then `x24`; `putsnowqueen0/1: Put
hostilenetworks:prediction x1 in slot 0`; the fabricator reads `minecraft:snowball x80`
(six 16-stacks: 48 carried + 32 new) then `x112` with every other output unchanged;
`minecraft:packed_ice x24`; `parked in the inventory for the trophy row:
minecraft:writable_book (1)`; then `has(22,101,1) hostilenetworks:prediction x0: ok`,
`has(22,101,1) twilightforest:snow_queen_trophy x0: ok` and `twilightforest:snow_queen_trophy:
refused (not an item in this world)`. SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0
([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Two dispatch-shorthand corrections, measured by the run (the jar and the game are the
authority): (1) the notes-tail brief said the two snowball rows would be "x64 merged in one
slot" - a snowball's max stack is 16, so they are four new 16-stacks (the 0.2.19 split rule),
asserted as a summed total plus a max-stack read; (2) the brief's "exactly -239x4096 =
977,984 each" is an arithmetic slip: 239 x 4096 = 978,944, which is what the e2e asserted and
the game spent (2,000,000 -> 1,021,056 -> 42,112).

Visual: screenshots read-open 1 frame(s), sha256 3c82380396a62f8a04ebb704ac82370f6ee9a558bd9a58dbc324635b294c965c, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50926554818`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50926554818/`): the Simulation Chamber's own
screen rendered - the title, the four slot boxes with their items, `1969408 / 2000000 FE`,
`240/240 ticks (inference)`, `Predictions this run: 1`, `fail input`, the inventory grid and
hotbar, and the chat readout behind it - matching the parsed `menu slots: 4` and FE/fail
assertions of the same leg (the zombie phase readout). Read-open by the agent, verdict in
`shots-verdict.txt`, PNG deleted locally (manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; prepare push-triggered runs, dispatch routed GH queued at 29 active jobs >= 20, no other backend eligible); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **88,581 B**, sha256
`df32c00d708262f96f63dd71ae9dd1992dc145041822080e3b2308d2f71148c9`, version-inside 0.2.58
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b`
answers `7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran
(hosted-only ladder ruling 2026-12-17). `README.md` was refreshed in this slice and travels
the test branch, so the hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - snow_queen tested (unit table test + e2e
phase 64 above) beside the fifty-five models landed before it; the remaining 21 of the jar's
77 data-model rows are not ported (14 of the twilightforest subfolder's 25, the conditioned
`bat`, and the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin. No upstream defect found in this
row (the trophy/bow rows writing nothing are port-subset limitations, recorded above, not
upstream defects).

## Upstream defects fixed (0.2.58)

None.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.58 (2026-12-21)

> **0.2.58 - the snow_queen model.** Gains a fifty-sixth data model,
> hostilenetworks:snow_queen (the eleventh from the jar's twilightforest subfolder: sim cost
> 4096 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; rows snowball x32,
> packed ice x24 - both vanilla - and twilightforest snow_queen_trophy x4 and triple_bow x1,
> carried as data since those items are not in this world; the twilightforest-loaded
> condition recorded, not modelled). 86 unit tests; in game a self-aware snow_queen model ran
> inference twice (both machines charged to their caps first, FE fell by exactly 239 x 4096 =
> 978,944 each run) merging its twilight_prediction into the base-drop slot that already held
> the helmet_crab runs' x22 (asserted base_before + row + 1), its two predictions fabricating
> snowball x32 each (four 16-stacks after the second round: the item's max stack is 16) with
> every other output unchanged, a harness-typed prediction fabricating packed_ice x24 and
> another consuming the carried snow_queen_trophy row with every output slot unchanged (the
> game refuses the id - never a ghost item), with the inverted SELFTEST leg failing as
> required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the Deep
> Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: of the fourteen remaining twilightforest rows the
**lich** is the only one with vanilla-item rows, so take it (jar
`data_models/twilightforest/lich.json`, re-derive at the gate: `variants: []`, `sim_cost`
1024, Prediction Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, seven
non-optional rows - `twilightforest:lich_trophy` x4, `minecraft:ender_pearl` x24,
`minecraft:bone` x32, `twilightforest:lifedrain_scepter` x1,
`twilightforest:fortification_scepter` x1, `twilightforest:zombie_scepter` x1,
`twilightforest:twilight_scepter` x1). Tier fit: `machines` - one built-in table row in
`runtime.rs` (`MODELS`), no new content. In-game assertion: a self-aware lich model
(`modelset ... 1254 hostilenetworks:lich`, readout exact including `model
hostilenetworks:lich, tier self_aware, data 1254`) runs inference twice (FE -239x1024 =
-244,736 exactly each, both machines charged to their caps first; the base-drop slot is NOT
emptied - the snow_queen runs' twilight_prediction is the same item, asserted base_before +
row + 1), its two predictions fabricate row 1 (ender_pearl x24 each, x48 merged in one slot)
with every other output unchanged, a harness-typed prediction fabricates row 2 (bone x32),
and another consumes row 0 (`twilightforest:lich_trophy`, not an item in this world) writing
nothing with every output slot unchanged; SELFTEST inversion still exits 1 naming the
observed slots.

## Slice - lich model row (0.2.59, 2026-12-22)

Gap 3 continues in the entity family, twelfth from the jar's `twilightforest/` subfolder: the
fifty-seventh model, `hostilenetworks:lich`. Carried: `sim_cost` 1024, Prediction Matrix input,
`hostilenetworks:twilight_prediction` x1 base drop, seven non-optional fabricator rows -
`twilightforest:lich_trophy` x4, `minecraft:ender_pearl` x24, `minecraft:bone` x32,
`twilightforest:lifedrain_scepter` x1, `twilightforest:fortification_scepter` x1,
`twilightforest:zombie_scepter` x1, `twilightforest:twilight_scepter` x1. Rows 1-2 are vanilla
items; rows 0 and 3-6 are carried as data (the items do not exist in this world, so the
fabricator consumes the prediction and writes nothing, never a ghost item). `variants` is `[]`;
the JSON's `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the model
table is built in), and `name_color`/`display`/`trivia` are cosmetic fields the port does not
carry. The jar has no `name`, so the entity's description "Lich" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/lich.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:lich`, L9 `variants: []`,
L10 `name_color`, L11 `display: {}`, L12 `sim_cost` 1024, L13-15 input
`hostilenetworks:prediction_matrix`, L16-19 base drop `hostilenetworks:twilight_prediction` x1,
L20 `trivia`, L21-54 seven fabricator rows - lich_trophy x4, ender_pearl x24, bone x32, and the
four scepters x1 (each with `nbt: {Damage:0}`, which the table does not carry). The whole
data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence `../_shared/evidence/hostilenetworks-lich/gate.log`: notes-tail goal quoted, jar
JSON lines 1-55, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported - a
continuation slice), registry main entry head **0.2.50**, open PR **#3448** `OPEN` `mergedAt:
null` ("Update hostilenetworks 0.2.57", branch `submit/hostilenetworks-0.2.51`, its commits
carrying 0.2.51-0.2.57), manifest 0.2.58 and delivered package 88,581 B sha256 `df32c00d…48c9`
at the gate; 0.2.58 queued for append to #3448 and 0.2.59 unused everywhere. No PR was opened or
touched. Publication ordering to note: both 0.2.58 and 0.2.59 are pending on #3448, 0.2.58
first; the 0.2.58 bytes are preserved at
`../_shared/evidence/hostilenetworks/package-0.2.58.hmod` (same sha256) because the mirror
deploys the newest package over the port root.

What changed:
- `src/runtime.rs`: the `LICH` const and its `MODELS` entry (appended last, so the saved model
  indices of existing worlds do not move), plus the table test
  `the_lich_model_carries_upstreams_table` (name "Lich", sim_cost 1024, matrix input,
  twilight_prediction x1 base drop, exactly seven rows - lich_trophy x4, ender_pearl x24, bone
  x32, the four scepters x1 - and none at index 7).
- `tools/e2e.sh`: phase 65 - both machines are charged to their caps first, a self-aware lich
  model (1254 data) runs inference twice, each asserted at exactly -239 x 1024 FE, the base-drop
  slot merging into the snow_queen runs' twilight_prediction stack (asserted base_before + row +
  1: x24 -> x25 -> x26). The two predictions fabricate row 1 (ender_pearl x24 each, read 0 ->
  x24 -> x48; the pearl's max stack is 16, so the total lives in three 16-stacks, asserted as a
  sum plus a max-stack read) with every other output compared before/after, then a
  harness-typed prediction fabricates row 2 (bone x32) and another consumes row 0
  (`twilightforest:lich_trophy`) writing nothing (outputs identical, `ctl give
  twilightforest:lich_trophy` refused). Five output stacks are parked in the inventory
  (asserted there) first: the 4x4 grid is full and the pearl rows alone take three slots. The
  header's phase list gained item 65 and the PASS summary line gained the lich clause.
- `README.md`: the runtime test count (77), the model list (57 tables: 48 entity + 9 block) and
  the remaining row count (20).
- `CONTENT.md`: the 0.2.59 no-content entry.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.58 -> 0.2.59. No content file changed; no new SDK symbol.

TDD record (hosted):
- First push **50943266005** (push-triggered by `prepare`): the ladder was red on
  `cargo fmt --check` only (one over-long assert line in the new test); it is recorded, not
  hidden, but it is not the designed RED.
- RED run **50946481575** (push-triggered, mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-50946481575/`): fmt `EXIT:0`,
  87 tests ran, the designed failure
  `runtime::tests::the_lich_model_carries_upstreams_table ... FAILED` (`lich is carried`,
  runtime.rs:2989), `test result: FAILED. 86 passed; 1 failed`, unit `EXIT:101`; e2e skipped by
  the `needs: ladder` gate.
- GREEN attempt 1 **50948457124**: ladder `success` (fmt/clippy `EXIT:0`, **87 passed**), e2e
  failure at `FAIL: the two ender-pearl rows did not merge into one slot`. The product was
  right: an ender pearl's max stack is 16, so the two 24 rows land as 16+8 then 16+16 into
  three slots (the 0.2.19 split rule). The harness assertion was wrong (it assumed a 64-max
  merge) and was replaced by a summed-total assertion plus a max-stack read; the parking
  threshold rose to five slots. Its package (88,901 B, `ff6d922e…99f2`) is the one this slice
  delivers, but the run is not a green record.
- GREEN run **50959443930** (mirrored under `run-50959443930/`): conclusion **success**,
  fmt/clippy `EXIT:0` (0 warnings), unit **87 passed** `EXIT:0`, `BUILD_CMP=identical`
  (88,901 B, both builds `ff6d922e…99f2`), check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`,
  e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, `SHOT_GATE=PASS` frames=1. The run sat queued ~30
  min and tripped the queue-age watchdog once (`state=stalled conclusion=queued-stalled`); a
  fresh watcher resumed it and it then ran - a queue observation, not a run failure.

In-game lich leg (mirrored `run-50959443930/e2e-human.log`):
`== a lich model runs the same loop twice (gap 3 subset, 0.2.59) ==`;
`typed the chamber model: Slot 0: Lich Data Model, 1254 data`; `lich model set: Simulation
Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:lich, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x24]`; `ender_pearl before the two runs: 0`; the two run
readouts are `1755264` and `1510528` FE - exactly 244,736 less each (239 x 1024) - with the base
slot at `x25` then `x26`; `putlich0/1: Put hostilenetworks:prediction x1 in slot 0`; the
fabricator reads `minecraft:ender_pearl x16, minecraft:ender_pearl x8` then `x16, x16, x16`
(three 16-stacks, total x48) with every other output unchanged; `after fabricating lich row 2:
… minecraft:bone x32 …` and `has(22,101,1) minecraft:bone x32: ok`; then `has(22,101,1)
hostilenetworks:prediction x0: ok`, `has(22,101,1) twilightforest:lich_trophy x0: ok` and
`twilightforest:lich_trophy: refused (not an item in this world)`. SELFTEST leg
(`e2e-selftest.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1; got
0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 1dd92339c06d51d7310c0bc48fd5843a0f65796fb80fbb532bc26376130ae98d, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (`e2e-shots-50959443930`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50959443930/`, 97,922 B): the Simulation Chamber's
own screen rendered - the title, the four slot boxes with their items, `1969408 / 2000000 FE`,
`240/240 ticks (inference)`, `Predictions this run: 1`, `fail input`, the inventory grid and
hotbar, and the chat readout behind it - matching the parsed `menu slots: 4` and the same leg's
FE/fail assertions. Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted locally
(manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; prepare push-triggered runs, no dispatch attempted); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **88,901 B**, sha256
`ff6d922e7a04275540435da8103b7e5cafa95ac2e2506868c9b8d193e20899f2`, version-inside 0.2.59
at `7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only ladder
ruling 2026-12-17). `README.md` was refreshed in this slice and travels the test branch, so the
hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - lich tested (unit table test + e2e phase 65
above) beside the fifty-six models landed before it; the remaining 20 of the jar's 77
data-model rows are not ported (13 of the twilightforest subfolder's 25, the conditioned `bat`,
and the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.59)

None. The ender-pearl split at 16 is the item's own max stack (the pin's container rule, handled
since 0.2.19); the wrong assertion was in the harness, not the product.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.59 (2026-12-22)

> **0.2.59 - the lich model.** Gains a fifty-seventh data model,
> hostilenetworks:lich (the twelfth from the jar's twilightforest subfolder: sim cost
> 1024 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; seven rows -
> lich_trophy x4, ender_pearl x24, bone x32 and the four scepters x1, the twilightforest
> items carried as data since they are not in this world; the twilightforest-loaded
> condition recorded, not modelled). 87 unit tests; in game a self-aware lich model ran
> inference twice (both machines charged to their caps first, FE fell by exactly 239 x
> 1024 = 244,736 each run) merging its twilight_prediction into the base-drop slot that
> already held the snow_queen runs' x24 (asserted base_before + row + 1), its two
> predictions fabricating ender_pearl x24 each (three 16-stacks after the second round:
> the item's max stack is 16) with every other output unchanged, a harness-typed
> prediction fabricating bone x32, and another consuming the carried lich_trophy row
> with every output slot unchanged (the game refuses the id - never a ghost item), with
> the inverted SELFTEST leg failing as required. Still not ported: kill-driven model
> data, attunement (still blocked(no-player-handle-on-entity-interact) at this pin), the
> remaining models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the twilightforest
subfolder (13 of its 25 remain; re-derive at the gate). Take **hydra** (jar
`data_models/twilightforest/hydra.json`: `variants: []`, `sim_cost` 2560, Prediction
Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, three non-optional
rows `twilightforest:hydra_trophy` x4, `twilightforest:hydra_chop` x24 and
`twilightforest:fiery_blood` x16 - all items this world does not have, so each row is
consumed writing nothing; re-derive all values from the jar at the gate, do not copy
blindly). Tier fit: `machines` - one built-in table row in `runtime.rs` (`MODELS`), no
new content. In-game assertion: a self-aware hydra model (`modelset ... 1254
hostilenetworks:hydra`, readout exact including `model hostilenetworks:hydra, tier
self_aware, data 1254`) runs inference twice (FE -239x2560 = -611,840 exactly each,
both machines charged to their caps first; the base-drop slot is NOT emptied - the
lich runs' twilight_prediction is the same item, asserted base_before + row + 1),
each prediction carried with the held-stack discipline and consuming rows 0, 1 and 2
in turn: every output slot unchanged after each row (the ids are refused by the game,
never a ghost item; one output stack parked first if the full grid gates the row on
`fail output`); SELFTEST inversion still exits 1 naming the observed slots.

## Slice - hydra model row (0.2.60, 2026-12-22)

Gap 3 continues in the entity family, thirteenth from the jar's `twilightforest/` subfolder: the
fifty-eighth model, `hostilenetworks:hydra`. Carried: `sim_cost` 2560, Prediction Matrix input,
`hostilenetworks:twilight_prediction` x1 base drop, three non-optional fabricator rows -
`twilightforest:hydra_trophy` x4, `twilightforest:hydra_chop` x24, `twilightforest:fiery_blood`
x16. Every row is a `twilightforest` item this world does not have: carried as data, the
fabricator consumes the prediction and writes nothing, never a ghost item. `variants` is `[]`;
the JSON's `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the model
table is built in), and `name_color`/`display`/`trivia` are cosmetic fields the port does not
carry. The jar has no `name`, so the entity's description "Hydra" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/hydra.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:hydra`, L9 `variants: []`,
L10 `name_color`, L11-14 `display` (y_offset 1.1, scale 0.15), L15 `sim_cost` 2560, L16-18 input
`hostilenetworks:prediction_matrix`, L19-22 base drop `hostilenetworks:twilight_prediction` x1,
L23 `trivia`, L24-37 three fabricator rows - hydra_trophy x4, hydra_chop x24, fiery_blood x16.
The whole data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence `../_shared/evidence/hostilenetworks-hydra/gate.log`: notes-tail goal quoted, jar
JSON lines 1-38, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported - a
continuation slice), registry main entry head **0.2.58** (PR #3448, "Update hostilenetworks
0.2.57", MERGED at 2026-12-22T02:07:16Z), **no open PR**, manifest 0.2.59 and delivered package
88,901 B sha256 `ff6d922e…99f2` at the gate. 0.2.59 is already queued for publication, so this
slice uses **0.2.60**: the queued snapshot
(`/tmp/opencode/publish-snapshots/hostilenetworks-0.2.59.hmod`, same sha256) was not touched,
and the port-root 0.2.59 bytes are preserved at
`../_shared/evidence/hostilenetworks/package-0.2.59.hmod`. No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `HYDRA` const and its `MODELS` entry (appended last, so the saved model
  indices of existing worlds do not move), plus the table test
  `the_hydra_model_carries_upstreams_table` (name "Hydra", sim_cost 2560, matrix input,
  twilight_prediction x1 base drop, exactly three rows - hydra_trophy x4, hydra_chop x24,
  fiery_blood x16 - and none at index 3).
- `tools/e2e.sh`: phase 66 - both machines are charged to their caps first, a self-aware hydra
  model (1254 data) runs inference twice, each asserted at exactly -239 x 2560 FE, the base-drop
  slot merging into the lich runs' twilight_prediction stack (asserted base_before + row + 1:
  x26 -> x27 -> x28). Each run's prediction is consumed in turn by rows 0 and 1 (readout
  `selection -1, fail model` after; the prediction slot x0), and a harness-typed prediction by
  row 2, with the whole 15-stack output list compared byte-identical before/after each row. The
  three ids are refused by `ctl give`. One output stack is parked in the inventory first if the
  4x4 grid is full (a row that writes nothing still gates on output room). The header's phase
  list gained item 66 and the PASS summary line gained the hydra clause.
- `README.md`: the runtime test count (78), the model list (58 tables: 49 entity + 9 block) and
  the remaining row count (19).
- `CONTENT.md`: the 0.2.60 no-content entry.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.59 -> 0.2.60. No content file changed; no new SDK symbol.

TDD record (hosted):
- RED run **50979175524** (ROUTE_DECISION backend=sengi kind=full runner_label=sengi-basic-4-ubuntu-2404;
  mirrored under `../_shared/evidence/github-actions-probes/hostilenetworks/run-50979175524/`):
  fmt `EXIT:0`, 88 tests ran, the designed failure
  `runtime::tests::the_hydra_model_carries_upstreams_table ... FAILED` (`hydra is carried`,
  runtime.rs:3061:52), `test result: FAILED. 87 passed; 1 failed`, unit `EXIT:101`; e2e skipped
  by the `needs: ladder` gate.
- GREEN run **50980004209** (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04;
  mirrored under `run-50980004209/`): conclusion **success**, fmt/clippy `EXIT:0` (0 warnings),
  unit **88 passed** `EXIT:0`, `BUILD_CMP=identical` (89,148 B, both builds `89c63abb…a191`),
  check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`,
  `SHOT_GATE=PASS` frames=1.

In-game hydra leg (mirrored `run-50980004209/e2e-human.log`):
`== a hydra model runs the same loop twice (gap 3 subset, 0.2.60) ==`;
`typed the chamber model: Slot 0: Hydra Data Model, 1254 data`; `hydra model set: Simulation
Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:hydra, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x26]`; the two run readouts are `1388160` and `776320` FE -
exactly 611,840 less each (239 x 2560) - with the base slot at `x27` then `x28`;
`puthydra0/1: Put hostilenetworks:prediction x1 in slot 0`; after each fab the prediction slot
reads `x0` and the whole output list is byte-identical for rows 0, 1 and the harness-typed row 2
(`[minecraft:ender_pearl x16, minecraft:ender_pearl x16, minecraft:ender_pearl x16,
minecraft:bone x32, minecraft:packed_ice x24, minecraft:lapis_lazuli x32, minecraft:quartz x24,
minecraft:redstone x32, minecraft:repeater x8, minecraft:comparator x8, minecraft:snowball x16,
minecraft:leather x48, minecraft:snowball x16, minecraft:snowball x16, minecraft:cod x48]`), the
fabricator spending 15,360 FE per operation (1,000,000 -> 984,640 -> 969,280 -> 953,920) even
though it wrote nothing; `twilightforest:hydra_trophy/hydra_chop/fiery_blood: refused (not an
item in this world)`. SELFTEST leg (`e2e-selftest.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 20,101,1; got 0 ([{"count":1,"item":
"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])` +
`EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 941e3d4a16d4e7586e892c93f1bad27d6d5e3d52dd241de766fbdebcc809d6d1, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (100,014 B, `e2e-shots-50980004209`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50980004209/`): the Simulation Chamber's own screen
rendered - the title, the four slot boxes with their items, `1969408 / 2000000 FE`, `240/240
ticks (inference)`, `Predictions this run: 1`, the mode line, the inventory grid and hotbar, and
the chat readout behind it - matching the parsed `menu slots: 4` and the same leg's FE/fail
assertions. Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted locally
(manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full run=50980004209 runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **89,148 B**, sha256
`89c63abb029e470c3eeebb3afce33ee04ffdb9095efc4d77bc3a6e597fd0a191`, version-inside 0.2.60 at
`7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only ladder
ruling 2026-12-17). `README.md` was refreshed in this slice and travels the test branch, so the
hosted package embeds the same bytes.

Coverage delta: gap-3 family row "other models" - hydra tested (unit table test + e2e phase 66
above) beside the fifty-seven models landed before it; the remaining 19 of the jar's 77
data-model rows are not ported (12 of the twilightforest subfolder's 25, the conditioned `bat`,
and the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.60)

None. All three hydra rows name twilightforest items this world does not have; the fabricator
consuming the prediction and writing nothing is the port's carried-data rule (since 0.2.19),
not an upstream defect.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.60 (2026-12-22)

> **0.2.60 - the hydra model.** Gains a fifty-eighth data model,
> hostilenetworks:hydra (the thirteenth from the jar's twilightforest subfolder: sim cost
> 2560 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; three rows -
> hydra_trophy x4, hydra_chop x24, fiery_blood x16 - all twilightforest items carried as
> data since they are not in this world; the twilightforest-loaded condition recorded,
> not modelled). 88 unit tests; in game a self-aware hydra model ran inference twice
> (both machines charged to their caps first, FE fell by exactly 239 x 2560 = 611,840
> each run) merging its twilight_prediction into the base-drop slot that already held
> the lich runs' x26 (asserted base_before + row + 1), each run's prediction consumed by
> rows 0 and 1 in turn with every output slot unchanged, and a harness-typed prediction
> consumed by row 2 likewise (the ids are refused by the game - never ghost items),
> with the inverted SELFTEST leg failing as required. Still not ported: kill-driven
> model data, attunement (still blocked(no-player-handle-on-entity-interact) at this
> pin), the remaining models, the Deep Learner, the Data Center, Queue and redstone
> modes.

## Next slice

## Slice - yeti model row (0.2.61, 2026-12-22)

Gap 3 continues in the entity family, fourteenth from the jar's `twilightforest/` subfolder: the
fifty-ninth model, `hostilenetworks:yeti`. Carried: `sim_cost` 1024, Prediction Matrix input,
`hostilenetworks:twilight_prediction` x1 base drop, one non-optional fabricator row -
`twilightforest:arctic_fur` x32. The row is a `twilightforest` item this world does not have:
carried as data, the fabricator consumes the prediction and writes nothing, never a ghost item.
`variants` is `[]`; the JSON's `neoforge:mod_loaded(twilightforest)` condition is recorded, not
modelled (the model table is built in), and `name_color`/`display`/`trivia` are cosmetic fields
the port does not carry. The jar has no `name`, so the entity's description "Yeti" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/yeti.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:yeti`, L9 `variants: []`,
L10 `name_color`, L11-13 `display` (scale 0.85), L14 `sim_cost` 1024, L15-17 input
`hostilenetworks:prediction_matrix`, L18-21 base drop `hostilenetworks:twilight_prediction` x1,
L22 `trivia`, L23-28 one fabricator row - `twilightforest:arctic_fur` x32. The whole data-model
census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence `../_shared/evidence/hostilenetworks-yeti/gate.log`: notes-tail goal quoted, jar
JSON lines 1-29, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported - a
continuation slice), registry main entry head **0.2.58** (PR #3448, MERGED at
2026-12-22T02:07:16Z), **open PR #3587** carrying 0.2.59 (`submit/hostilenetworks-0.2.59`, OPEN,
mergedAt null), manifest 0.2.60 and delivered package 89,148 B sha256 `89c63abb…a191` at the
gate. 0.2.59 and 0.2.60 are already queued for publication (their snapshots live at
`/tmp/opencode/publish-snapshots/hostilenetworks-0.2.{59,60}.hmod`; the 0.2.60 one is the same
sha256 `89c63abb…a191` as the gate package): neither snapshot nor changelog was touched, and the
port root now holds the 0.2.61 package instead. 0.2.61 is the next unused version - never on
`main`, in an open PR, or queued. No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `YETI` const and its `MODELS` entry (appended last, so the saved model
  indices of existing worlds do not move), plus the table test
  `the_yeti_model_carries_upstreams_table` (name "Yeti", sim_cost 1024, matrix input,
  twilight_prediction x1 base drop, exactly one row - arctic_fur x32 - and none at index 1).
- `tools/e2e.sh`: phase 67 - both machines are charged to their caps first, a self-aware yeti
  model (1254 data) runs inference twice, each asserted at exactly -239 x 1024 FE, the base-drop
  slot merging into the hydra runs' twilight_prediction stack (asserted base_before + row + 1:
  x28 -> x29 -> x30). Each run's prediction is consumed by row 0 (its only row) with the whole
  15-stack output list compared byte-identical before/after. The id is refused by `ctl give`.
- `README.md`: the runtime test count (79), the model list (59 tables: 50 entity + 9 block) and
  the remaining row count (18).
- `CONTENT.md`: the 0.2.61 no-content entry.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.60 -> 0.2.61. No content file changed; no new SDK symbol.

TDD record (hosted):
- RED run **50992499598** (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04;
  mirrored under `../_shared/evidence/github-actions-probes/hostilenetworks/run-50992499598/`):
  fmt `EXIT:0`, 89 tests ran, the designed failure
  `runtime::tests::the_yeti_model_carries_upstreams_table ... FAILED` (`yeti is carried`,
  runtime.rs:3114:50), `test result: FAILED. 88 passed; 1 failed`, unit `EXIT:101`; e2e skipped
  by the `needs: ladder` gate.
- GREEN run **50995908968** (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04;
  mirrored under `run-50995908968/`): conclusion **success**, fmt/clippy `EXIT:0` (0 warnings),
  unit **89 passed** `EXIT:0`, `BUILD_CMP=identical` (89,302 B, both builds `94b746f7…7b81`),
  check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`,
  `SHOT_GATE=PASS` frames=1.

In-game yeti leg (mirrored `run-50995908968/e2e-human.log`):
`== a yeti model runs the same loop twice (gap 3 subset, 0.2.61) ==`;
`typed the chamber model: Slot 0: Yeti Data Model, 1254 data`; `yeti model set: Simulation
Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:yeti, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x28]`; the two run readouts are `1755264` and `1510528` FE -
exactly 244,736 less each (239 x 1024) - with the base slot at `x29` then `x30`;
`putyeti0/1: Put hostilenetworks:prediction x1 in slot 0`; after each fab the prediction slot
reads `x0` and the whole output list is byte-identical
(`[minecraft:ender_pearl x16, minecraft:ender_pearl x16, minecraft:ender_pearl x16,
minecraft:bone x32, minecraft:packed_ice x24, minecraft:lapis_lazuli x32, minecraft:quartz x24,
minecraft:redstone x32, minecraft:repeater x8, minecraft:comparator x8, minecraft:snowball x16,
minecraft:leather x48, minecraft:snowball x16, minecraft:snowball x16, minecraft:cod x48]`), the
fabricator spending 15,360 FE per operation (984,640 -> 969,280) even though it wrote nothing;
`twilightforest:arctic_fur: refused (not an item in this world)`. SELFTEST leg
(`e2e-selftest-1.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1;
got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 0ea75a3848e25503143302fad4475a5d68c3e99eb3b9eb7227b437a73e7cefb1, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (100,014 B, `e2e-shots-50995908968`, downloaded to
`../_shared/evidence/hostilenetworks/shots-50995908968/`): the Simulation Chamber's own screen
rendered - the title, the four slot boxes with their items, `1969408 / 2000000 FE`, `240/240
ticks (inference)`, `Predictions this run: 1`, the mode line, the inventory grid and hotbar, and
the chat readout behind it - matching the parsed `menu slots: 4` and the same leg's FE/fail
assertions. Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted locally
(manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full run=50995908968 runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **89,302 B**, sha256
`94b746f738b73a29193a412d9438e562d1810388a521bd8f8f3dd24890f37b81`, version-inside 0.2.61 at
`7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only ladder
ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - yeti tested (unit table test + e2e phase 67
above) beside the fifty-eight models landed before it; the remaining 18 of the jar's 77
data-model rows are not ported (11 of the twilightforest subfolder's 25, the conditioned `bat`,
and the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.61)

None. The one yeti row names a twilightforest item this world does not have; the fabricator
consuming the prediction and writing nothing is the port's carried-data rule (since 0.2.19),
not an upstream defect.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.61 (2026-12-22)

> **0.2.61 - the yeti model.** Gains a fifty-ninth data model,
> hostilenetworks:yeti (the fourteenth from the jar's twilightforest subfolder: sim cost
> 1024 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; one row -
> arctic_fur x32 - a twilightforest item carried as data since it is not in this world;
> the twilightforest-loaded condition recorded, not modelled). 89 unit tests; in game a
> self-aware yeti model ran inference twice (both machines charged to their caps first,
> FE fell by exactly 239 x 1024 = 244,736 each run) merging its twilight_prediction into
> the base-drop slot that already held the hydra runs' x28 (asserted base_before + row +
> 1), each run's prediction consumed by row 0 with every output slot unchanged (the id is
> refused by the game - never a ghost item), with the inverted SELFTEST leg failing as
> required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the
> Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the twilightforest
subfolder (11 of its 25 remain; re-derived from the jar at this gate - alpha_yeti, giant,
goblin, minoshroom, minotaur, naga, raven, towerwood_borer, troll, ur_ghast, winter_wolf).
Take **raven** (jar `data_models/twilightforest/raven.json`: `variants: []`, `sim_cost` 256,
Prediction Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, one row
`twilightforest:raven_feather` x16 - re-derive at the gate; not an item in this world, so the
row is consumed writing nothing). Tier fit: `machines` - one built-in table row in
`runtime.rs` (`MODELS`), no new content. In-game assertion: a self-aware raven model
(`modelset ... 1254 hostilenetworks:raven`, readout exact including
`model hostilenetworks:raven, tier self_aware, data 1254`) runs inference twice (FE
-239x256 = -61,184 exactly each, both machines charged to their caps first; the base-drop slot
is NOT emptied - the yeti runs' twilight_prediction is the same item, asserted base_before +
row + 1), each prediction consumed by row 0 with every output slot unchanged (the id is
refused by the game, never a ghost item); SELFTEST inversion still exits 1 naming the observed
slots.

## Slice - raven model row (0.2.62, 2026-12-22)

Gap 3 continues in the entity family, fifteenth from the jar's `twilightforest/` subfolder: the
sixtieth model, `hostilenetworks:raven`. Carried: `sim_cost` 256, Prediction Matrix input,
`hostilenetworks:twilight_prediction` x1 base drop, one non-optional fabricator row -
`twilightforest:raven_feather` x16. The row is a `twilightforest` item this world does not have:
carried as data, the fabricator consumes the prediction and writes nothing, never a ghost item.
`variants` is `[]`; the JSON's `neoforge:mod_loaded(twilightforest)` condition is recorded, not
modelled (the model table is built in), and `name_color`/`display`/`trivia` are cosmetic fields
the port does not carry. The jar has no `name`, so the entity's description "Raven" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/raven.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:raven`, L9 `variants: []`,
L10 `name_color`, L11 `display` (empty), L12 `sim_cost` 256, L13-15 input
`hostilenetworks:prediction_matrix`, L16-19 base drop `hostilenetworks:twilight_prediction` x1,
L20 `trivia`, L21-26 one fabricator row - `twilightforest:raven_feather` x16. The whole
data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence `../_shared/evidence/hostilenetworks-raven/gate.log`: notes-tail goal quoted, jar
JSON lines 1-27, `LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main
(status=ported): publish an Update, never an Add"), `PRECHECK_EXIT:3` (already ported - a
continuation slice), registry main entry head **0.2.59**, no open `submit/hostilenetworks-*` PR,
manifest 0.2.61 and delivered package 89,302 B sha256 `94b746f7…7b81` at the gate. 0.2.59,
0.2.60 and 0.2.61 are already queued for publication (their snapshots live at
`/tmp/opencode/publish-snapshots/hostilenetworks-0.2.{59,60,61}.hmod`): neither snapshot nor
changelog was touched, and the port root now holds the 0.2.62 package instead. 0.2.62 is the
next unused version - never on `main`, in an open PR, or queued. No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `RAVEN` const and its `MODELS` entry (appended last, so the saved model
  indices of existing worlds do not move), plus the table test
  `the_raven_model_carries_upstreams_table` (name "Raven", sim_cost 256, matrix input,
  twilight_prediction x1 base drop, exactly one row - raven_feather x16 - and none at index 1).
- `tools/e2e.sh`: phase 68 - both machines are charged to their caps first, a self-aware raven
  model (1254 data) runs inference twice, each asserted at exactly -239 x 256 FE, the base-drop
  slot merging into the yeti runs' twilight_prediction stack (asserted base_before + row + 1:
  x30 -> x31 -> x32). Each run's prediction is consumed by row 0 (its only row) with the whole
  15-stack output list compared byte-identical before/after. The id is refused by `ctl give`.
- `README.md`: the runtime test count (80), the model list (60 tables: 51 entity + 9 block) and
  the remaining row count (17).
- `CONTENT.md`: the 0.2.62 no-content entry.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.61 -> 0.2.62. No content file changed; no new SDK symbol.

TDD record (hosted):
- RED run **51010020775** (ROUTE_DECISION backend=sengi kind=full runner_label=sengi-basic-4-ubuntu-2404;
  mirrored under `../_shared/evidence/github-actions-probes/hostilenetworks/run-51010020775/`):
  fmt `EXIT:0`, 90 tests ran, the designed failure
  `runtime::tests::the_raven_model_carries_upstreams_table ... FAILED` (`raven is carried`,
  runtime.rs:3155:52), `test result: FAILED. 89 passed; 1 failed`, unit `EXIT:101`; e2e skipped
  by the `needs: ladder` gate.
- GREEN run **51011044239** (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04;
  mirrored under `run-51011044239/`): conclusion **success**, fmt/clippy `EXIT:0` (0 warnings),
  unit **90 passed** `EXIT:0`, `BUILD_CMP=identical` (89,446 B, both builds `b1b79c85…8011`),
  check `EXIT:0`, fits `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`,
  `SHOT_GATE=PASS` frames=1.

In-game raven leg (mirrored `run-51011044239/e2e-human.log`):
`== a raven model runs the same loop twice (gap 3 subset, 0.2.62) ==`;
`typed the chamber model: Slot 0: Raven Data Model, 1254 data`; `raven model set: Simulation
Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:raven, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x30]`; the two run readouts are `1938816` and `1877632` FE -
exactly 61,184 less each (239 x 256) - with the base slot at `x31` then `x32`;
`putraven0/1: Put hostilenetworks:prediction x1 in slot 0`; after each fab the prediction slot
reads `x0` and the whole output list is byte-identical
(`[minecraft:ender_pearl x16, minecraft:ender_pearl x16, minecraft:ender_pearl x16,
minecraft:bone x32, minecraft:packed_ice x24, minecraft:lapis_lazuli x32, minecraft:quartz x24,
minecraft:redstone x32, minecraft:repeater x8, minecraft:comparator x8, minecraft:snowball x16,
minecraft:leather x48, minecraft:snowball x16, minecraft:snowball x16, minecraft:cod x48]`), the
fabricator spending 15,360 FE per operation (1,000,000 -> 984,640 -> 969,280) even though it
wrote nothing; `twilightforest:raven_feather: refused (not an item in this world)`. SELFTEST leg
(`e2e-selftest-1.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1;
got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 940ad0d78d90339fe4e71d57c6740265d7d88ec64d307324fb4de96661f5ecb9, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (100,014 B, `e2e-shots-51011044239`, downloaded to
`../_shared/evidence/hostilenetworks/shots-51011044239/`): the Simulation Chamber's own screen
rendered - the title, the four slot boxes with their items, `1969408 / 2000000 FE`, `240/240
ticks (inference)`, `Predictions this run: 1`, the red input fail line, the inventory grid and
hotbar, and the chat readout behind it naming the self-aware model at 1254 data. Read-open by
the agent, verdict in `shots-verdict.txt`, PNG deleted locally (manifest + verdict file are the
text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full run=51011044239 runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **89,446 B**, sha256
`b1b79c85093a7a8701bd7b36b1373b621e195c6a1d8f7f364622593842c58011`, version-inside 0.2.62 at
`7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only ladder
ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - raven tested (unit table test + e2e phase 68
above) beside the fifty-nine models landed before it; the remaining 17 of the jar's 77
data-model rows are not ported (10 of the twilightforest subfolder's 25, the conditioned `bat`,
and the allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.62)

None. The one raven row names a twilightforest item this world does not have; the fabricator
consuming the prediction and writing nothing is the port's carried-data rule (since 0.2.19),
not an upstream defect.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.62 (2026-12-22)

> **0.2.62 - the raven model.** Gains a sixtieth data model,
> hostilenetworks:raven (the fifteenth from the jar's twilightforest subfolder: sim cost
> 256 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; one row -
> raven_feather x16 - a twilightforest item carried as data since it is not in this world;
> the twilightforest-loaded condition recorded, not modelled). 90 unit tests; in game a
> self-aware raven model ran inference twice (both machines charged to their caps first,
> FE fell by exactly 239 x 256 = 61,184 each run) merging its twilight_prediction into
> the base-drop slot that already held the yeti runs' x30 (asserted base_before + row +
> 1), each run's prediction consumed by row 0 with every output slot unchanged (the id is
> refused by the game - never a ghost item), with the inverted SELFTEST leg failing as
> required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the
> Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the twilightforest
subfolder (10 of its 25 remain; re-derived from the jar at this gate - alpha_yeti, giant,
goblin, minoshroom, minotaur, naga, towerwood_borer, troll, ur_ghast, winter_wolf). Take
**minotaur** (jar `data_models/twilightforest/minotaur.json`: `variants: []`, `sim_cost` 512,
Prediction Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, two rows -
`twilightforest:raw_meef` x32 and `twilightforest:maze_map_focus` x1 - re-derive at the gate;
neither is an item in this world, so each row is consumed writing nothing). Tier fit:
`machines` - one built-in table row in `runtime.rs` (`MODELS`), no new content. In-game
assertion: a self-aware minotaur model (`modelset ... 1254 hostilenetworks:minotaur`, readout
exact including `model hostilenetworks:minotaur, tier self_aware, data 1254`) runs inference
twice (FE -239x512 = -122,368 exactly each, both machines charged to their caps first; the
base-drop slot is NOT emptied - the raven runs' twilight_prediction is the same item,
asserted base_before + row + 1), each prediction consumed by rows 0 and 1 in turn with every
output slot unchanged (both ids refused by the game, never a ghost item); SELFTEST inversion
still exits 1 naming the observed slots.

## Slice - minotaur model row (0.2.63, 2026-12-22)

Gap 3 continues in the entity family, sixteenth from the jar's `twilightforest/` subfolder: the
sixty-first model, `hostilenetworks:minotaur`. Carried: `sim_cost` 512, Prediction Matrix input,
`hostilenetworks:twilight_prediction` x1 base drop, two non-optional fabricator rows -
`twilightforest:raw_meef` x32 and `twilightforest:maze_map_focus` x1. Both rows are
`twilightforest` items this world does not have: carried as data, the fabricator consumes each
prediction and writes nothing, never a ghost item. `variants` is `[]`; the JSON's
`neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the model table is
built in), and `name_color`/`display`/`trivia` are cosmetic fields the port does not carry. The
jar has no `name`, so the entity's description "Minotaur" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/minotaur.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:minotaur`, L9
`variants: []`, L10 `name_color`, L11 `display` (empty), L12 `sim_cost` 512, L13-15 input
`hostilenetworks:prediction_matrix`, L16-19 base drop `hostilenetworks:twilight_prediction` x1,
L20 `trivia`, L21-30 two fabricator rows - `twilightforest:raw_meef` x32, `twilightforest:maze_map_focus`
x1. The whole data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence: notes-tail goal quoted, jar JSON lines 1-31,
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported):
publish an Update, never an Add"), registry main entry head **0.2.62**, **no open
`submit/hostilenetworks-*` PR** (`gh pr list --state open --search hostilenetworks` answered
`[]`), manifest 0.2.63 and the delivered package at the gate was the 0.2.62 build 89,446 B
sha256 `b1b79c85…8011`. 0.2.63 is the next unused version - never on `main`, in an open PR, or
queued. No PR was opened or touched.

What changed:
- `src/runtime.rs`: the `MINOTAUR` const and its `MODELS` entry (appended last, so the saved
  model indices of existing worlds do not move), plus the table test
  `the_minotaur_model_carries_upstreams_table` (name "Minotaur", sim_cost 512, matrix input,
  twilight_prediction x1 base drop, exactly two rows - raw_meef x32 and maze_map_focus x1 - and
  none at index 2).
- `tools/e2e.sh`: phase 69 - both machines are charged to their caps first, a self-aware
  minotaur model (1254 data) runs inference twice, each asserted at exactly -239 x 512 FE, the
  base-drop slot merging into the raven runs' twilight_prediction stack (asserted
  base_before + row + 1: x32 -> x33 -> x34). Each run's prediction is consumed by rows 0 and 1
  in turn with the whole 15-stack output list compared byte-identical before/after. Both ids
  are refused by `ctl give`.
- `README.md`: the runtime test count (81), the model list (61 tables: 52 entity + 9 block) and
  the remaining row count (16).
- `CONTENT.md`: the 0.2.63 no-content entry.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.62 -> 0.2.63. No content file changed; no new SDK symbol.

TDD record (hosted):
- RED run **51033239189** (ROUTE_DECISION backend=sengi kind=full runner_label=sengi-basic-4-ubuntu-2404;
  head `e47c7ff5`; mirrored under `../_shared/evidence/github-actions-probes/hostilenetworks/run-51033239189/`):
  fmt `EXIT:0`, 91 tests ran, the designed failure
  `runtime::tests::the_minotaur_model_carries_upstreams_table ... FAILED` (`minotaur is carried`,
  runtime.rs:3196:58), `test result: FAILED. 90 passed; 1 failed`, unit `EXIT:101`; e2e skipped
  by the `needs: ladder` gate (`SHOT_GATE=SKIP`).
- GREEN run **51034765109** (ROUTE_DECISION backend=sengi kind=full run=51034765109
  runner_label=sengi-basic-4-ubuntu-2404; head `f08448d7`; mirrored under `run-51034765109/`):
  conclusion **success**, fmt/clippy `EXIT:0` (0 warnings), unit **91 passed** `EXIT:0`,
  `BUILD_CMP=identical` (89,637 B, both builds `b5088e95…7f8d`), check `EXIT:0`, fits
  `7ec3f5b  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, `SHOT_GATE=PASS`
  frames=1.

In-game minotaur leg (mirrored `run-51034765109/e2e-human.log`):
`== a minotaur model runs the same loop twice (gap 3 subset, 0.2.63) ==`;
`typed the chamber model: Slot 0: Minotaur Data Model, 1254 data`; `minotaur model set:
Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:minotaur, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x32]`; the two run readouts are `1877632` and `1755264` FE -
exactly 122,368 less each (239 x 512) - with the base slot asserted `x33` then `x34`
(`base_before` 32 + row + 1); `putminotaur0/1: Put hostilenetworks:prediction x1 in slot 0`;
after each fab the prediction slot reads `x0` and the whole output list is byte-identical
(`[minecraft:ender_pearl x16, minecraft:ender_pearl x16, minecraft:ender_pearl x16,
minecraft:bone x32, minecraft:packed_ice x24, minecraft:lapis_lazuli x32, minecraft:quartz x24,
minecraft:redstone x32, minecraft:repeater x8, minecraft:comparator x8, minecraft:snowball x16,
minecraft:leather x48, minecraft:snowball x16, minecraft:snowball x16, minecraft:cod x48]`), the
fabricator spending 15,360 FE per operation (1,000,000 -> 984,640 -> 969,280) even though it
wrote nothing; `twilightforest:raw_meef: refused (not an item in this world)` and
`twilightforest:maze_map_focus: refused (not an item in this world)`. SELFTEST leg
(`e2e-selftest-1.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 20,101,1;
got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 f3c8a94becc9788ec596175b5940d394d99b31528cd12f03609c68049778111a, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (101,088 B, `e2e-shots-51034765109`, downloaded to
`../_shared/evidence/hostilenetworks/shots-51034765109/`): the Simulation Chamber's own screen
rendered - the title, the four slot boxes with their items, `1969408 / 2000000 FE`, `240/240
ticks (inference)`, `Predictions this run: 1`, the red input fail line, the inventory grid and
hotbar, and the chat readout behind it - matching the parsed `menu slots: 4` and the same leg's
FE/fail assertions. Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted locally
(manifest + verdict file are the text record).

CI: backend=sengi (ROUTE_DECISION backend=sengi kind=full run=51034765109 runner_label=sengi-basic-4-ubuntu-2404); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **89,637 B**, sha256
`b5088e9583ea5102cc34ee6ab94cfa233d57c7fbd5e4c5b578dc18a432557f8d`, version-inside 0.2.63 at
`7ec3f5b`, `cargo horizon-mod check` exit 0 (hosted), `fits --build 7ec3f5b` answers
`7ec3f5b  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only ladder
ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - minotaur tested (unit table test + e2e phase 69
above) beside the sixty models landed before it; the remaining 16 of the jar's 77 data-model rows
are not ported (9 of the twilightforest subfolder's 25, the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.63)

None. Both minotaur rows name twilightforest items this world does not have; the fabricator
consuming each prediction and writing nothing is the port's carried-data rule (since 0.2.19),
not an upstream defect.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.63 (2026-12-22)

> **0.2.63 - the minotaur model.** Gains a sixty-first data model,
> hostilenetworks:minotaur (the sixteenth from the jar's twilightforest subfolder: sim cost
> 512 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; two rows - raw_meef
> x32 and maze_map_focus x1 - twilightforest items carried as data since they are not in
> this world; the twilightforest-loaded condition recorded, not modelled). 91 unit tests;
> in game a self-aware minotaur model ran inference twice (both machines charged to their
> caps first, FE fell by exactly 239 x 512 = 122,368 each run) merging its
> twilight_prediction into the base-drop slot that already held the raven runs' x32
> (asserted base_before + row + 1), each run's prediction consumed by rows 0 and 1 in turn
> with every output slot unchanged (the ids are refused by the game - never ghost items),
> with the inverted SELFTEST leg failing as required. Still not ported: kill-driven model
> data, attunement (still blocked(no-player-handle-on-entity-interact) at this pin), the
> remaining models, the Deep Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the twilightforest subfolder
(9 of its 25 remain; re-derived from the jar at this gate - alpha_yeti, giant, goblin,
minoshroom, naga, towerwood_borer, troll, ur_ghast, winter_wolf). Take **naga** (jar
`data_models/twilightforest/naga.json`: `variants: []`, `sim_cost` 1024, Prediction Matrix
input, `hostilenetworks:twilight_prediction` x1 base drop, two rows - `twilightforest:naga_trophy`
x4 and `twilightforest:naga_scale` x16 - re-derive at the gate; neither is an item in this
world, so each row is consumed writing nothing). Tier fit: `machines` - one built-in table row
in `runtime.rs` (`MODELS`), no new content. In-game assertion: a self-aware naga model
(`modelset ... 1254 hostilenetworks:naga`, readout exact including
`model hostilenetworks:naga, tier self_aware, data 1254`) runs inference twice (FE
-239x1024 = -244,736 exactly each, both machines charged to their caps first; the base-drop
slot is NOT emptied - the minotaur runs' twilight_prediction is the same item, asserted
base_before + row + 1), each prediction consumed by rows 0 and 1 in turn with every output slot
unchanged (both ids refused by the game, never a ghost item); SELFTEST inversion still exits 1
naming the observed slots.

## Slice - naga model row (0.2.64, 2026-12-23)

Gap 3 continues in the entity family, seventeenth from the jar's `twilightforest/` subfolder: the
sixty-second model, `hostilenetworks:naga`. Carried: `sim_cost` 1024, Prediction Matrix input,
`hostilenetworks:twilight_prediction` x1 base drop, two non-optional fabricator rows -
`twilightforest:naga_trophy` x4 and `twilightforest:naga_scale` x16. Both rows are
`twilightforest` items this world does not have: carried as data, the fabricator consumes each
prediction and writes nothing, never a ghost item. `variants` is `[]`; the JSON's
`neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the model table is
built in), and `name_color`/`display`/`trivia` are cosmetic fields the port does not carry. The
jar has no `name`, so the entity's description "Naga" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/naga.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d3…31b4` = the pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:naga`, L9
`variants: []`, L10 `name_color`, L11-13 `display`, L14 `sim_cost` 1024, L15-17 input
`hostilenetworks:prediction_matrix`, L18-21 base drop `hostilenetworks:twilight_prediction` x1,
L22 `trivia`, L23-32 two fabricator rows - `twilightforest:naga_trophy` x4,
`twilightforest:naga_scale` x16. The whole data-model census is 77 rows and the
`twilightforest/` folder holds 25.

Gate evidence: notes-tail goal quoted, jar JSON lines 1-33,
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported):
publish an Update, never an Add"), registry main entry head **0.2.63**, **no open
`submit/hostilenetworks-*` PR** (`gh pr list --state open --search hostilenetworks` answered
`[]`), manifest 0.2.64 and the delivered package at the gate was the 0.2.63 build 89,637 B
sha256 `b5088e95…7f8d`. 0.2.64 is the next unused version - never on `main`, in an open PR, or
queued. No PR was opened or touched.

Pin move: the port was re-cut from `7ec3f5b`/`e59da909` to the campaign pin
`c666da0`/`4b21053b` (launcher 0.2.114, game 26.3) with
`repin-port.sh hostilenetworks --bump patch --apply` (the one and only version bump), and the
c666da0 SDK move was absorbed in the glue: `ModContainer.facing` and `ModEnergyBuffer.facing`
(None - the machine blocks declare no direction property, so their faces stay fixed to the
world) and the typed `ScreenSlot { position, no_item_icon }` (the screen slots were `[f32; 2]`
before), with their declaration tests. The first two hosted runs at c666da0 (51426860747,
51428879846) were the pin-move compile iterations, not the RED record.

What changed:
- `src/runtime.rs`: the `NAGA` const and its `MODELS` entry (appended last, so the saved
  model indices of existing worlds do not move), plus the table test
  `the_naga_model_carries_upstreams_table` (name "Naga", sim_cost 1024, matrix input,
  twilight_prediction x1 base drop, exactly two rows - naga_trophy x4 and naga_scale x16 - and
  none at index 2).
- `src/support.rs`: the c666da0 glue fields above and their declaration-test expectations.
- `tools/e2e.sh`: phase 70 - both machines are charged to their caps first, a self-aware
  naga model (1254 data) runs inference twice, each asserted at exactly -239 x 1024 FE, the
  base-drop slot merging into the minotaur runs' twilight_prediction stack (asserted
  base_before + row + 1: x34 -> x35 -> x36). Each run's prediction is consumed by rows 0 and 1
  in turn with the whole 15-stack output list compared byte-identical before/after. Both ids
  are refused by `ctl give`.
- `README.md`: the runtime test count (82), the model list (62 tables: 53 entity + 9 block) and
  the remaining row count (15).
- `CONTENT.md`: the 0.2.64 no-content entry.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.63 -> 0.2.64. No content file changed; no new SDK symbol.

TDD record (hosted):
- RED run **51431426828** (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04;
  head `2e08e07`; mirrored under `../_shared/evidence/github-actions-probes/hostilenetworks/run-51431426828/`):
  fmt `EXIT:0`, 92 tests ran, the designed failure
  `runtime::tests::the_naga_model_carries_upstreams_table ... FAILED` (`naga is carried`,
  runtime.rs:3244:50), `test result: FAILED. 91 passed; 1 failed`, unit `EXIT:101`; e2e skipped
  by the `needs: ladder` gate (`SHOT_GATE=SKIP`).
- GREEN run **51433807177** (ROUTE_DECISION backend=github kind=full run=51433807177
  runner_label=ubuntu-24.04; head `d3268f5`; mirrored under `run-51433807177/`):
  conclusion **success**, fmt/clippy `EXIT:0` (0 warnings), unit **92 passed** `EXIT:0`,
  `BUILD_CMP=identical` (90,378 B, both builds `c6e3310c…dcd3`), check `EXIT:0`, fits
  `c666da0  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST `EXIT:1`, `SHOT_GATE=PASS`
  frames=1.

In-game naga leg (mirrored `run-51433807177/e2e-human.log`):
`== a naga model runs the same loop twice (gap 3 subset, 0.2.64) ==`;
`typed the chamber model: Slot 0: Naga Data Model, 1254 data`; `naga model set:
Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:naga, tier self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x34]`; the two run readouts are `1755264` and `1510528` FE -
exactly 244,736 less each (239 x 1024) - with the base slot asserted `x35` then `x36`;
`putnaga0/1: Put hostilenetworks:prediction x1 in slot 0`; after each fab the prediction slot
reads `x0` and the whole output list is byte-identical (`[minecraft:ender_pearl x16,
minecraft:ender_pearl x16, minecraft:ender_pearl x16, minecraft:bone x32, minecraft:packed_ice
x24, minecraft:lapis_lazuli x32, minecraft:quartz x24, minecraft:redstone x32,
minecraft:repeater x8, minecraft:comparator x8, minecraft:snowball x16, minecraft:leather x48,
minecraft:snowball x16, minecraft:snowball x16, minecraft:cod x48]`), the fabricator spending
15,360 FE per operation (1,000,000 -> 984,640 -> 969,280) even though it wrote nothing;
`twilightforest:naga_trophy: refused (not an item in this world)` and
`twilightforest:naga_scale: refused (not an item in this world)`. SELFTEST leg
(`e2e-selftest-1.log`): `FAIL: expected 1 x hostilenetworks:overworld_prediction at 12,101,2;
got 0 ([{"count":1,"item":"hostilenetworks:data_model"},{"count":1,"item":
"hostilenetworks:prediction_matrix"}])` + `EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 1e8e432b13c5c02952798a33a904dbcdbebce5876cfe1aeef45a3d22a3f13d53, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (97,644 B, `e2e-shots-51433807177`, downloaded to
`../_shared/evidence/hostilenetworks/shots-51433807177/`): the Simulation Chamber's own screen
rendered - the title, the four slot boxes with their items, `1969408 / 2000000 FE`, `240/240
ticks (inference)`, `Predictions this run: 1`, the red input fail line, the inventory grid and
hotbar, and the chat readout behind it - matching the parsed `menu slots: 4` and the same leg's
FE/fail assertions. Read-open by the agent, verdict in `shots-verdict.txt`, PNG deleted locally
(manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full run=51433807177 runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **90,378 B**, sha256
`c6e3310c0abc0d8f80b710bf65b9d8189e065be0fa2b5218d6dfa94a7c95dcd3`, version-inside 0.2.64 at
`c666da0`, `cargo horizon-mod check` exit 0 (hosted), `fits --build c666da0` answers
`c666da0  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only ladder
ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - naga tested (unit table test + e2e phase 70
above) beside the sixty-one models landed before it; the remaining 15 of the jar's 77 data-model
rows are not ported (8 of the twilightforest subfolder's 25 - alpha_yeti, giant, goblin,
minoshroom, towerwood_borer, troll, ur_ghast, winter_wolf - the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.64)

None. Both naga rows name twilightforest items this world does not have; the fabricator
consuming each prediction and writing nothing is the port's carried-data rule (since 0.2.19),
not an upstream defect.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.64 (2026-12-23)

> **0.2.64 - the naga model.** Gains a sixty-second data model,
> hostilenetworks:naga (the seventeenth from the jar's twilightforest subfolder: sim cost
> 1024 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; two rows - naga_trophy
> x4 and naga_scale x16 - twilightforest items carried as data since they are not in this
> world; the twilightforest-loaded condition recorded, not modelled). 92 unit tests; in game a
> self-aware naga model ran inference twice (both machines charged to their caps first, FE
> fell by exactly 239 x 1024 = 244,736 each run) merging its twilight_prediction into the
> base-drop slot that already held the minotaur runs' x34 (asserted base_before + row + 1),
> each run's prediction consumed by rows 0 and 1 in turn with every output slot unchanged (the
> ids are refused by the game - never ghost items), with the inverted SELFTEST leg failing as
> required. Also re-cut to the campaign pin c666da0 + mixins 4b21053b (the SDK's typed
> ScreenSlot and the new facing fields on the container/energy declarations).
> Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the Deep
> Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the twilightforest subfolder
(8 of its 25 remain; re-derived from the jar at this gate - alpha_yeti, giant, goblin,
minoshroom, towerwood_borer, troll, ur_ghast, winter_wolf). Take **towerwood_borer** (jar
`data_models/twilightforest/towerwood_borer.json`: `variants: []`, `sim_cost` 512, Prediction
Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, one row -
`twilightforest:borer_essence` x8 - re-derive at the gate; it is not an item in this world, so
the row is consumed writing nothing). Tier fit: `machines` - one built-in table row in
`runtime.rs` (`MODELS`), no new content. In-game assertion: a self-aware towerwood_borer model
(`modelset ... 1254 hostilenetworks:towerwood_borer`, readout exact including
`model hostilenetworks:towerwood_borer, tier self_aware, data 1254`) runs inference twice (FE
-239x512 = -122,368 exactly each, both machines charged to their caps first; the base-drop
slot is NOT emptied - the naga runs' twilight_prediction is the same item, asserted
base_before + row + 1), each prediction consumed by row 0 with every output slot unchanged
(the id refused by the game, never a ghost item); SELFTEST inversion still exits 1 naming the
observed slots.

## Slice - towerwood_borer model row (0.2.65, 2026-12-24)

Gap 3 continues in the entity family, eighteenth from the jar's `twilightforest/` subfolder: the
sixty-third model, `hostilenetworks:towerwood_borer`. Carried: `sim_cost` 512, Prediction Matrix
input, `hostilenetworks:twilight_prediction` x1 base drop, one non-optional fabricator row -
`twilightforest:borer_essence` x8. The row names a `twilightforest` item this world does not
have: carried as data, the fabricator consumes each prediction and writes nothing, never a ghost
item. `variants` is `[]`; the JSON's `neoforge:mod_loaded(twilightforest)` condition is recorded,
not modelled (the model table is built in), and `name_color`/`display`/`trivia` are cosmetic
fields the port does not carry. The jar has no `name`, so the entity's description "Towerwood
Borer" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/towerwood_borer.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d37f1b0244183613cf7e594bd69a1b31b4` = the
pack record):
L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:towerwood_borer`, L9
`variants: []`, L10 `name_color`, L11 `display`, L12 `sim_cost` 512, L13-15 input
`hostilenetworks:prediction_matrix`, L16-19 base drop `hostilenetworks:twilight_prediction` x1,
L20 `trivia`, L21-26 one fabricator row - `twilightforest:borer_essence` x8. The whole
data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence: notes-tail goal quoted, jar JSON lines 1-27,
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported):
publish an Update, never an Add"), registry main entry head **0.2.64**, **no open
`submit/hostilenetworks-*` PR** (`gh pr list --state open --search hostilenetworks` answered
`[]`). 0.2.65 is the next unused version - never on `main`, in an open PR, or queued. No PR was
opened or touched.

Pin move: the port was re-cut from `c666da0`/`4b21053b` (game 26.3, launcher 0.2.114) to the
campaign pin `ee172b7b26ebc080a62d0914363e5e3c4de68c84`/`4b21053b491513f3991272cca1898e39889de06c`
(game 26.4.1, launcher 0.2.123) with `repin-port.sh hostilenetworks --bump patch --apply` (the
one and only version bump), staging `.horizon/sdk/` from `ports/_shared/sdk/ee172b7/`. The
ee172b7 SDK move was absorbed in the glue: the `ScreenSlot` type was removed (screens now
declare `slots: Vec<Option<[f32; 2]>>` directly), and the `facing` and `no_item_icon` fields
were dropped from `ModContainer`/`ModEnergyBuffer`/`ScreenSlot`, with the declaration tests and
`slot(at)` test helper updated. The hosted template already carried `LAUNCHER_VERSION: "0.2.123"`
and the dynamic `RES_VERSION` from the Nightly research lock, so no workflow edit was needed.

What changed:
- `src/runtime.rs`: the `TOWERWOOD_BORER` const and its `MODELS` entry (appended last, so the
  saved model indices of existing worlds do not move), plus the table test
  `the_towerwood_borer_model_carries_upstreams_table` (name "Towerwood Borer", sim_cost 512,
  matrix input, twilight_prediction x1 base drop, exactly one row - borer_essence x8 - and
  none at index 1).
- `src/support.rs`: the ee172b7 glue fields above and their declaration-test expectations.
- `tools/e2e.sh`: phase 71 - both machines are charged to their caps first, a self-aware
  towerwood_borer model (1254 data) runs inference twice, each asserted at exactly -239 x 512
  FE, the base-drop slot merging into the naga runs' twilight_prediction stack (asserted
  base_before + row + 1: x36 -> x37 -> x38). Each run's prediction is consumed by row 0 with
  the whole 15-stack output list compared byte-identical before/after. The id is refused by
  `ctl give`. The `RES` default now points at `/home/adlf/Desktop/horizon/.local/horizon-client/26.4.1`.
- `README.md`: the runtime test count (83), the model list (63 tables: 54 entity + 9 block,
  including towerwood_borer), the remaining row count (14) and the pin line (ee172b7 / 4b21053b
  / game 26.4.1 / launcher 0.2.123).
- `CONTENT.md`: the 0.2.65 no-content entry.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.64 -> 0.2.65, game 26.4.1, horizon ee172b7, mixins
  4b21053b. No content file changed; no new SDK symbol beyond the removed ones.

TDD record (hosted):
- RED run **51453394699** (head `212dd74f1c2bd8723e5e95e478c6ee4314d488c8`): fmt `EXIT:0`;
  93 tests ran, the designed failure
  `runtime::tests::the_towerwood_borer_model_carries_upstreams_table ... FAILED`
  (`towerwood_borer is carried`, runtime.rs:3292:62), `test result: FAILED. 92 passed; 1
  failed`, unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- Intermediate run **51607597784** (head `ff11316`'s predecessor): ladder failed at fmt only -
  `cargo fmt --check` wanted `slots: (0..FAB_SLOTS).map(...).collect()` wrapped across lines in
  `src/support.rs:369` (`EXIT:1`), no tests ran, e2e skipped. Fixed the formatting; re-prepared
  and re-dispatched.
- GREEN run **51608618827** (ROUTE_DECISION backend=github kind=full run=51608618827
  runner_label=ubuntu-24.04; head `ff1131672a846910f125ba93feb38529187f613e`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-51608618827/`): conclusion
  **success**, jobs `ladder=success e2e=success`; fmt `EXIT:0`, clippy `EXIT:0` (0 warnings),
  unit **93 passed** `EXIT:0`, `BUILD_CMP=identical` (90,732 B, both builds `9010ceaa…82cd`),
  check `EXIT:0`, fits `ee172b7  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`, `SHOT_GATE=PASS` frames=1. Routing rationale: GH queued fallback - GitHub at
  22/20 active jobs, sengi circuit-open, groundbox quota-exhausted, circle token invalid,
  cloudflare ineligible.

In-game towerwood_borer leg (mirrored `run-51608618827/e2e-human.log`):
`== a towerwood_borer model runs the same loop twice (gap 3 subset, 0.2.65) ==`; `typed the
chamber model: Slot 0: Towerwood Borer Data Model, 1254 data`; `towerwood_borer model set:
Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:towerwood_borer, tier self_aware, data 1254, slots
[hostilenetworks:data_model x1, hostilenetworks:twilight_prediction x36]`; the two run
readouts are `1877632` and `1755264` FE - exactly 122,368 less each (239 x 512) - with the base
slot asserted `x37` then `x38`; `putborer0/1: Put hostilenetworks:prediction x1 in slot 0`;
after each fab the prediction slot reads `x0` and the whole output list is byte-identical
(`[minecraft:ender_pearl x16, minecraft:ender_pearl x16, minecraft:ender_pearl x16,
minecraft:bone x32, minecraft:packed_ice x24, minecraft:lapis_lazuli x32, minecraft:quartz
x24, minecraft:redstone x32, minecraft:repeater x8, minecraft:comparator x8, minecraft:snowball
x16, minecraft:leather x48, minecraft:snowball x16, minecraft:snowball x16, minecraft:cod
x48]`), the fabricator spending 15,360 FE per operation (1,000,000 -> 984,640 -> 969,280) even
though it wrote nothing; `twilightforest:borer_essence: refused (not an item in this world)`.
SELFTEST leg (`e2e-selftest-1.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 12,101,2; got 0 ([{"count":1,"item":
"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])` +
`EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 7c116a4bd38889c45e9a84563b76d6d834b2938e1b4bc1d26115172acff93da9, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (101,016 B, `e2e-shots-51608618827`, downloaded to
`../_shared/evidence/hostilenetworks/shots-51608618827/`): the Simulation Chamber's own screen
rendered - title "Simulation Chamber", four slot boxes (model item in slot 0, empty input,
overworld_prediction in slot 2, prediction in slot 3), the FE line `1969408 / 2000000 FE`,
`240/240 ticks (inference)`, `Predictions this run: 1`, the red `fail input` line over the
`Inventory` label, the inventory grid and hotbar, and the chat readout behind it reading
`Simulation Chamber: 1969... inference, fail input, mo... self_aware, data 1254, ...
hostilenetworks:overwo... hostilenetworks:predicti...`. Verdict PASS against the same leg's
parsed assertions (`menu slots: 4`; readout `1969408 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:zombie, tier self_aware, data 1254`). Read-open by
the agent, verdict in `shots-verdict.txt` (+ `shots-verdict-towerwood_borer-51608618827.txt`),
PNG deleted locally (manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full run=51608618827 runner_label=ubuntu-24.04); single backend: no other backend tried

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **90,732 B**, sha256
`9010ceaa218042aca0c711e9114fb7c5cfdbff03ce821d85402cb759f76982cd`, version-inside 0.2.65 at
`ee172b7` for 26.4.1, `cargo horizon-mod check` exit 0 (hosted), `fits --build ee172b7` answers
`ee172b7  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only ladder
ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - towerwood_borer tested (unit table test + e2e
phase 71 above) beside the sixty-two models landed before it; the remaining 14 of the jar's 77
data-model rows are not ported (7 of the twilightforest subfolder's 25 - alpha_yeti, giant,
goblin, minoshroom, troll, ur_ghast, winter_wolf - the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.65)

None. The one towerwood_borer row names a twilightforest item this world does not have; the
fabricator consuming the prediction and writing nothing is the port's carried-data rule (since
0.2.19), not an upstream defect.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.65 (2026-12-24)

> **0.2.65 - the towerwood_borer model.** Gains a sixty-third data model,
> hostilenetworks:towerwood_borer (the eighteenth from the jar's twilightforest subfolder: sim
> cost 512 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; one row -
> borer_essence x8 - a twilightforest item carried as data since it is not in this world; the
> twilightforest-loaded condition recorded, not modelled). 93 unit tests; in game a self-aware
> towerwood_borer model ran inference twice (both machines charged to their caps first, FE fell
> by exactly 239 x 512 = 122,368 each run) merging its twilight_prediction into the base-drop
> slot that already held the naga runs' x36 (asserted base_before + row + 1), each run's
> prediction consumed by row 0 with every output slot unchanged (the id is refused by the game
> - never a ghost item), with the inverted SELFTEST leg failing as required. Also re-cut to the
> campaign pin ee172b7 + mixins 4b21053b for game 26.4.1 / launcher 0.2.123 (the SDK removed
> the ScreenSlot type and the facing/no_item_icon fields from the container/energy/screen
> declarations).
> Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the Deep
> Learner, the Data Center, Queue and redstone modes.

## Slice - troll model row (0.2.66, 2026-12-25)

Gap 3 continues in the entity family, nineteenth from the jar's `twilightforest/` subfolder:
the sixty-fourth model, `hostilenetworks:troll`. Carried: `sim_cost` 1024, Prediction Matrix
input, `hostilenetworks:twilight_prediction` x1 base drop, one non-optional fabricator row -
`twilightforest:magic_beans` x4. The row names a `twilightforest` item this world does not
have: carried as data, the fabricator consumes each prediction and writes nothing, never a
ghost item. `variants` is `[]`; the JSON's `neoforge:mod_loaded(twilightforest)` condition
is recorded, not modelled (the model table is built in), and `name_color`/`display`/`trivia`
are cosmetic fields the port does not carry. The jar has no `name`, so the entity's
description "Troll" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/troll.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d37f1b0244183613cf7e594bd69a1b31b4` =
the pack record): L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity `twilightforest:troll`,
L9 `variants: []`, L10 `name_color`, L11 `display`, L12 `sim_cost` 1024, L13-15 input
`hostilenetworks:prediction_matrix`, L16-19 base drop `hostilenetworks:twilight_prediction` x1,
L20 `trivia`, L21-26 one fabricator row - `twilightforest:magic_beans` x4. The whole
data-model census is 77 rows and the `twilightforest/` folder holds 25.

Gate evidence: notes-tail goal quoted, jar JSON lines 1-27,
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported):
publish an Update, never an Add"), registry main entry head **0.2.65**, **no open
`submit/hostilenetworks-*` MR** (`gh -R AdLf0208/horizon-mods pr list --state open --search
hostilenetworks` answered `[]`). 0.2.66 is the next unused version - never on `main`, in an
open MR, or queued. No MR was opened or touched by this gate. The manifest already named
`ee172b7` / `4b21053b` for game 26.4.1 (re-cut in 0.2.65), so no repin was needed and the
one patch bump 0.2.65 -> 0.2.66 was the only version change.

What changed:
- `src/runtime.rs`: the `TROLL` const and its `MODELS` entry (appended last, so the saved
  model indices of existing worlds do not move), plus the table test
  `the_troll_model_carries_upstreams_table` (name "Troll", sim_cost 1024, matrix input,
  twilight_prediction x1 base drop, exactly one row - magic_beans x4 - and none at index 1).
- `tools/e2e.sh`: phase 72 - both machines are charged to their caps first, a self-aware
  troll model (1254 data) runs inference twice, each asserted at exactly -239 x 1024
  FE, the base-drop slot merging into the towerwood_borer runs' twilight_prediction
  (asserted base_before + row + 1: x38 -> x39 -> x40). Each run's prediction is consumed by
  row 0 with the whole 15-stack output list compared byte-identical before/after. The id is
  refused by `ctl give`.
- `README.md`: the runtime test count (84), the model list (64 tables: 55 entity + 9 block,
  including troll), the remaining row count (13) and the pin line (unchanged: ee172b7 /
  4b21053b / game 26.4.1 / launcher 0.2.123).
- `CONTENT.md`: the 0.2.66 no-content entry.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.65 -> 0.2.66. No content file changed; no new SDK
  symbol.

TDD record (hosted):
- RED run **51669934552** (head `9dd1ea3ba88ed09623763374275317d896a05d05`): fmt `EXIT:0`;
  94 tests ran, the designed failure
  `runtime::tests::the_troll_model_carries_upstreams_table ... FAILED`
  (`troll is carried`, runtime.rs:3333:52), `test result: FAILED. 93 passed; 1
  failed`, unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **51671130371** (ROUTE_DECISION backend=github kind=full run=51671130371
  runner_label=ubuntu-24.04; head `55ac0aa86e93367ff6c62293ee526cee1b6da3d9`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-51671130371/`): conclusion
  **success**, jobs `ladder=success e2e=success`; fmt `EXIT:0`, clippy `EXIT:0` (0 warnings),
  unit **94 passed** `EXIT:0`, `BUILD_CMP=identical` (90,875 B, both builds `2f52f3d2…662c`),
  check `EXIT:0`, fits `ee172b7  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`, `SHOT_GATE=PASS` frames=1. Routing rationale: availability-aware least-
  utilization selected GitHub 12/20 (sengi circuit-open, groundbox quota-exhausted, circle
  token invalid, cloudflare ineligible for slice kinds).

In-game troll leg (mirrored `run-51671130371/e2e-human.log`):
`== a troll model runs the same loop twice (gap 3 subset, 0.2.66) ==`; `typed the chamber
model: Slot 0: Troll Data Model, 1254 data`; `troll model set: Simulation Chamber: 2000000
FE, runtime 0, predictions 1, mode inference, fail input, model hostilenetworks:troll, tier
self_aware, data 1254, slots [hostilenetworks:data_model x1,
hostilenetworks:twilight_prediction x38]`; the two run readouts are `1755264` and `1510528`
FE - exactly 244,736 less each (239 x 1024) - with the base slot asserted `x39` then `x40`;
`puttroll0/1: Put hostilenetworks:prediction x1 in slot 0`; after each fab the prediction
slot reads `x0` and the whole output list is byte-identical (`[minecraft:ender_pearl x16,
minecraft:ender_pearl x16, minecraft:ender_pearl x16, minecraft:bone x32,
minecraft:packed_ice x24, minecraft:lapis_lazuli x32, minecraft:quartz x24,
minecraft:redstone x32, minecraft:repeater x8, minecraft:comparator x8,
minecraft:snowball x16, minecraft:leather x48, minecraft:snowball x16,
minecraft:snowball x16, minecraft:cod x48]`), the fabricator spending 15,360 FE per
operation (1,000,000 -> 984,640 -> 969,280) even though it wrote nothing;
`twilightforest:magic_beans: refused (not an item in this world)`.
SELFTEST leg (`e2e-selftest-1.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 12,101,2; got 0 ([{"count":1,"item":
"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])` +
`EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 8935ad578f760f3751e8d6965287b94db87f4ed58df0b5ed1cb32620cda90c6b, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (98,863 B, `e2e-shots-51671130371`, downloaded to
`../_shared/evidence/hostilenetworks/shots-51671130371/`): the Simulation Chamber's own screen
rendered - title "Simulation Chamber", four slot boxes (model item in slot 0, empty input,
overworld_prediction in slot 2, prediction in slot 3), the FE line `1969408 / 2000000 FE`,
`240/240 ticks (inference)`, `Predictions this run: 1`, the red `fail input` line over the
`Inventory` label, the inventory grid and hotbar, and the chat readout behind it reading
`Simulation Chamber: 1969... inference, fail input, mo... self_aware, data 1254, ...
hostilenetworks:overwo... hostilenetworks:predicti...`. Verdict PASS against the same leg's
parsed assertions (`menu slots: 4`; readout `1969408 FE, runtime 0, predictions 1, mode
inference, fail input, model hostilenetworks:zombie, tier self_aware, data 1254`). Read-open by
the agent, verdict in `shots-verdict.txt` (+ `shots-verdict-troll-51671130371.txt`),
PNG deleted locally (manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full run=51671130371 runner_label=ubuntu-24.04); single backend: no other backend tried

Publish and Cloudflare live validation (0.2.66, PR 3982):
`ROUTE_DECISION backend=cloudflare kind=release_validation_result mod=hostilenetworks version=0.2.66 build=4b20aa65-50ef-451f-981c-bd4628b9a431 trigger=push_event outcome=success version_id=fb403928-831e-4b79-ab4c-b29aebb2d97d sha256=2f52f3d2f409a752b5704a47c4495918bb8e5ac2157238d899351b5b313a662c size=90875`
BUILD_UUID=4b20aa65-50ef-451f-981c-bd4628b9a431
VERSION_ID=fb403928-831e-4b79-ab4c-b29aebb2d97d
LIVE_VALIDATION=PASS mod=hostilenetworks version=0.2.66 sha256=2f52f3d2f409a752b5704a47c4495918bb8e5ac2157238d899351b5b313a662c size_bytes=90875
EXIT:0

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **90,875 B**, sha256
`2f52f3d2f409a752b5704a47c4495918bb8e5ac2157238d899351b5b313a662c`, version-inside 0.2.66 at
`ee172b7` for 26.4.1, `cargo horizon-mod check` exit 0 (hosted), `fits --build ee172b7` answers
`ee172b7  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only ladder
ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - troll tested (unit table test + e2e phase 72
above) beside the sixty-three models landed before it; the remaining 13 of the jar's 77
data-model rows are not ported (6 of the twilightforest subfolder's 25 - alpha_yeti, giant,
goblin, minoshroom, ur_ghast, winter_wolf - the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.66)

None. The one troll row names a twilightforest item this world does not have; the fabricator
consuming the prediction and writing nothing is the port's carried-data rule (since
0.2.19), not an upstream defect.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.66 (2026-12-25)

> **0.2.66 - the troll model.** Gains a sixty-fourth data model, hostilenetworks:troll
> (the nineteenth from the jar's twilightforest subfolder: sim cost 1024 FE/t, Prediction
> Matrix input, twilight_prediction x1 base drop; one row - magic_beans x4 - a twilightforest
> item carried as data since it is not in this world; the twilightforest-loaded condition
> recorded, not modelled). 94 unit tests; in game a self-aware troll model ran inference
> twice (both machines charged to their caps first, FE fell by exactly 239 x 1024 = 244,736
> each run) merging its twilight_prediction into the base-drop slot that already held the
> towerwood_borer runs' x38 (asserted base_before + row + 1), each run's prediction consumed
> by row 0 with every output slot unchanged (the id is refused by the game - never a ghost
> item), with the inverted SELFTEST leg failing as required. Still not ported: kill-driven
> model data, attunement (still blocked(no-player-handle-on-entity-interact) at this pin),
> the remaining models, the Deep Learner, the Data Center, Queue and redstone modes.

## Slice - winter_wolf model row (0.2.67, 2026-12-25)

Gap 3 continues in the entity family, twentieth from the jar's `twilightforest/` subfolder:
the sixty-fifth model, `hostilenetworks:winter_wolf`. Carried: `sim_cost` 1024, Prediction
Matrix input, `hostilenetworks:twilight_prediction` x1 base drop, one non-optional fabricator
row - `twilightforest:arctic_fur` x16. The row names a `twilightforest` item this world does
not have: carried as data, the fabricator consumes each prediction and writes nothing, never a
ghost item. `variants` is `[]`; the JSON's `neoforge:mod_loaded(twilightforest)` condition
is recorded, not modelled (the model table is built in), and `name_color`/`display`/`trivia`
are cosmetic fields the port does not carry. The jar has no `name`, so the entity's
description "Winter Wolf" is the name.

Jar re-derivation at the gate (the authority, never the notes shorthand):
`data/hostilenetworks/data_models/twilightforest/winter_wolf.json` in
`HostileNeuralNetworks-1.21.1-6.5.1.jar` (sha1 `5e5db7d37f1b0244183613cf7e594bd69a1b31b4` =
the pack record): L2-7 `neoforge:mod_loaded(twilightforest)`, L8 entity
`twilightforest:winter_wolf`, L9 `variants: []`, L10 `name_color`, L11 `display`, L12
`sim_cost` 1024, L13-15 input `hostilenetworks:prediction_matrix`, L16-19 base drop
`hostilenetworks:twilight_prediction` x1, L20 `trivia`, L21-26 one fabricator row -
`twilightforest:arctic_fur` x16. The whole data-model census is 77 rows and the
`twilightforest/` folder holds 25.

Gate evidence: notes-tail goal quoted, jar JSON lines 1-27,
`LICENCE_GATE_EXIT:0` (MIT rank 0), `DISPATCH_GATE_EXIT:0` ("OURS on main (status=ported):
publish an Update, never an Add"), registry main entry head **0.2.65**, open
`submit/hostilenetworks-0.2.66` PR **3982** (`state=OPEN`, `mergedAt=null`), **0.2.67** is
the next unused version - never on `main`, in an open PR, or queued. No PR was opened or
touched by this gate. The manifest already named `ee172b7` / `4b21053b` for game 26.4.1
(re-cut in 0.2.65), so no repin was needed and the one patch bump 0.2.66 -> 0.2.67 was the
only version change.

What changed:
- `src/runtime.rs`: the `WINTER_WOLF` const and its `MODELS` entry (appended last, so the saved
  model indices of existing worlds do not move), plus the table test
  `the_winter_wolf_model_carries_upstreams_table` (name "Winter Wolf", sim_cost 1024, matrix
  input, twilight_prediction x1 base drop, exactly one row - arctic_fur x16 - and none at index 1).
- `tools/e2e.sh`: phase 73 - both machines are charged to their caps first, a self-aware
  winter_wolf model (1254 data) runs inference twice, each asserted at exactly -239 x 1024
  FE, the base-drop slot merging into the troll runs' twilight_prediction (asserted
  base_before + row + 1: x40 -> x41 -> x42). Each run's prediction is consumed by row 0 with
  the whole 15-stack output list compared byte-identical before/after. The id is refused by
  `ctl give`.
- `README.md`: the runtime test count (85), the model list (65 tables: 56 entity + 9 block,
  including winter_wolf), the remaining row count (12) and the pin line (unchanged: ee172b7 /
  4b21053b / game 26.4.1 / launcher 0.2.123).
- `CONTENT.md`: the 0.2.67 no-content entry.
- `horizon-mod.toml`/`Cargo.toml`: 0.2.66 -> 0.2.67. No content file changed; no new SDK
  symbol.

TDD record (hosted):
- RED run **51681177627** (head `ac432635c6a4e8ab02c130ea71c9f1357fa4f696`): fmt `EXIT:0`;
  95 tests ran, the designed failure
  `runtime::tests::the_winter_wolf_model_carries_upstreams_table ... FAILED`
  (`winter_wolf is carried`, runtime.rs:3374:57), `test result: FAILED. 94 passed; 1
  failed`, unit `EXIT:101`; e2e skipped by the `needs: ladder` gate.
- GREEN run **51682293354** (ROUTE_DECISION backend=github kind=full run=51682293354
  runner_label=ubuntu-24.04; head `b4b72c3f2d7dbfde3fef0ba119f3c9ae91bfc771`; mirrored under
  `../_shared/evidence/github-actions-probes/hostilenetworks/run-51682293354/`): conclusion
  **success**, jobs `ladder=success e2e=success`; fmt `EXIT:0`, clippy `EXIT:0` (0 warnings),
  unit **95 passed** `EXIT:0`, `BUILD_CMP=identical` (91,048 B, both builds `c6265ef1…70c`),
  check `EXIT:0`, fits `ee172b7  made for` `EXIT:0`, e2e `PASS` + `EXIT:0`, SELFTEST
  `EXIT:1`, `SHOT_GATE=PASS` frames=1. Both `dispatch` attempts were admission-refused on
  the GH queue backlog (running 13-15/20, queued 20-22 >= 20); the recorded runs are the
  prepare push-triggered twins on the exact slice heads. Routing rationale: availability-aware
  least-utilization selected GitHub (sengi circuit-open, groundbox quota-exhausted, circle
  token invalid, cloudflare ineligible for slice kinds).

In-game winter_wolf leg (mirrored `run-51682293354/e2e-human.log`):
`== a winter_wolf model runs the same loop twice (gap 3 subset, 0.2.67) ==`; `typed the
chamber model: Slot 0: Winter Wolf Data Model, 1254 data`; `winter_wolf model set:
Simulation Chamber: 2000000 FE, runtime 0, predictions 1, mode inference, fail input, model
hostilenetworks:winter_wolf, tier self_aware, data 1254, slots [hostilenetworks:data_model
x1, hostilenetworks:twilight_prediction x40]`; the two run readouts are `1755264` and
`1510528` FE - exactly 244,736 less each (239 x 1024) - with the base slot asserted `x41`
then `x42`; `putwinter_wolf0/1: Put hostilenetworks:prediction x1 in slot 0`; after each fab
the prediction slot reads `x0` and the whole output list is byte-identical (`[minecraft:
ender_pearl x16, minecraft:ender_pearl x16, minecraft:ender_pearl x16, minecraft:bone x32,
minecraft:packed_ice x24, minecraft:lapis_lazuli x32, minecraft:quartz x24,
minecraft:redstone x32, minecraft:repeater x8, minecraft:comparator x8,
minecraft:snowball x16, minecraft:leather x48, minecraft:snowball x16,
minecraft:snowball x16, minecraft:cod x48]`), the fabricator spending 15,360 FE per
operation (1,000,000 -> 984,640 -> 969,280) even though it wrote nothing;
`twilightforest:arctic_fur: refused (not an item in this world)`.
SELFTEST leg (`e2e-selftest-1.log`): `FAIL: expected 1 x
hostilenetworks:overworld_prediction at 12,101,2; got 0 ([{"count":1,"item":
"hostilenetworks:data_model"},{"count":1,"item":"hostilenetworks:prediction_matrix"}])` +
`EXIT:1`, naming the observed slots.

Visual: screenshots read-open 1 frame(s), sha256 c76a16df0daacbe8561ae5a7dc859ef72cf3f250cfac8cd9e0fcd3adab7e2a43, verdict recorded, PNGs deleted

The `hostilenetworks-chamber.png` frame (102,513 B, `e2e-shots-51682293354`, downloaded to
`../_shared/evidence/hostilenetworks/shots-51682293354/`): the Simulation Chamber's own
screen rendered - title "Simulation Chamber", four slot boxes (data model in slot 0, empty
input, overworld_prediction in slot 2, prediction in slot 3), the FE line
`1969408 / 2000000 FE`, `240/240 ticks (inference)`, `Predictions this run: 1`, the red
`fail input` line over the `Inventory` label, the inventory grid and hotbar, and the chat
readout behind it (`Simulation Chamber: 1969... inference, fail input, mo... self_aware,
data 1254, ... hostilenetworks:overwo... hostilenetworks:predicti...`). Verdict PASS against
the same leg's parsed assertions (`menu slots: 4`; readout `1969408 FE, runtime 0,
predictions 1, mode inference, fail input, model hostilenetworks:zombie, tier self_aware,
data 1254`). Read-open by the agent, verdict in
`shots-verdict-winter_wolf-51682293354.txt` (+ `shots-51682293354/shots-manifest.txt`),
PNG deleted locally (manifest + verdict file are the text record).

CI: backend=github (ROUTE_DECISION backend=github kind=full run=51682293354 runner_label=ubuntu-24.04); single backend: no other backend tried

Publish and Cloudflare live validation (0.2.67, PR TBD):
TBD_CF_BLOCK

Package: built twice by the hosted workflow, byte-identical (`BUILD_CMP=identical`), and
deployed by `gh-slice.sh mirror` to the port root: **91,048 B**, sha256
`c6265ef1412af126abcbff8ec47f1ba10d59ea824679adc7519438eb8ec2f70c`, version-inside 0.2.67
at `ee172b7` for 26.4.1, `cargo horizon-mod check` exit 0 (hosted), `fits --build ee172b7`
answers `ee172b7  made for` (hosted). Receipt: `RECEIPT.md`. No local build ran (hosted-only
ladder ruling 2026-12-17).

Coverage delta: gap-3 family row "other models" - winter_wolf tested (unit table test + e2e
phase 73 above) beside the sixty-four models landed before it; the remaining 12 of the jar's
77 data-model rows are not ported (5 of the twilightforest subfolder's 25 - alpha_yeti, giant,
goblin, minoshroom, ur_ghast - the conditioned `bat`, and the
allthemodium/ars_nouveau/artifacts/thermal rows). Gap 1 stays
`blocked(no-deep-learner-item-container)`, gap 2 stays
`blocked(no-player-handle-on-entity-interact)` at this pin.

## Upstream defects fixed (0.2.67)

None. The one winter_wolf row names a twilightforest item this world does not have; the
fabricator consuming the prediction and writing nothing is the port's carried-data rule
(since 0.2.19), not an upstream defect.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog 0.2.67 (2026-12-25)

> **0.2.67 - the winter_wolf model.** Gains a sixty-fifth data model,
> hostilenetworks:winter_wolf (the twentieth from the jar's twilightforest subfolder:
> sim cost 1024 FE/t, Prediction Matrix input, twilight_prediction x1 base drop; one row -
> arctic_fur x16 - a twilightforest item carried as data since it is not in this world; the
> twilightforest-loaded condition recorded, not modelled). 95 unit tests; in game a
> self-aware winter_wolf model ran inference twice (both machines charged to their caps
> first, FE fell by exactly 239 x 1024 = 244,736 each run) merging its twilight_prediction
> into the base-drop slot that already held the troll runs' x40 (asserted base_before + row +
> 1), each run's prediction consumed by row 0 with every output slot unchanged (the id is
> refused by the game - never a ghost item), with the inverted SELFTEST leg failing as
> required. Still not ported: kill-driven model data, attunement (still
> blocked(no-player-handle-on-entity-interact) at this pin), the remaining models, the Deep
> Learner, the Data Center, Queue and redstone modes.

## Next slice

Gap 3 continues in the entity family: the next clean row from the twilightforest subfolder
(5 of its 25 remain; re-derived from the jar at this gate - alpha_yeti, giant, goblin,
minoshroom, ur_ghast). Take **alpha_yeti** (jar
`data_models/twilightforest/alpha_yeti.json`: re-derive `variants`, `sim_cost`, input,
base drop and fabricator rows at the gate; a row naming an item this world does not have is
carried as data and consumed writing nothing, never a ghost item). Tier fit: `machines` -
one built-in table row in `runtime.rs` (`MODELS`), no new content. In-game assertion: a
self-aware alpha_yeti model (`modelset ... 1254 hostilenetworks:alpha_yeti`, readout exact
including `model hostilenetworks:alpha_yeti, tier self_aware, data 1254`) runs inference
twice (both machines charged to their caps first, FE -239x<sim_cost> exactly each; the
base-drop slot merges the winter_wolf runs' twilight_prediction, asserted base_before + row
+ 1: x42 -> x43 -> x44), each prediction consumed by its row with every output slot compared
byte-identical before/after (or asserting the exact added output stacks where the row's item
exists in this world); SELFTEST inversion still exits 1 naming the observed slots.
