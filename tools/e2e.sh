#!/usr/bin/env bash
# In-game check for the Hostile Neural Networks slice: the Simulation Chamber
# trains a Data Model into a Prediction, and the Loot Fabricator turns that
# Prediction into the model's loot.
#
# STATUS at SDK `7ec3f5b` (0.2.4, 2026-12-15): this scenario runs against the launcher's Nightly at the
# campaign pin (`gh-slice.sh prepare (hosted) hostilenetworks`), and its legs are recorded in
# `../_shared/evidence/hostilenetworks-e2e/` and the mirrored hosted run logs. The retired `.hnmod`
# bundle ran the same scenario to `PASS` at `1d63e0a` (`../_shared/evidence/hostilenetworks/e2e.log`).
#
# The arena is a stone platform at y=100 near the player's spawn. Every mod command is typed with
# `ctl chat "/cmd"` because `ctl command` runs the console path and bypasses the mod's command hook
# (`run_mod_command`).
#
# Default run:
#  1. both machines place and read back with a `facing` state;
#  2. a chamber with no model reports `model`, and a chamber with a model but no energy reports
#     `energy` and produces nothing (two controls);
#  3. with 2,000,000 FE the chamber starts a run, its runtime advances, and at the end its base-drop
#     slot holds `overworld_prediction` and its prediction slot holds a `prediction` (typed to the
#     zombie model);
#  4. the prediction is carried to the Loot Fabricator, which does nothing until a palette row is
#     clicked on its own screen (an `energy` control first, then the click);
#  5. with a selection it produces that model's drop (rotten flesh x64 for row 1, iron ingot x8 for
#     row 2) and consumes the prediction;
#  6. a training run (mode switched by the screen's own mode line) adds one data and no loot, and a
#     self-aware model in training is refused with `cannot_train` (control 5);
#  7. all three carried recipes craft in a crafting table and consume their ingredients
#     (`tools/craft_check.py`, with comparator-alone and missing-clay controls);
#  8. every carried item is given and read back, and an unknown id is refused;
#  9. in survival, mining each machine with the carried pickaxe drops it (loot tables), with a
#     vanilla stone -> cobblestone break as the differential.
# 10. a skeleton model (gap 3 subset) runs the same loop: its prediction is typed
#     `hostilenetworks:skeleton` and fabricates bone x24 (row 1), not the zombie rows.
# 11. a creeper model (gap 3 subset, 0.2.5) likewise: typed `hostilenetworks:creeper`,
#     FE -239x128, prediction fabricates gunpowder x32 (row 0), creeper_head untouched.
# 12. a spider model (gap 3 subset, 0.2.6) likewise: typed `hostilenetworks:spider`,
#     FE -239x128, prediction fabricates string x32 (row 0), spider_eye/cobweb untouched.
# 13. a drowned model (gap 3 subset, 0.2.7) likewise: typed `hostilenetworks:drowned`,
#     FE -239x128 per run; row 0 fabricates rotten_flesh x64, a second prediction
#     with row 1 fabricates copper_ingot x8, prior outputs unchanged.
# 14. a phantom model (gap 3 subset, 0.2.8) likewise: typed `hostilenetworks:phantom`,
#     FE -239x128; row 0 fabricates phantom_membrane x8, prior outputs unchanged.
# 15. a slime model (gap 3 subset, 0.2.9) likewise: typed `hostilenetworks:slime`,
#     FE -239x128 per run; row 0 fabricates slime_ball x32, a second prediction
#     with row 1 fabricates slime_block x3, prior outputs unchanged.
# 16. a cow model (gap 3 subset, 0.2.10) likewise: typed `hostilenetworks:cow`,
#     FE -239x64 per run; row 0 fabricates beef x32, a second prediction
#     with row 1 fabricates leather x24, prior outputs unchanged.
# 17. a squid model (gap 3 subset, 0.2.11) likewise: typed `hostilenetworks:squid`,
#     FE -239x32; row 0 (its only row) fabricates ink_sac x32, prior outputs unchanged.
# 18. a pig model (gap 3 subset, 0.2.12) likewise: typed `hostilenetworks:pig`,
#     FE -239x64; row 0 (its only row) fabricates porkchop x32, prior outputs unchanged.
# 19. a breeze model (gap 3 subset, 0.2.13) likewise: typed `hostilenetworks:breeze`,
#     FE -239x256; row 0 (its only row) fabricates breeze_rod x16, prior outputs unchanged.
# 20. a chicken model (gap 3 subset, 0.2.14) likewise, twice: typed
#     `hostilenetworks:chicken`, FE -239x64 per run; row 0 fabricates chicken x32, a second
#     prediction with row 1 fabricates feather x24, prior outputs unchanged.
# 21. a cod model (gap 3 subset, 0.2.15) likewise, twice: typed `hostilenetworks:cod`,
#     FE -239x32 per run; row 0 fabricates cod x32, a second prediction with row 1
#     fabricates bone_meal x2, prior outputs unchanged (the chicken and feather stacks
#     move to the inventory first: the fabricator's 4x4 outputs are full).
# 22. a witch model (gap 3 subset, 0.2.16) likewise, twice: typed `hostilenetworks:witch`,
#     FE -239x256 per run; row 0 fabricates redstone x16, a second prediction with row 5
#     fabricates glass_bottle x16, prior outputs unchanged (the cod and bone_meal stacks
#     move to the inventory first: the fabricator's 4x4 outputs are full again).
# 23. a glow_squid model (gap 3 subset, 0.2.17) likewise: typed `hostilenetworks:glow_squid`,
#     FE -239x32; row 0 (its only row) fabricates glow_ink_sac x32, prior outputs unchanged
#     (the redstone and glass_bottle stacks move to the inventory first: the 4x4 outputs
#     are full again).
# 24. a mooshroom model (gap 3 subset, 0.2.18) likewise, four times: typed
#     `hostilenetworks:mooshroom`, FE -239x64 per run; rows 0-3 fabricate beef x32,
#     leather x24, red_mushroom x16 and brown_mushroom x16, prior outputs unchanged
#     (the cow's beef and leather plus the zombie's iron ingot move to the inventory
#     first: four new rows need four free output slots).
# 25. a snow_golem model (gap 3 subset, 0.2.19) likewise: typed
#     `hostilenetworks:snow_golem`, FE -239x64; row 0 (its only row) fabricates
#     snowball x32, prior outputs unchanged (brown_mushroom x16 moves to the
#     inventory first: the 4x4 outputs are full after the mooshroom rows).
# 26. an iron_golem model (gap 3 subset, 0.2.20) likewise, twice: typed
#     `hostilenetworks:iron_golem`, FE -239x1024 per run; row 0 fabricates
#     iron_ingot x32, a second prediction with row 1 fabricates poppy x24,
#     prior outputs unchanged (the two snowball stacks move to the inventory
#     first: the 4x4 outputs are full again).
# 27. an evoker model (gap 3 subset, 0.2.21) likewise, twice: typed
#     `hostilenetworks:evoker`, FE -239x1024 per run; row 0 fabricates
#     totem_of_undying x2, a second prediction with row 1 fabricates emerald
#     x16, prior outputs unchanged (three stacks move to the inventory first:
#     the 4x4 outputs are full again).
# 28. a vindicator model (gap 3 subset, 0.2.22) likewise, twice: typed
#     `hostilenetworks:vindicator`, FE -239x512 per run; row 0 fabricates
#     emerald x8, a second prediction with row 1 fabricates iron_axe x1,
#     prior outputs unchanged (the totem and emerald stacks move to the
#     inventory first: the 4x4 outputs are full again).
# 29. a polar_bear model (gap 3 subset, 0.2.23) likewise, twice: typed
#     `hostilenetworks:polar_bear`, FE -239x64 per run; row 0 fabricates
#     cod x32, a second prediction with row 1 fabricates salmon x8,
#     prior outputs unchanged (the emerald and iron_axe stacks move to the
#     inventory first: the 4x4 outputs are full again; the optional
#     potionsmaster row is excluded, so salmon is row 1).
# 30. a guardian model (gap 3 subset, 0.2.24) likewise, twice: typed
#     `hostilenetworks:guardian`, FE -239x256 per run; row 0 fabricates
#     cod x24, a second prediction with row 1 fabricates prismarine_crystals
#     x16, prior outputs unchanged (the polar_bear cod and salmon stacks move
#     to the inventory first - guardian row 0 is cod and would otherwise merge;
#     the optional reliquary row is excluded, so prismarine_crystals is row 1).
# 31. an elder_guardian model (gap 3 subset, 0.2.25) likewise, seven times:
#     typed `hostilenetworks:elder_guardian`, FE -239x1024 per run; rows 0-6
#     fabricate cod x16, salmon x2, pufferfish x2, tropical_fish x2,
#     prismarine_crystals x8, prismarine_shard x24 and wet_sponge x32, prior
#     outputs unchanged (seven stacks move to the inventory first: the 4x4
#     outputs are full; cod and prismarine_crystals are parked so their rows
#     do not merge into the guardian stacks).
# 32. a rabbit model (gap 3 subset, 0.2.26) likewise, three times: typed
#     `hostilenetworks:rabbit`, FE -239x64 per run; rows 0-2 fabricate
#     rabbit_hide x32, rabbit x32 and rabbit_foot x8, prior outputs unchanged
#     (three stacks move to the inventory first: the 4x4 outputs are full).
# 33. a blaze model (gap 7 subset, 0.2.27): typed `hostilenetworks:blaze`,
#     FE -239x256; the base-drop slot is emptied first because the run banks the
#     newly carried `hostilenetworks:nether_prediction` (a different item than
#     the earlier runs' overworld_prediction), and its prediction fabricates
#     blaze_rod x16 (row 0, its only row). The blaze_rod living_matter recipe
#     (bone + 2 nether_prediction) crafts in the recipe phase with the other 21
#     carried living_matter recipes (the twilight ones need twilight_prediction).
# 34. a magma_cube model (gap 3 subset, 0.2.28): typed
#     `hostilenetworks:magma_cube`, FE -239x256; its run banks a second
#     `nether_prediction` (merging with the blaze run's stack), and its
#     prediction fabricates magma_cream x32 (row 0, its only row) with the
#     blaze_rod and every earlier output unchanged (one stack moves to the
#     inventory first: the 4x4 outputs are full; the optional reliquary
#     molten_core row is excluded).
# 35. a ghast model (gap 3 subset, 0.2.29) likewise, twice: typed
#     `hostilenetworks:ghast`, FE -239x256 per run; the runs bank a third and
#     fourth nether_prediction, rows 0-1 fabricate ghast_tear x16 and gunpowder
#     x32, prior outputs unchanged (two stacks move to the inventory first: the
#     4x4 outputs are full; the optional reliquary catalyzing_gland row is
#     excluded).
# 36. a shulker model (gap 3 subset, 0.2.30) likewise, twice: typed
#     `hostilenetworks:shulker`, FE -239x512 per run; the base-drop slot is
#     emptied first (its nether_prediction cannot merge with end_prediction),
#     the runs bank end_prediction, rows 0-1 fabricate shulker_shell x8 and
#     end_rod x4, prior outputs unchanged (two stacks move to the inventory
#     first: the 4x4 outputs are full).
# 37. a wither_skeleton model (gap 3 subset, 0.2.31) likewise, three times:
#     typed `hostilenetworks:wither_skeleton`, FE -239x768 per run; the
#     base-drop slot is emptied first (its end_prediction cannot merge with
#     nether_prediction), the runs bank nether_prediction, rows 0-2 fabricate
#     bone x24, coal x32 and wither_skeleton_skull x3, prior outputs unchanged
#     (three stacks move to the inventory first: the 4x4 outputs are full; the
#     bone stack is parked so row 0 cannot merge into the skeleton's bone; the
#     optional wstweaks and reliquary rows are excluded).
# 38. a wither model (gap 3 subset, 0.2.32) likewise, twice: typed
#     `hostilenetworks:wither`, FE -239x2560 per run (the chamber is charged
#     back to its 2,000,000 cap first); the base-drop slot is emptied first
#     (its nether_prediction cannot merge with end_prediction), the runs bank
#     end_prediction, row 0 (its only row) fabricates nether_star x1, prior
#     outputs unchanged (one stack moves to the inventory first: the 4x4
#     outputs are full).
# 39. an enderman model (gap 3 subset, 0.2.33) likewise, twice: typed
#     `hostilenetworks:enderman`, FE -239x512 per run (the chamber is charged
#     back to its 2,000,000 cap first); the base-drop slot is NOT emptied - it
#     holds the wither runs' end_prediction x2 and the runs bank the same item,
#     so it merges (asserted base_before + row + 1), rows 0-1 fabricate
#     ender_pearl x16 and end_crystal x1, prior outputs unchanged (two stacks
#     move to the inventory first: the 4x4 outputs are full; the endermanoverhaul
#     `variants` are not carried and the optional evilcraft/reliquary rows are
#     excluded).
# 40. an ender_dragon model (gap 3 subset, 0.2.34) likewise, twice: typed
#     `hostilenetworks:ender_dragon`, FE 2000000 -> 1021056 -> 42112 (exactly
#     -239x4096 per run; the chamber is charged back to its 2,000,000 cap
#     first); the base-drop slot is NOT emptied - it holds the enderman runs'
#     end_prediction x4 and the runs bank the same item, so it merges (asserted
#     base_before + row + 1), rows 0-1 fabricate dragon_breath x16 and
#     dragon_egg x1, prior outputs unchanged (two stacks move to the inventory
#     first: the 4x4 outputs are full).
# 41. a warden model (gap 3 subset, 0.2.35) likewise, twice: typed
#     `hostilenetworks:warden`, FE -239x2560 per run (the chamber is charged
#     back to its 2,000,000 cap first); the base-drop slot is NOT emptied - it
#     holds the ender_dragon runs' end_prediction x6 and the runs bank the same
#     item, so it merges (asserted base_before + row + 1), rows 0-1 fabricate
#     echo_shard x2 and sculk_catalyst x4, prior outputs unchanged (two stacks
#     move to the inventory first: the 4x4 outputs are full; the deeperdarker
#     and apothic_enchanting rows are optional upstream and excluded).
# 42. a zombified_piglin model (gap 3 subset, 0.2.36) likewise, twice: typed
#     `hostilenetworks:zombified_piglin`, FE -239x256 per run (the chamber is
#     charged back to its 2,000,000 cap first); the base-drop slot is emptied
#     first (it holds the warden runs' end_prediction x8, a different item than
#     nether_prediction), the runs bank nether_prediction x1 then x2, rows 0-1
#     fabricate rotten_flesh x64 and gold_ingot x8, prior outputs unchanged
#     (two stacks move to the inventory first: the 4x4 outputs are full; the
#     minecraft:piglin variant is not carried, so the two rows are the whole
#     model).
# 43. a hoglin model (gap 3 subset, 0.2.37) likewise, twice: typed
#     `hostilenetworks:hoglin`, FE -239x256 per run (the chamber is charged
#     back to its 2,000,000 cap first); the base-drop slot is NOT emptied - it
#     holds the zombified_piglin runs' nether_prediction x2 and the runs bank
#     the same item, so it merges (asserted base_before + row + 1), rows 0-1
#     fabricate porkchop x32 and leather x16, prior outputs unchanged (two
#     old stacks move to the inventory first: the 4x4 outputs are full; the
#     minecraft:zoglin variant is not carried, so the two rows are the whole
#     model).
#
# SELFTEST=1 flips the chamber assertion (it must FAIL), proving the check can fail.
# NEGATIVE=1 flips the training-mode assertion (a training run must NOT upgrade the model), so the
# new slice's assertion is fail-capable too.
# COUNTERFACTUAL=1 runs the same setup on a plain barrel instead of the chamber (no readout, no run).
# CONTROL_GAME=<a game built WITHOUT this package> adds the differential leg: the machine block is
# unknown there and the command does not exist.
set -euo pipefail
export LC_ALL=C

CLONE=${CLONE:-$PWD}
PORT=${PORT:-$CLONE}
CTL=${CTL:-$(command -v horizon-ctl || true)}
GAME=${GAME:-}
CONTROL_GAME=${CONTROL_GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
SOCK=${SOCK:-/tmp/opencode/hostilenetworks-e2e.sock}
SELFTEST=${SELFTEST:-0}
NEGATIVE=${NEGATIVE:-0}
COUNTERFACTUAL=${COUNTERFACTUAL:-0}
KEEP=${KEEP:-0}
WORLD=HostileNeuralNetworksE2E

[ -n "$CTL" ] && [ -x "$CTL" ] || {
    echo "missing horizon-ctl: set CTL=<a control binary for the launcher build>" >&2
    exit 1
}
[ -n "$GAME" ] && [ -x "$GAME" ] || {
    echo "missing horizon-client: set GAME=<a game the launcher built with this package>" >&2
    echo "  horizon-launcher native-build ports/hostilenetworks --instance <i> --trust-native-code" >&2
    exit 1
}
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }

SCRATCH=$(mktemp -d /tmp/opencode/hostilenetworks-home.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
cd "$SCRATCH"

ctl() { "$CTL" --socket "$SOCK" "$@"; }
say() { echo "== $* =="; }
fail() { echo "FAIL: $*" >&2; ctl logs --lines 80 >&2 || true; exit 1; }
command_() { ctl command "$1" >/dev/null; }
chat() { ctl chat "/$1" >/dev/null; }
slots() { ctl container "$1" "$2" "$3" | jq -c '[.slots[] | select(. != null)]'; }
count_at() { # count_at X Y Z ITEM
    slots "$1" "$2" "$3" \
        | jq -r --arg item "$4" '[.[] | select(.item == $item) | .count] | add // 0'
}
has() { # has X Y Z ITEM COUNT
    local got
    got=$(count_at "$1" "$2" "$3" "$4")
    [ "$got" = "$5" ] || fail "expected $5 x $4 at $1,$2,$3; got $got ($(slots "$1" "$2" "$3"))"
    echo "  has($1,$2,$3) $4 x$5: ok"
}
readout() { # readout X Y Z: the /hostilenetworks info line
    chat "hostilenetworks info $1 $2 $3"
    ctl wait 4 >/dev/null
    ctl messages 8 | jq -r '.chat[]' | grep -m1 -E '^(Simulation Chamber|Loot Fabricator|No machine)' || true
}
field() { # field LINE NAME -> the value after `NAME `
    sed -n "s/.*$2 \([^,]*\),.*/\1/p" <<<"$1"
}

cleanup() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    if [ "$KEEP" = 1 ]; then echo "kept scratch: $SCRATCH" >&2; else rm -rf "$SCRATCH" 2>/dev/null || true; fi
    echo "EXIT:$status"
}
trap cleanup EXIT

say "launch (offscreen, creative; the package's own content and code)"
"$CTL" --socket "$SOCK" launch \
    --game "$GAME" --world "$WORLD" --seed 20261105 --creative --offscreen --wait \
    --game-dir "$SCRATCH/game" --resources "$RES"
ctl wait-ready 180
# The slot commands are operator-level (machine contents are not public state); the harness player
# is made an operator from the console, the way a server admin would. `info` stays level 0 and
# still proves the ordinary-player path.
ctl command "op @a" >/dev/null 2>&1 || true
ctl wait 4 >/dev/null

say "a platform at y=100 near spawn"
PX=$(ctl state | jq -r '.player.position[0]' | cut -d. -f1)
PZ=$(ctl state | jq -r '.player.position[2]' | cut -d. -f1)
X=$PX
Z=$((PZ + 2))
Y=101
command_ "fill $((X-6)) 100 $((Z-6)) $((X+6)) 100 $((Z+4)) minecraft:stone"
command_ "fill $((X-6)) 101 $((Z-6)) $((X+6)) 110 $((Z+4)) minecraft:air"
ctl tp "$X.5" 101 "$((Z+3)).5" >/dev/null
ctl wait 20
command_ "gamerule spawn_mobs false"
command_ "gamerule spawn_monsters false"
ctl close >/dev/null 2>&1 || true
ctl wait 10

CHAMBER="$X $Y $Z"
FAB="$((X+2)) $Y $Z"
if [ "$COUNTERFACTUAL" = 1 ]; then
    command_ "setblock $X $Y $Z minecraft:barrel[facing=north]"
else
    command_ "setblock $X $Y $Z hostilenetworks:sim_chamber[facing=north]"
fi
command_ "setblock $((X+2)) $Y $Z hostilenetworks:loot_fabricator[facing=north]"
ctl wait 10
set -- $CHAMBER
chamber_block=$(ctl block "$1" "$2" "$3" | jq -r '.block // "unknown"')
fab_block=$(ctl block "$((X+2))" "$Y" "$Z" | jq -r '.block // "unknown"')
echo "chamber block: $chamber_block"
echo "fabricator block: $fab_block"
[ "$fab_block" = "hostilenetworks:loot_fabricator" ] || fail "the fabricator is $fab_block (did the package load?)"
if [ "$COUNTERFACTUAL" = 1 ]; then
    line=$(readout "$X" "$Y" "$Z")
    echo "barrel readout: $line"
    grep -q "No machine" <<<"$line" || fail "a barrel answered as a machine: $line"
    echo "PASS: a plain barrel is not a Simulation Chamber; the machine's behaviour is its own"
    exit 0
fi
[ "$chamber_block" = "hostilenetworks:sim_chamber" ] || fail "the chamber is $chamber_block"

say "control 1: no model in the chamber"
line=$(readout "$X" "$Y" "$Z")
echo "readout: $line"
grep -q "^Simulation Chamber:" <<<"$line" || fail "the chamber did not answer: $line"
[ "$(field "$line" fail)" = "model" ] || fail "expected fail model, got: $line"
ctl wait 40
[ "$(count_at "$X" "$Y" "$Z" minecraft:rotten_flesh)" = 0 ] || fail "the chamber produced loot without a model"
has "$X" "$Y" "$Z" hostilenetworks:prediction 0

say "put a zombie Data Model into slot 0 and type it"
ctl container "$X" "$Y" "$Z" hostilenetworks:data_model 1 >/dev/null
ctl wait 4
chat "hostilenetworks modelset $X $Y $Z 0 20 hostilenetworks:zombie"
ctl wait 4
ctl messages 4 | jq -r '.chat[]' | grep -m1 'Data Model' || true
line=$(readout "$X" "$Y" "$Z")
echo "readout: $line"
grep -q "model hostilenetworks:zombie" <<<"$line" || fail "the model did not land: $line"
grep -q "tier basic" <<<"$line" || fail "20 data should be the basic tier: $line"

say "an input (one prediction matrix) in slot 1"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 4

say "control 2: a model and an input, but no energy"
ctl wait 40
line=$(readout "$X" "$Y" "$Z")
echo "readout: $line"
[ "$(field "$line" fail)" = "energy" ] || fail "expected fail energy, got: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the chamber ran without energy: $line"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 0

if [ "$SELFTEST" = 1 ]; then
    say "SELFTEST=1: a chamber with no energy must have produced loot (it has not) (selftest, must fail)"
    has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 1
fi

say "a self-aware model (accuracy 1.0) so the run always yields a prediction"
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:zombie"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "readout: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"

say "charge the chamber and run one simulation"
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
ctl messages 4 | jq -r '.chat[]' | grep -m1 'Energy:' || true
ctl wait 60
line=$(readout "$X" "$Y" "$Z")
echo "mid-run: $line"
runtime=$(field "$line" runtime)
[ "$runtime" -gt 0 ] || fail "the chamber did not start: $line"
[ "$runtime" -lt 240 ] || fail "the runtime did not advance: $line"
# The energy spent follows the progress exactly: (240 - runtime) ticks of a
# 128 FE/t model. This does not depend on where the wait boundaries land.
energy=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
spent=$(( (240 - runtime) * 128 ))
[ "$energy" = "$(( 2000000 - spent ))" ] \
    || fail "the chamber spent the wrong energy at runtime $runtime: $line"
ctl wait 195
line=$(readout "$X" "$Y" "$Z")
echo "after the run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the run did not finish or restarted: $line"
# 239 draining ticks of a 128 FE/t model (the finishing tick takes none):
# 2,000,000 - 239 * 128.
energy=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy" = "1969408" ] || fail "the run did not cost 239 * 128 FE: $line"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
[ "$(count_at "$X" "$Y" "$Z" minecraft:rotten_flesh)" = 0 ] || fail "the chamber fabricated loot itself"

say "the chamber opens its 4-slot menu"
ctl tp "$X.5" 101 "$((Z+3)).5" >/dev/null
ctl look 180 20 >/dev/null
ctl wait 4
ctl look-at block "$X" "$Y" "$Z" south >/dev/null || echo "look-at did not aim (the interact still aims itself)"
ctl interact "$X" "$Y" "$Z" south >/dev/null || fail "the chamber did not open a menu"
ctl wait 6
menu_slots=$(ctl screen | jq '[.slots[] | select(.slot >= 300)] | length')
echo "menu slots: $menu_slots"
[ "$menu_slots" = 4 ] || fail "the chamber menu shows $menu_slots slots, expected 4"
# Visual evidence (owner ruling 2026-12-16): one rendered frame of the chamber's own
# screen while it is provably open, inside this same default leg. Hosted, the PNG lands
# in SHOT_DIR (e2e-shots/) and travels the e2e-shots artifact for a local read-open; the
# agent records the verdict + sha256 as text and deletes it.
SHOT_DIR=${SHOT_DIR:-$PORT/e2e-shots}
mkdir -p "$SHOT_DIR"
ctl screenshot "$SHOT_DIR/hostilenetworks-chamber.png" >/dev/null \
    || fail "the chamber screen screenshot failed"
echo "  screenshot: $SHOT_DIR/hostilenetworks-chamber.png"
# A press on the mode line is a menu button: it switches inference to training
# and back, which proves the screen-click -> menu-button path in game.
ui=$(ctl ui)
rect=$(jq -c '[.widgets[] | select(.id == "slot-300") | .bounds][0]' <<<"$ui")
ox=$(jq -r '.[0] - 26' <<<"$rect")
oy=$(jq -r '.[1] - 20' <<<"$rect")
cx=$(python3 -c "print($ox + 12)")
cy=$(python3 -c "print($oy + 48)")
ctl click-at "$cx" "$cy" >/dev/null || fail "the mode click failed"
ctl wait 6 >/dev/null
line=$(readout "$X" "$Y" "$Z")
echo "after the mode click: $(field "$line" mode)"
[ "$(field "$line" mode)" = "training" ] || fail "the mode click did not switch the mode: $line"
ctl click-at "$cx" "$cy" >/dev/null
ctl wait 6 >/dev/null
line=$(readout "$X" "$Y" "$Z")
echo "after the second mode click: $(field "$line" mode)"
[ "$(field "$line" mode)" = "inference" ] || fail "the second mode click did not switch back: $line"
ctl close >/dev/null 2>&1 || true
ctl wait 4

say "carry the prediction to the Loot Fabricator"
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl inventory | jq -r '.counts["hostilenetworks:prediction"] // 0' | grep -qx '[1-9][0-9]*' \
    || fail "the prediction was not taken: $(ctl inventory | jq -c '.counts')"
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
readout "$((X+2))" "$Y" "$Z" >/dev/null
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1

say "control 3: a charged fabricator with no selection produces nothing"
chat "hostilenetworks energy $((X+2)) $Y $Z 1000000"
ctl wait 4
ctl wait 70
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "readout: $fab_line"
grep -q "^Loot Fabricator:" <<<"$fab_line" || fail "the fabricator did not answer: $fab_line"
[ "$(field "$fab_line" selection)" = "-1" ] || fail "a fresh fabricator has a selection: $fab_line"
[ "$(field "$fab_line" runtime)" = "0" ] || fail "the fabricator ran without a selection: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 0

say "click palette row 2 (iron ingot x8) on the fabricator's own screen"
ctl tp "$((X+2)).5" 101 "$((Z+3)).5" >/dev/null
ctl wait 4
ctl look-at block "$((X+2))" "$Y" "$Z" south >/dev/null || echo "look-at did not aim (the interact still aims itself)"
ctl interact "$((X+2))" "$Y" "$Z" south >/dev/null || fail "the fabricator did not open a menu"
ctl wait 6
fab_slots=$(ctl screen | jq '[.slots[] | select(.slot >= 300)] | length')
echo "fabricator menu slots: $fab_slots"
[ "$fab_slots" = 17 ] || fail "the fabricator menu shows $fab_slots slots, expected 17"
# The prediction the chamber made carries its model, so the fabricator knows
# whose table to read (the menu reply shows an item's components).
prediction_components=$(ctl screen | jq -r '.slots[] | select(.slot == 300) | .components // ""')
echo "prediction components: $prediction_components"
grep -q 'hostilenetworks:data_model' <<<"$prediction_components" \
    || fail "the prediction does not carry its model: $prediction_components"
# The panel origin: the prediction slot (300) sits at (62, 20) inside a
# 176x186 panel, so the absolute slot rect gives the panel's own origin.
ui=$(ctl ui)
echo "gui size: $(jq -c '.gui_size' <<<"$ui")"
rect=$(jq -c '[.widgets[] | select(.id == "slot-300") | .bounds][0]' <<<"$ui")
echo "slot-300 bounds: $rect"
ox=$(jq -r '.[0] - 62' <<<"$rect")
oy=$(jq -r '.[1] - 20' <<<"$rect")
click_row() { # click_row INDEX -> clicks that palette row, prints the readout
    local cx cy line
    cx=$(python3 -c "print($ox + 10)")
    cy=$(python3 -c "print($oy + 66 + $1*10 + 5)")
    ctl click-at "$cx" "$cy" >/dev/null || fail "the palette click failed"
    ctl wait 6 >/dev/null
    line=$(readout "$((X+2))" "$Y" "$Z")
    echo "  click at $cx,$cy -> $(field "$line" selection)"
}
say "each palette row selects its drop"
for row in 0 1 2 3; do click_row "$row"; done
fab_line=$(readout "$((X+2))" "$Y" "$Z")
[ "$(field "$fab_line" selection)" = "3" ] \
    || fail "the last palette click did not select row 4: $fab_line"
say "and row 2 selects iron ingot x8"
click_row 1
fab_line=$(readout "$((X+2))" "$Y" "$Z")
[ "$(field "$fab_line" selection)" = "1" ] || fail "the palette click did not select row 2: $fab_line"
ctl close >/dev/null 2>&1 || true
ctl wait 4

say "fabricate one iron ingot drop"
ctl wait 70
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
[ "$(field "$fab_line" runtime)" = "0" ] || fail "the fabricator's runtime did not reset: $fab_line"

say "control 4: a wrong item (a Prediction Matrix) in the prediction slot"
ctl container "$((X+2))" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 4
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 70
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "readout: $fab_line"
[ "$(field "$fab_line" runtime)" = "0" ] || fail "the fabricator ran on a wrong item: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 0
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction_matrix 1

say "training mode upgrades the model and produces no loot"
# The counts are unambiguous only if the inference run's loot is out of the way: take the base
# drop into the player. (Slot 3's prediction went to the fabricator above.)
chat "hostilenetworks take $X $Y $Z 2"
ctl wait 4
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 0
chat "hostilenetworks modelset $X $Y $Z 0 20 hostilenetworks:zombie"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "before training: $line"
[ "$(field "$line" data)" = "20" ] || fail "the model should be back at 20 data: $line"
# Switch to training through the screen's own mode line, the path the menu button owns.
ctl tp "$X.5" 101 "$((Z+3)).5" >/dev/null
ctl look-at block "$X" "$Y" "$Z" south >/dev/null || true
ctl interact "$X" "$Y" "$Z" south >/dev/null || fail "the chamber did not open a menu"
ctl wait 6
ui=$(ctl ui)
rect=$(jq -c '[.widgets[] | select(.id == "slot-300") | .bounds][0]' <<<"$ui")
ox=$(jq -r '.[0] - 26' <<<"$rect")
oy=$(jq -r '.[1] - 20' <<<"$rect")
mcx=$(python3 -c "print($ox + 12)")
mcy=$(python3 -c "print($oy + 48)")
ctl click-at "$mcx" "$mcy" >/dev/null || fail "the mode click failed"
ctl wait 6
ctl close >/dev/null 2>&1 || true
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "mode after the click: $(field "$line" mode)"
[ "$(field "$line" mode)" = "training" ] || fail "the mode click did not reach training: $line"
# Read the energy BEFORE the input lands, so the arithmetic does not depend on when the tick saw it.
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 340
line=$(readout "$X" "$Y" "$Z")
echo "after training: $line"
[ "$(field "$line" data)" = "21" ] || fail "training did not add one data: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the training run did not finish: $line"
[ "$(field "$line" fail)" = "input" ] || fail "a finished training run should wait for input: $line"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 0
has "$X" "$Y" "$Z" hostilenetworks:prediction 0
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
# 299 draining ticks of a 154 FE/t training run (the finishing tick takes none).
[ "$energy_after" = "$(( energy_before - 299 * 154 ))" ] \
    || fail "training spent the wrong energy: before $energy_before, after $energy_after"
if [ "$NEGATIVE" = 1 ]; then
    say "NEGATIVE=1: a finished training run must NOT have upgraded the model (it did)"
    [ "$(field "$line" data)" = "20" ] \
        || fail "NEGATIVE: training upgraded the model to $(field "$line" data), so the assertion is alive"
fi

say "control 5: a self-aware model cannot be trained"
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:zombie"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 40
line=$(readout "$X" "$Y" "$Z")
echo "self-aware model in training: $line"
[ "$(field "$line" fail)" = "cannot_train" ] || fail "a self-aware model started a training run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "a refused training run is in progress: $line"
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$energy_before" ] \
    || fail "a refused training run spent energy: $energy_before -> $energy_after"

say "a skeleton model runs the same loop (gap 3 subset, 0.2.4)"
# The chamber is in training mode with a refused self-aware zombie and its
# input still in slot 1, so no energy drains while the model is swapped.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:skeleton"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "skeleton model set: $line"
grep -q "model hostilenetworks:skeleton" <<<"$line" || fail "the skeleton model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
# Switch training -> inference through the screen's own mode line.
ctl tp "$X.5" 101 "$((Z+3)).5" >/dev/null
ctl look-at block "$X" "$Y" "$Z" south >/dev/null || true
ctl interact "$X" "$Y" "$Z" south >/dev/null || fail "the chamber did not open a menu"
ctl wait 6
ui=$(ctl ui)
rect=$(jq -c '[.widgets[] | select(.id == "slot-300") | .bounds][0]' <<<"$ui")
ox=$(jq -r '.[0] - 26' <<<"$rect")
oy=$(jq -r '.[1] - 20' <<<"$rect")
ctl click-at "$(python3 -c "print($ox + 12)")" "$(python3 -c "print($oy + 48)")" >/dev/null || fail "the mode click failed"
ctl wait 6
ctl close >/dev/null 2>&1 || true
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "mode after the click: $(field "$line" mode)"
[ "$(field "$line" mode)" = "inference" ] || fail "the mode click did not switch to inference: $line"
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the skeleton run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the skeleton run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 128 ))" ] \
    || fail "the skeleton run spent the wrong energy: before $energy_before, after $energy_after"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the skeleton prediction to the fabricator (clearing the control-4
# matrix first, in the order the zombie carry proved), select bone row 1
# through the harness command, and fabricate.
chat "hostilenetworks take $((X+2)) $Y $Z 0"
ctl wait 4
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction_matrix 0
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
# `put` moves the HELD stack, and the held slot still points at the
# overworld_prediction taken during the training phase (run 49600897199 put
# that instead of the prediction). Select the prediction explicitly, then
# put, and assert the mod's own Put message names it.
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the skeleton prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 1"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating skeleton row 1: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:arrow 0
has "$((X+2))" "$Y" "$Z" minecraft:skeleton_skull 0
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a creeper model runs the same loop (gap 3 subset, 0.2.5)"
# The chamber is in inference with no input (the skeleton run consumed its
# matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:creeper"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "creeper model set: $line"
grep -q "model hostilenetworks:creeper" <<<"$line" || fail "the creeper model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the creeper run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the creeper run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 128 ))" ] \
    || fail "the creeper run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds the skeleton run's base drop, so a second base drop
# proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 2
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the creeper prediction with the held-stack discipline the skeleton
# phase proved (select explicitly, assert the mod's own Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the creeper prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating creeper row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:creeper_head 0
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a spider model runs the same loop (gap 3 subset, 0.2.6)"
# The chamber is in inference with no input (the creeper run consumed its
# matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:spider"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "spider model set: $line"
grep -q "model hostilenetworks:spider" <<<"$line" || fail "the spider model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the spider run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the spider run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 128 ))" ] \
    || fail "the spider run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds the skeleton and creeper runs' base drops, so a third
# base drop proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 3
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the spider prediction with the held-stack discipline the skeleton
# and creeper phases proved (select explicitly, assert the Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the spider prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating spider row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:spider_eye 0
has "$((X+2))" "$Y" "$Z" minecraft:cobweb 0
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a drowned model runs the same loop (gap 3 subset, 0.2.7)"
# The chamber is in inference with no input (the spider run consumed its
# matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:drowned"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "drowned model set: $line"
grep -q "model hostilenetworks:drowned" <<<"$line" || fail "the drowned model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the drowned readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the drowned run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the drowned run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 128 ))" ] \
    || fail "the drowned run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds the skeleton, creeper and spider runs' base drops, so a
# fourth base drop proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 4
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the drowned prediction with the held-stack discipline the skeleton,
# creeper and spider phases proved (select explicitly, assert Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the drowned prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating drowned row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 0
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
# A second drowned run: row 1 fabricates copper_ingot x8 and the rotten_flesh
# x64 from row 0 stays.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the second drowned run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the second drowned run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 128 ))" ] \
    || fail "the second drowned run spent the wrong energy: before $energy_before, after $energy_after"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 5
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the second drowned prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 1"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating drowned row 1: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a phantom model runs the same loop (gap 3 subset, 0.2.8)"
# The chamber is in inference with no input (the second drowned run consumed
# its matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:phantom"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "phantom model set: $line"
grep -q "model hostilenetworks:phantom" <<<"$line" || fail "the phantom model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the phantom readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the phantom run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the phantom run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 128 ))" ] \
    || fail "the phantom run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds the skeleton, creeper, spider and both drowned runs'
# base drops, so a sixth base drop proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 6
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the phantom prediction with the held-stack discipline the skeleton,
# creeper, spider and drowned phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the phantom prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating phantom row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a slime model runs the same loop twice (gap 3 subset, 0.2.9)"
# The chamber is in inference with no input (the phantom run consumed its
# matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:slime"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "slime model set: $line"
grep -q "model hostilenetworks:slime" <<<"$line" || fail "the slime model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the slime readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the slime run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the slime run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 128 ))" ] \
    || fail "the slime run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (6 after phantom), so a
# seventh base drop proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 7
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the slime prediction with the held-stack discipline the earlier
# phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the slime prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating slime row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 0
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
# A second slime run: row 1 fabricates slime_block x3 and the slime_ball
# x32 from row 0 stays.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the second slime run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the second slime run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 128 ))" ] \
    || fail "the second slime run spent the wrong energy: before $energy_before, after $energy_after"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 8
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the second slime prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 1"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating slime row 1: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a cow model runs the same loop twice (gap 3 subset, 0.2.10)"
# The chamber is in inference with no input (the second slime run consumed
# its matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:cow"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "cow model set: $line"
grep -q "model hostilenetworks:cow" <<<"$line" || fail "the cow model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the cow readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the cow run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the cow run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 64 ))" ] \
    || fail "the cow run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (8 after slime), so a
# ninth base drop proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 9
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the cow prediction with the held-stack discipline the earlier
# phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the cow prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating cow row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 0
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
# A second cow run: row 1 fabricates leather x24 and the beef x32 from
# row 0 stays.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the second cow run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the second cow run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 64 ))" ] \
    || fail "the second cow run spent the wrong energy: before $energy_before, after $energy_after"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 10
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the second cow prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 1"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating cow row 1: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a squid model runs the same loop (gap 3 subset, 0.2.11)"
# The chamber is in inference with no input (the second cow run consumed
# its matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:squid"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "squid model set: $line"
grep -q "model hostilenetworks:squid" <<<"$line" || fail "the squid model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the squid readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the squid run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the squid run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 32 ))" ] \
    || fail "the squid run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (10 after cow), so an
# eleventh base drop proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 11
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the squid prediction with the held-stack discipline the earlier
# phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the squid prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating squid row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a pig model runs the same loop (gap 3 subset, 0.2.12)"
# The chamber is in inference with no input (the squid run consumed its
# matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:pig"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "pig model set: $line"
grep -q "model hostilenetworks:pig" <<<"$line" || fail "the pig model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the pig readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the pig run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the pig run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 64 ))" ] \
    || fail "the pig run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (11 after squid), so a
# twelfth base drop proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 12
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the pig prediction with the held-stack discipline the earlier
# phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the pig prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating pig row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a breeze model runs the same loop (gap 3 subset, 0.2.13)"
# The chamber is in inference with no input (the pig run consumed its
# matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:breeze"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "breeze model set: $line"
grep -q "model hostilenetworks:breeze" <<<"$line" || fail "the breeze model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the breeze readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the breeze run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the breeze run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 256 ))" ] \
    || fail "the breeze run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (12 after pig), so a
# thirteenth base drop proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 13
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the breeze prediction with the held-stack discipline the earlier
# phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the breeze prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating breeze row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a chicken model runs the same loop twice (gap 3 subset, 0.2.14)"
# The chamber is in inference with no input (the breeze run consumed its
# matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:chicken"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "chicken model set: $line"
grep -q "model hostilenetworks:chicken" <<<"$line" || fail "the chicken model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the chicken readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the chicken run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the chicken run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 64 ))" ] \
    || fail "the chicken run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (13 after breeze), so a
# fourteenth base drop proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 14
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# Carry the chicken prediction with the held-stack discipline the earlier
# phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the chicken prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating chicken row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:chicken 32
has "$((X+2))" "$Y" "$Z" minecraft:feather 0
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
# A second chicken run: row 1 fabricates feather x24 and the chicken x32
# from row 0 stays.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the second chicken run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the second chicken run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 64 ))" ] \
    || fail "the second chicken run spent the wrong energy: before $energy_before, after $energy_after"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 15
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the second chicken prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 1"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating chicken row 1: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:feather 24
has "$((X+2))" "$Y" "$Z" minecraft:chicken 32
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a cod model runs the same loop twice (gap 3 subset, 0.2.15)"
# The chamber is in inference with no input (the chicken runs consumed their
# matrices), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:cod"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "cod model set: $line"
grep -q "model hostilenetworks:cod" <<<"$line" || fail "the cod model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the cod readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the cod run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the cod run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 32 ))" ] \
    || fail "the cod run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (15 after chicken), so a
# sixteenth proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 16
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# The fabricator's 4x4 outputs are all taken by the earlier models' drops, so
# free two of them: the chicken and feather stacks move to the player
# inventory, where their counts are read back unchanged.
chat "hostilenetworks take $((X+2)) $Y $Z 15"
ctl wait 4
chat "hostilenetworks take $((X+2)) $Y $Z 16"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:chicken"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken chicken stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:feather"] // 0' <<<"$inv")" = 24 ] \
    || fail "the taken feather stack changed: $(jq -c '.counts' <<<"$inv")"
has "$((X+2))" "$Y" "$Z" minecraft:chicken 0
has "$((X+2))" "$Y" "$Z" minecraft:feather 0
# Carry the cod prediction with the held-stack discipline the earlier phases
# proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the cod prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating cod row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:cod 32
has "$((X+2))" "$Y" "$Z" minecraft:bone_meal 0
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
# A second cod run: row 1 fabricates bone_meal x2 and the cod x32 from row 0
# stays.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the second cod run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the second cod run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 32 ))" ] \
    || fail "the second cod run spent the wrong energy: before $energy_before, after $energy_after"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 17
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putced: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the second cod prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 1"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating cod row 1: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:bone_meal 2
has "$((X+2))" "$Y" "$Z" minecraft:cod 32
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a witch model runs the same loop twice (gap 3 subset, 0.2.16)"
# The chamber is in inference with no input (the cod runs consumed their
# matrices), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:witch"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "witch model set: $line"
grep -q "model hostilenetworks:witch" <<<"$line" || fail "the witch model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the witch readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the witch run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the witch run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 256 ))" ] \
    || fail "the witch run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (17 after cod), so an
# eighteenth proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 18
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# The fabricator's 4x4 outputs are all taken again by the cod rows, so free
# two of them: the cod x32 and bone_meal x2 stacks move to the player
# inventory, where their counts are read back unchanged.
chat "hostilenetworks take $((X+2)) $Y $Z 15"
ctl wait 4
chat "hostilenetworks take $((X+2)) $Y $Z 16"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:cod"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken cod stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:bone_meal"] // 0' <<<"$inv")" = 2 ] \
    || fail "the taken bone_meal stack changed: $(jq -c '.counts' <<<"$inv")"
has "$((X+2))" "$Y" "$Z" minecraft:cod 0
has "$((X+2))" "$Y" "$Z" minecraft:bone_meal 0
# Carry the witch prediction with the held-stack discipline the earlier
# phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putwitch: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the witch prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating witch row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:redstone 16
has "$((X+2))" "$Y" "$Z" minecraft:glowstone_dust 0
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
# A second witch run: row 5 fabricates glass_bottle x16 and the redstone x16
# from row 0 stays.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the second witch run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the second witch run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 256 ))" ] \
    || fail "the second witch run spent the wrong energy: before $energy_before, after $energy_after"
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 19
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putwitch2: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the second witch prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 5"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating witch row 5: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:glass_bottle 16
has "$((X+2))" "$Y" "$Z" minecraft:redstone 16
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a glow_squid model runs the same loop (gap 3 subset, 0.2.17)"
# The chamber is in inference with no input (the witch runs consumed their
# matrices), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:glow_squid"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "glow_squid model set: $line"
grep -q "model hostilenetworks:glow_squid" <<<"$line" || fail "the glow_squid model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the glow_squid readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the glow_squid run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the glow_squid run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 32 ))" ] \
    || fail "the glow_squid run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (19 after the second witch
# run), so a twentieth proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 20
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# The fabricator's 4x4 outputs are full again after the witch rows, so free
# two of them: redstone x16 and glass_bottle x16 move to the player inventory.
chat "hostilenetworks take $((X+2)) $Y $Z 15"
ctl wait 4
chat "hostilenetworks take $((X+2)) $Y $Z 16"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:redstone"] // 0' <<<"$inv")" = 16 ] \
    || fail "the taken redstone stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:glass_bottle"] // 0' <<<"$inv")" = 16 ] \
    || fail "the taken glass_bottle stack changed: $(jq -c '.counts' <<<"$inv")"
has "$((X+2))" "$Y" "$Z" minecraft:redstone 0
has "$((X+2))" "$Y" "$Z" minecraft:glass_bottle 0
# Carry the glow_squid prediction with the held-stack discipline the earlier
# phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putglow: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the glow_squid prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating glow_squid row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:glow_ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a mooshroom model runs the same loop four times (gap 3 subset, 0.2.18)"
# The chamber is in inference with no input (the glow_squid run consumed its
# matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:mooshroom"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "mooshroom model set: $line"
grep -q "model hostilenetworks:mooshroom" <<<"$line" || fail "the mooshroom model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the mooshroom readout data is not 1254: $line"
# The 4x4 outputs hold fifteen stacks (one free slot) after the glow_squid row,
# and the mooshroom's four rows need four: the cow's beef x32 and leather x24
# (which the new rows would merge into) and the zombie's iron ingot x8 move to
# the player inventory first, where they are read back unchanged. The inventory
# is cleared first so those three stacks land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it).
command_ "clear @s"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq '.counts | length' <<<"$inv")" = 0 ] \
    || fail "the inventory did not clear: $(jq -c '.counts' <<<"$inv")"
chat "hostilenetworks take $((X+2)) $Y $Z 10"
ctl wait 4
chat "hostilenetworks take $((X+2)) $Y $Z 11"
ctl wait 4
chat "hostilenetworks take $((X+2)) $Y $Z 1"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:beef"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken beef stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:leather"] // 0' <<<"$inv")" = 24 ] \
    || fail "the taken leather stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:iron_ingot"] // 0' <<<"$inv")" = 8 ] \
    || fail "the taken iron ingot stack changed: $(jq -c '.counts' <<<"$inv")"
has "$((X+2))" "$Y" "$Z" minecraft:beef 0
has "$((X+2))" "$Y" "$Z" minecraft:leather 0
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 0
for row in 0 1 2 3; do
    line=$(readout "$X" "$Y" "$Z")
    energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the mooshroom run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the mooshroom run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 64 ))" ] \
        || fail "the mooshroom run $row spent the wrong energy: before $energy_before, after $energy_after"
    # Slot 2 still holds every prior run's base drop (20 after glow_squid), so
    # one more per run proves this run completed too.
    has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction "$(( 21 + row ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putmoo$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the mooshroom prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating mooshroom row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:brown_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:glow_ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a snow_golem model runs the same loop (gap 3 subset, 0.2.19)"
# The chamber is in inference with no input (the mooshroom runs consumed their
# matrices), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:snow_golem"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "snow_golem model set: $line"
grep -q "model hostilenetworks:snow_golem" <<<"$line" || fail "the snow_golem model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the snow_golem readout data is not 1254: $line"
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the snow_golem run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the snow_golem run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 64 ))" ] \
    || fail "the snow_golem run spent the wrong energy: before $energy_before, after $energy_after"
# Slot 2 still holds every prior run's base drop (24 after the mooshroom runs),
# so a twenty-fifth proves this run completed too.
has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction 25
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
# The fabricator's 4x4 outputs are full after the mooshroom rows, and the
# snowball row needs two slots (32 snowballs at the item's max stack of 16),
# so free two: glow_ink_sac x32 and brown_mushroom x16 move to the player
# inventory.
chat "hostilenetworks take $((X+2)) $Y $Z 15"
ctl wait 4
chat "hostilenetworks take $((X+2)) $Y $Z 16"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:glow_ink_sac"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken glow_ink_sac stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:brown_mushroom"] // 0' <<<"$inv")" = 16 ] \
    || fail "the taken brown_mushroom stack changed: $(jq -c '.counts' <<<"$inv")"
has "$((X+2))" "$Y" "$Z" minecraft:glow_ink_sac 0
has "$((X+2))" "$Y" "$Z" minecraft:brown_mushroom 0
# Carry the snow_golem prediction with the held-stack discipline the earlier
# phases proved (select explicitly, Put message).
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putsnow: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the snow_golem prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating snow_golem row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:snowball 32
# The row's 32 exceeds the snowball's max stack of 16, so the drop must have
# split across two slots instead of one invalid stack.
snow_max=$(slots "$((X+2))" "$Y" "$Z" | jq -r '[.[] | select(.item == "minecraft:snowball") | .count] | max // 0')
[ "$snow_max" = 16 ] || fail "the snowball did not split at the item's max stack: $snow_max"
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:breeze_rod 16
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "an iron_golem model runs the same loop twice (gap 3 subset, 0.2.20)"
# The chamber is in inference with no input (the snow_golem run consumed its
# matrix), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:iron_golem"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "iron_golem model set: $line"
grep -q "model hostilenetworks:iron_golem" <<<"$line" || fail "the iron_golem model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the iron_golem readout data is not 1254: $line"
# The 4x4 outputs are full again after the snow_golem split, and the
# iron_golem's two rows need two slots: the two snowball stacks move to the
# player inventory first. The inventory is cleared first so they land in the
# hotbar and the later `select hostilenetworks:prediction` can still reach the
# prediction (a full hotbar sends it to the main inventory, where select
# refuses it) - the mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq '.counts | length' <<<"$inv")" = 0 ] \
    || fail "the inventory did not clear: $(jq -c '.counts' <<<"$inv")"
snow_slots=$(ctl container "$((X+2))" "$Y" "$Z" \
    | jq -r '.slots | to_entries[] | select(.value.item == "minecraft:snowball") | .key')
[ "$(wc -w <<<"$snow_slots")" -eq 2 ] \
    || fail "expected two snowball stacks in the fabricator, got slots: $snow_slots"
for slot in $snow_slots; do
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:snowball"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken snowball stacks changed: $(jq -c '.counts' <<<"$inv")"
has "$((X+2))" "$Y" "$Z" minecraft:snowball 0
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the iron_golem run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the iron_golem run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 1024 ))" ] \
        || fail "the iron_golem run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # Slot 2 still holds every prior run's base drop (25 after snow_golem), so
    # one more per run proves this run completed too.
    has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction "$(( 26 + row ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putiron$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the iron_golem prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating iron_golem row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:iron_ingot 32
has "$((X+2))" "$Y" "$Z" minecraft:poppy 24
# Every earlier output still held is unchanged (the snowball stacks are the
# ones parked in the inventory above).
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "an evoker model runs the same loop twice (gap 3 subset, 0.2.21)"
# The chamber is in inference with no input (the iron_golem runs consumed their
# matrices), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:evoker"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "evoker model set: $line"
grep -q "model hostilenetworks:evoker" <<<"$line" || fail "the evoker model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the evoker readout data is not 1254: $line"
# The 4x4 outputs are full again after the iron_golem rows, and the evoker's two
# rows need three slots (two totems at the item's max stack of 1, one emerald
# stack): free three. The inventory is cleared first so they land in the hotbar
# and the later `select hostilenetworks:prediction` can still reach the
# prediction (a full hotbar sends it to the main inventory, where select
# refuses it) - the mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq '.counts | length' <<<"$inv")" = 0 ] \
    || fail "the inventory did not clear: $(jq -c '.counts' <<<"$inv")"
for item in minecraft:iron_ingot minecraft:poppy minecraft:breeze_rod; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:iron_ingot"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken iron_ingot stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:poppy"] // 0' <<<"$inv")" = 24 ] \
    || fail "the taken poppy stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:breeze_rod"] // 0' <<<"$inv")" = 16 ] \
    || fail "the taken breeze_rod stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the evoker run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the evoker run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 1024 ))" ] \
        || fail "the evoker run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # Slot 2 still holds every prior run's base drop (27 after iron_golem), so
    # one more per run proves this run completed too.
    has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction "$(( 28 + row ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putevoker$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the evoker prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating evoker row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:totem_of_undying 2
has "$((X+2))" "$Y" "$Z" minecraft:emerald 16
# Every earlier output still held is unchanged (the iron_ingot, poppy and
# breeze_rod stacks are the ones parked in the inventory above).
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a vindicator model runs the same loop twice (gap 3 subset, 0.2.22)"
# The chamber is in inference with no input (the evoker runs consumed their
# matrices), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:vindicator"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "vindicator model set: $line"
grep -q "model hostilenetworks:vindicator" <<<"$line" || fail "the vindicator model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the vindicator readout data is not 1254: $line"
# The 4x4 outputs are full again after the evoker rows, and the vindicator's
# two rows need two slots (emerald x8, iron_axe x1): free two. The inventory is
# cleared first so they land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq '.counts | length' <<<"$inv")" = 0 ] \
    || fail "the inventory did not clear: $(jq -c '.counts' <<<"$inv")"
for item in minecraft:totem_of_undying minecraft:emerald; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:totem_of_undying"] // 0' <<<"$inv")" = 1 ] \
    || fail "the taken totem stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:emerald"] // 0' <<<"$inv")" = 16 ] \
    || fail "the taken emerald stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the vindicator run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the vindicator run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 512 ))" ] \
        || fail "the vindicator run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # Slot 2 still holds every prior run's base drop (29 after evoker), so one
    # more per run proves this run completed too.
    has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction "$(( 30 + row ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putvindicator$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the vindicator prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating vindicator row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:emerald 8
has "$((X+2))" "$Y" "$Z" minecraft:iron_axe 1
# Every earlier output still held is unchanged (the totem and emerald stacks
# are the ones parked in the inventory above).
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a polar_bear model runs the same loop twice (gap 3 subset, 0.2.23)"
# The chamber is in inference with no input (the vindicator runs consumed their
# matrices), so no energy drains while the model is swapped and input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:polar_bear"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "polar_bear model set: $line"
grep -q "model hostilenetworks:polar_bear" <<<"$line" || fail "the polar_bear model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the polar_bear readout data is not 1254: $line"
# The 4x4 outputs are full again after the vindicator rows, and the polar_bear's
# two rows need two slots (cod x32, salmon x8): free two. The inventory is
# cleared first so they land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq '.counts | length' <<<"$inv")" = 0 ] \
    || fail "the inventory did not clear: $(jq -c '.counts' <<<"$inv")"
for item in minecraft:emerald minecraft:iron_axe; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:emerald"] // 0' <<<"$inv")" = 8 ] \
    || fail "the taken emerald stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:iron_axe"] // 0' <<<"$inv")" = 1 ] \
    || fail "the taken iron_axe stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the polar_bear run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the polar_bear run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 64 ))" ] \
        || fail "the polar_bear run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # Slot 2 still holds every prior run's base drop (31 after vindicator), so one
    # more per run proves this run completed too.
    has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction "$(( 32 + row ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putpolar$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the polar_bear prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating polar_bear row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:cod 32
has "$((X+2))" "$Y" "$Z" minecraft:salmon 8
# Every earlier output still held is unchanged (the emerald and iron_axe stacks
# are the ones parked in the inventory above).
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a guardian model runs the same loop twice (gap 3 subset, 0.2.24)"
# The polar_bear phase left the chamber below the guardian's 61,184 FE per run
# (57,250), so the first inserted matrix started a cycle that ran dry mid-way
# (runtime 17, fail energy_mid_cycle). Charge it, let that cycle finish and take
# its prediction, so the two asserted runs below start from a clean slot 3 and
# an exactly known energy.
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "guardian start after the drained cycle: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the mid-cycle run did not finish after the charge: $line"
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:guardian"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "guardian model set: $line"
grep -q "model hostilenetworks:guardian" <<<"$line" || fail "the guardian model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the guardian readout data is not 1254: $line"
# The 4x4 outputs are full again after the polar_bear rows, and the guardian's
# two rows need two slots (cod x24, prismarine_crystals x16): free two. The
# polar_bear cod x32 stack is taken first because guardian row 0 is cod and
# would otherwise merge into it; salmon x8 frees the second slot. The inventory
# is cleared first so they land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq '.counts | length' <<<"$inv")" = 0 ] \
    || fail "the inventory did not clear: $(jq -c '.counts' <<<"$inv")"
for item in minecraft:cod minecraft:salmon; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:cod"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken cod stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:salmon"] // 0' <<<"$inv")" = 8 ] \
    || fail "the taken salmon stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the guardian run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the guardian run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 256 ))" ] \
        || fail "the guardian run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # Slot 2 still holds every prior run's base drop (33: the drained cycle
    # above had already banked its base drop when it started), so one more per
    # run proves this run completed too.
    has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction "$(( 34 + row ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putguardian$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the guardian prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating guardian row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:cod 24
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 16
# Every earlier output still held is unchanged (the polar_bear cod and salmon
# stacks are the ones parked in the inventory above).
has "$((X+2))" "$Y" "$Z" minecraft:beef 32
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:string 32
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:totem_of_undying 1
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "an elder_guardian model runs the same loop twice (gap 3 subset, 0.2.25)"
# Charge-and-drain start: the previous phase can leave the chamber mid-cycle or
# under one run's cost (1024 x 239 = 244,736 FE); charge it, let any in-flight
# cycle finish and take its prediction, so the seven asserted runs below start
# from a clean slot 3 and an exactly known energy.
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "elder_guardian start after the drained cycle: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the mid-cycle run did not finish after the charge: $line"
if [ "$(count_at "$X" "$Y" "$Z" hostilenetworks:prediction)" != 0 ]; then
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
fi
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:overworld_prediction)
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:elder_guardian"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "elder_guardian model set: $line"
grep -q "model hostilenetworks:elder_guardian" <<<"$line" || fail "the elder_guardian model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the elder_guardian readout data is not 1254: $line"
# The 4x4 outputs are full after the guardian rows, and the elder guardian's
# seven rows need seven free slots. cod and prismarine_crystals are taken first
# because rows 0 and 4 would merge into the guardian stacks; five more stacks
# free the rest. The inventory is cleared first so the parked stacks land in
# the hotbar and the later `select hostilenetworks:prediction` can still reach
# the prediction (a full hotbar sends it to the main inventory, where select
# refuses it).
command_ "clear @s"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq '.counts | length' <<<"$inv")" = 0 ] \
    || fail "the inventory did not clear: $(jq -c '.counts' <<<"$inv")"
for item in minecraft:cod minecraft:prismarine_crystals minecraft:beef minecraft:bone \
             minecraft:gunpowder minecraft:string minecraft:rotten_flesh; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:cod"] // 0' <<<"$inv")" = 24 ] \
    || fail "the taken guardian cod stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:prismarine_crystals"] // 0' <<<"$inv")" = 16 ] \
    || fail "the taken guardian prismarine_crystals stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1 2 3 4 5 6; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the elder_guardian run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the elder_guardian run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 1024 ))" ] \
        || fail "the elder_guardian run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # One more base drop per run proves this run completed too; the count is
    # relative because the drained cycle may have banked one more at its start.
    has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction "$(( base_before + 1 + row ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putelder$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the elder_guardian prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating elder_guardian row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:cod 16
has "$((X+2))" "$Y" "$Z" minecraft:salmon 2
has "$((X+2))" "$Y" "$Z" minecraft:pufferfish 2
has "$((X+2))" "$Y" "$Z" minecraft:tropical_fish 2
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_shard 24
has "$((X+2))" "$Y" "$Z" minecraft:wet_sponge 32
# Every earlier output still held is unchanged; the guardian stacks (cod,
# prismarine_crystals) are the ones parked in the inventory above.
has "$((X+2))" "$Y" "$Z" minecraft:copper_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:phantom_membrane 8
has "$((X+2))" "$Y" "$Z" minecraft:slime_ball 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:totem_of_undying 1
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
for pair in minecraft:beef:32 minecraft:bone:24 minecraft:gunpowder:32 \
            minecraft:string:32 minecraft:rotten_flesh:64; do
    item=${pair%:*}; want=${pair##*:}
    got=$(jq -r --arg i "$item" '.counts[$i] // 0' <<<"$inv")
    [ "$got" = "$want" ] || fail "the parked $item stack changed: want $want, got $got"
done

say "a rabbit model runs the same loop three times (gap 3 subset, 0.2.26)"
# Charge-and-drain start: the previous phase can leave the chamber mid-cycle or
# under one run's cost (64 x 239 = 15,296 FE); charge it, let any in-flight
# cycle finish and take its prediction, so the three asserted runs below start
# from a clean slot 3 and an exactly known energy.
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "rabbit start after the drained cycle: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the mid-cycle run did not finish after the charge: $line"
if [ "$(count_at "$X" "$Y" "$Z" hostilenetworks:prediction)" != 0 ]; then
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
fi
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:overworld_prediction)
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:rabbit"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "rabbit model set: $line"
grep -q "model hostilenetworks:rabbit" <<<"$line" || fail "the rabbit model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the rabbit readout data is not 1254: $line"
# The 4x4 outputs are full after the elder_guardian rows, and the rabbit's three
# rows need three free slots. None of them collides with an existing stack
# (rabbit_hide, rabbit, rabbit_foot are new ids), so any three stacks may be
# parked. The inventory is cleared first so they land in the hotbar and the
# later `select hostilenetworks:prediction` can still reach the prediction (a
# full hotbar sends it to the main inventory, where select refuses it).
command_ "clear @s"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq '.counts | length' <<<"$inv")" = 0 ] \
    || fail "the inventory did not clear: $(jq -c '.counts' <<<"$inv")"
for item in minecraft:copper_ingot minecraft:phantom_membrane minecraft:slime_ball; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:copper_ingot"] // 0' <<<"$inv")" = 8 ] \
    || fail "the taken copper_ingot stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:phantom_membrane"] // 0' <<<"$inv")" = 8 ] \
    || fail "the taken phantom_membrane stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:slime_ball"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken slime_ball stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1 2; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the rabbit run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the rabbit run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 64 ))" ] \
        || fail "the rabbit run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # One more base drop per run proves this run completed too; the count is
    # relative because the drained cycle may have banked one more at its start.
    has "$X" "$Y" "$Z" hostilenetworks:overworld_prediction "$(( base_before + 1 + row ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putrabbit$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the rabbit prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating rabbit row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:rabbit_hide 32
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:rabbit_foot 8
# Every earlier output still held is unchanged; copper_ingot, phantom_membrane
# and slime_ball are the ones parked in the inventory above.
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:totem_of_undying 1
has "$((X+2))" "$Y" "$Z" minecraft:cod 16
has "$((X+2))" "$Y" "$Z" minecraft:salmon 2
has "$((X+2))" "$Y" "$Z" minecraft:pufferfish 2
has "$((X+2))" "$Y" "$Z" minecraft:tropical_fish 2
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_shard 24
has "$((X+2))" "$Y" "$Z" minecraft:wet_sponge 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
for pair in minecraft:copper_ingot:8 minecraft:phantom_membrane:8 minecraft:slime_ball:32; do
    item=${pair%:*}; want=${pair##*:}
    got=$(jq -r --arg i "$item" '.counts[$i] // 0' <<<"$inv")
    [ "$got" = "$want" ] || fail "the parked $item stack changed: want $want, got $got"
done

say "a blaze model runs the same loop and banks nether_prediction (gap 7 subset, 0.2.27)"
# Charge-and-drain start, the rabbit phase's discipline: the previous phase can
# leave the chamber mid-cycle or under one run's cost (256 x 239 = 61,184 FE).
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "blaze start after the drained cycle: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the mid-cycle run did not finish after the charge: $line"
if [ "$(count_at "$X" "$Y" "$Z" hostilenetworks:prediction)" != 0 ]; then
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
fi
# The base-drop slot still holds every earlier model's overworld_prediction; a
# blaze run banks nether_prediction, a different item that cannot merge there,
# so the stack must move out first (otherwise the output gate would block).
chat "hostilenetworks take $X $Y $Z 2"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:nether_prediction)
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:blaze"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "blaze model set: $line"
grep -q "model hostilenetworks:blaze" <<<"$line" || fail "the blaze model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the blaze readout data is not 1254: $line"
# The 4x4 outputs are full after the rabbit rows; the blaze's one row needs one
# free slot. The inventory is cleared first so the parked stack and the later
# `select hostilenetworks:prediction` behave (the mooshroom phase's trap).
command_ "clear @s"
ctl wait 4
slot=$(ctl container "$((X+2))" "$Y" "$Z" \
    | jq -r '.slots | to_entries[] | select(.value.item == "minecraft:cod") | .key' | head -1)
[ -n "$slot" ] || fail "no minecraft:cod stack in the fabricator to free"
chat "hostilenetworks take $((X+2)) $Y $Z $slot"
ctl wait 4
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the blaze run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the blaze run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 256 ))" ] \
    || fail "the blaze run spent the wrong energy: before $energy_before, after $energy_after"
has "$X" "$Y" "$Z" hostilenetworks:nether_prediction "$(( base_before + 1 ))"
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putblaze: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the blaze prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating blaze row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:blaze_rod 16
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0

say "a magma_cube model runs the same loop and banks a second nether_prediction (gap 3 subset, 0.2.28)"
# Charge-and-drain start, the blaze phase's discipline: the previous phase can
# leave the chamber mid-cycle or under one run's cost (256 x 239 = 61,184 FE).
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "magma_cube start after the drained cycle: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the mid-cycle run did not finish after the charge: $line"
if [ "$(count_at "$X" "$Y" "$Z" hostilenetworks:prediction)" != 0 ]; then
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
fi
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:nether_prediction)
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:magma_cube"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "magma_cube model set: $line"
grep -q "model hostilenetworks:magma_cube" <<<"$line" || fail "the magma_cube model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the magma_cube readout data is not 1254: $line"
# The 4x4 outputs are full after the blaze row; the magma_cube's one row needs
# one free slot. The inventory is cleared first so the parked stack and the
# later `select hostilenetworks:prediction` behave (the mooshroom phase's trap).
command_ "clear @s"
ctl wait 4
slot=$(ctl container "$((X+2))" "$Y" "$Z" \
    | jq -r '.slots | to_entries[] | select(.value.item == "minecraft:rabbit_foot") | .key' | head -1)
[ -n "$slot" ] || fail "no minecraft:rabbit_foot stack in the fabricator to free"
chat "hostilenetworks take $((X+2)) $Y $Z $slot"
ctl wait 4
ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
ctl wait 280
line=$(readout "$X" "$Y" "$Z")
echo "after the magma_cube run: $line"
[ "$(field "$line" runtime)" = "0" ] || fail "the magma_cube run did not finish: $line"
energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_after" = "$(( energy_before - 239 * 256 ))" ] \
    || fail "the magma_cube run spent the wrong energy: before $energy_before, after $energy_after"
has "$X" "$Y" "$Z" hostilenetworks:nether_prediction "$(( base_before + 1 ))"
has "$X" "$Y" "$Z" hostilenetworks:prediction 1
has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
chat "hostilenetworks take $X $Y $Z 3"
ctl wait 4
ctl select hostilenetworks:prediction >/dev/null || true
ctl wait 4
chat "hostilenetworks put $((X+2)) $Y $Z 0"
ctl wait 4
put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
echo "putmagma: $put_line"
grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
    || fail "the held stack put was not the magma_cube prediction: $put_line"
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
chat "hostilenetworks fab $((X+2)) $Y $Z 0"
ctl wait 4
ctl wait 80
fab_line=$(readout "$((X+2))" "$Y" "$Z")
echo "after fabricating magma_cube row 0: $fab_line"
has "$((X+2))" "$Y" "$Z" minecraft:magma_cream 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
# The blaze and every earlier output still held is unchanged; the rabbit_foot
# stack freed above is the one exception and sits in the inventory instead.
has "$((X+2))" "$Y" "$Z" minecraft:blaze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:wet_sponge 32
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_shard 24
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" minecraft:tropical_fish 2
has "$((X+2))" "$Y" "$Z" minecraft:pufferfish 2
has "$((X+2))" "$Y" "$Z" minecraft:salmon 2
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:rabbit_hide 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:red_mushroom 16
has "$((X+2))" "$Y" "$Z" minecraft:leather 24
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:rabbit_foot"] // 0' <<<"$inv")
[ "$got" = 8 ] || fail "the freed rabbit_foot stack is not in the inventory: want 8, got $got"

say "a ghast model runs the same loop twice (gap 3 subset, 0.2.29)"
# The chamber has no input left after the magma_cube run, so no energy drains
# while the model is swapped and the input added.
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:nether_prediction)
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:ghast"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "ghast model set: $line"
grep -q "model hostilenetworks:ghast" <<<"$line" || fail "the ghast model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the ghast readout data is not 1254: $line"
# The 4x4 outputs are full after the magma_cube row, and the ghast's two rows
# need two slots (ghast_tear x16, gunpowder x32): free two. The inventory is
# cleared first so they land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
for item in minecraft:red_mushroom minecraft:leather; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:red_mushroom"] // 0' <<<"$inv")" = 16 ] \
    || fail "the taken red_mushroom stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:leather"] // 0' <<<"$inv")" = 24 ] \
    || fail "the taken leather stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the ghast run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the ghast run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 256 ))" ] \
        || fail "the ghast run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # The base-drop slot holds the earlier runs' nether_prediction (2 after
    # magma_cube), so one more per run proves this run completed too.
    has "$X" "$Y" "$Z" hostilenetworks:nether_prediction "$(( base_before + row + 1 ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putghast$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the ghast prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating ghast row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:ghast_tear 16
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
# Every earlier output still held is unchanged; the red_mushroom and leather
# stacks freed above are the exception and sit in the inventory instead.
has "$((X+2))" "$Y" "$Z" minecraft:magma_cream 32
has "$((X+2))" "$Y" "$Z" minecraft:blaze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:wet_sponge 32
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_shard 24
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:red_mushroom"] // 0' <<<"$inv")
[ "$got" = 16 ] || fail "the parked red_mushroom stack is not in the inventory: want 16, got $got"
got=$(jq -r '.counts["minecraft:leather"] // 0' <<<"$inv")
[ "$got" = 24 ] || fail "the parked leather stack is not in the inventory: want 24, got $got"

say "a shulker model runs the same loop twice (gap 3 subset, 0.2.30)"
# The chamber's base-drop slot still holds the ghast runs' nether_prediction;
# a run banks end_prediction, a different item that cannot merge there, so
# empty the slot first.
chat "hostilenetworks take $X $Y $Z 2"
ctl wait 4
has "$X" "$Y" "$Z" hostilenetworks:nether_prediction 0
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:shulker"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "shulker model set: $line"
grep -q "model hostilenetworks:shulker" <<<"$line" || fail "the shulker model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the shulker readout data is not 1254: $line"
# The 4x4 outputs are full after the ghast rows, and the shulker's two rows
# need two slots (shulker_shell x8, end_rod x4): free two. The inventory is
# cleared first so they land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
for item in minecraft:wet_sponge minecraft:prismarine_shard; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:wet_sponge"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken wet_sponge stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:prismarine_shard"] // 0' <<<"$inv")" = 24 ] \
    || fail "the taken prismarine_shard stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the shulker run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the shulker run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 512 ))" ] \
        || fail "the shulker run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # The base-drop slot was emptied above, so the runs' end_prediction is
    # all that is counted there.
    has "$X" "$Y" "$Z" hostilenetworks:end_prediction "$(( row + 1 ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putshulker$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the shulker prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating shulker row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:shulker_shell 8
has "$((X+2))" "$Y" "$Z" minecraft:end_rod 4
# Every earlier output still held is unchanged; the wet_sponge and
# prismarine_shard stacks freed above are the exception and sit in the
# inventory instead.
has "$((X+2))" "$Y" "$Z" minecraft:ghast_tear 16
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:magma_cream 32
has "$((X+2))" "$Y" "$Z" minecraft:blaze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:wet_sponge"] // 0' <<<"$inv")
[ "$got" = 32 ] || fail "the parked wet_sponge stack is not in the inventory: want 32, got $got"
got=$(jq -r '.counts["minecraft:prismarine_shard"] // 0' <<<"$inv")
[ "$got" = 24 ] || fail "the parked prismarine_shard stack is not in the inventory: want 24, got $got"

say "a wither_skeleton model runs the same loop three times (gap 3 subset, 0.2.31)"
# The base-drop slot still holds the shulker runs' end_prediction; a wither
# run banks nether_prediction, a different item that cannot merge there, so
# empty the slot first.
chat "hostilenetworks take $X $Y $Z 2"
ctl wait 4
has "$X" "$Y" "$Z" hostilenetworks:end_prediction 0
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:nether_prediction)
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:wither_skeleton"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "wither_skeleton model set: $line"
grep -q "model hostilenetworks:wither_skeleton" <<<"$line" || fail "the wither_skeleton model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the wither_skeleton readout data is not 1254: $line"
# The 4x4 outputs are full after the shulker rows, and the wither's three rows
# need three slots (bone x24, coal x32, wither_skeleton_skull x3): free three.
# None of them collides with an existing stack, so any three may be parked. The
# inventory is cleared first so they land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
for item in minecraft:salmon minecraft:pufferfish minecraft:tropical_fish; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:salmon"] // 0' <<<"$inv")" = 2 ] \
    || fail "the taken salmon stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:pufferfish"] // 0' <<<"$inv")" = 2 ] \
    || fail "the taken pufferfish stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:tropical_fish"] // 0' <<<"$inv")" = 2 ] \
    || fail "the taken tropical_fish stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1 2; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the wither_skeleton run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the wither_skeleton run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 768 ))" ] \
        || fail "the wither_skeleton run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # The base-drop slot was emptied above, so the runs' nether_prediction is
    # all that is counted there.
    has "$X" "$Y" "$Z" hostilenetworks:nether_prediction "$(( base_before + row + 1 ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putwither$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the wither_skeleton prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating wither_skeleton row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:coal 32
has "$((X+2))" "$Y" "$Z" minecraft:wither_skeleton_skull 3
# Every earlier output still held is unchanged; the salmon, pufferfish and
# tropical_fish stacks freed above are the exception and sit in the inventory.
has "$((X+2))" "$Y" "$Z" minecraft:shulker_shell 8
has "$((X+2))" "$Y" "$Z" minecraft:end_rod 4
has "$((X+2))" "$Y" "$Z" minecraft:ghast_tear 16
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:magma_cream 32
has "$((X+2))" "$Y" "$Z" minecraft:blaze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" minecraft:rabbit_hide 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:totem_of_undying 1
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:salmon"] // 0' <<<"$inv")
[ "$got" = 2 ] || fail "the parked salmon stack is not in the inventory: want 2, got $got"
got=$(jq -r '.counts["minecraft:pufferfish"] // 0' <<<"$inv")
[ "$got" = 2 ] || fail "the parked pufferfish stack is not in the inventory: want 2, got $got"
got=$(jq -r '.counts["minecraft:tropical_fish"] // 0' <<<"$inv")
[ "$got" = 2 ] || fail "the parked tropical_fish stack is not in the inventory: want 2, got $got"

say "a wither model runs the same loop twice (gap 3 subset, 0.2.32)"
# The base-drop slot still holds the wither_skeleton runs' nether_prediction; a
# wither run banks end_prediction, a different item that cannot merge there, so
# empty the slot first.
chat "hostilenetworks take $X $Y $Z 2"
ctl wait 4
has "$X" "$Y" "$Z" hostilenetworks:nether_prediction 0
# Two runs at 2560 FE/t need more than the chamber holds after the earlier
# models, so charge it back to its 2,000,000 cap.
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_before" = "2000000" ] || fail "the chamber is not at its cap: $line"
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:end_prediction)
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:wither"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "wither model set: $line"
grep -q "model hostilenetworks:wither" <<<"$line" || fail "the wither model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the wither readout data is not 1254: $line"
# The 4x4 outputs are full after the wither_skeleton rows and the wither's one
# row needs one slot: free one (the evoker's totem). The inventory is cleared
# first so the taken stack lands in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it).
command_ "clear @s"
ctl wait 4
slot=$(ctl container "$((X+2))" "$Y" "$Z" \
    | jq -r --arg i minecraft:totem_of_undying '.slots | to_entries[] | select(.value.item == $i) | .key')
[ -n "$slot" ] || fail "no totem_of_undying stack in the fabricator to free"
chat "hostilenetworks take $((X+2)) $Y $Z $slot"
ctl wait 4
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:totem_of_undying"] // 0' <<<"$inv")" = 1 ] \
    || fail "the taken totem stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the wither run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the wither run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 2560 ))" ] \
        || fail "the wither run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # The base-drop slot was emptied above, so the runs' end_prediction is all
    # that is counted there.
    has "$X" "$Y" "$Z" hostilenetworks:end_prediction "$(( base_before + row + 1 ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putwither$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the wither prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z 0"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating wither row $row: $fab_line"
    # Both predictions fabricate the same only row, so the stack grows by one.
    has "$((X+2))" "$Y" "$Z" minecraft:nether_star "$((row + 1))"
done
# Every earlier output still held is unchanged; the totem stack freed above is
# the exception and sits in the inventory.
has "$((X+2))" "$Y" "$Z" minecraft:bone 24
has "$((X+2))" "$Y" "$Z" minecraft:coal 32
has "$((X+2))" "$Y" "$Z" minecraft:wither_skeleton_skull 3
has "$((X+2))" "$Y" "$Z" minecraft:shulker_shell 8
has "$((X+2))" "$Y" "$Z" minecraft:end_rod 4
has "$((X+2))" "$Y" "$Z" minecraft:ghast_tear 16
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:magma_cream 32
has "$((X+2))" "$Y" "$Z" minecraft:blaze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" minecraft:rabbit_hide 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:totem_of_undying"] // 0' <<<"$inv")
[ "$got" = 1 ] || fail "the parked totem stack is not in the inventory: want 1, got $got"

say "an enderman model merges into the base slot and fabricates both rows (gap 3 subset, 0.2.33)"
# The base-drop slot still holds the wither runs' end_prediction x2 and an
# enderman run banks the same item, so it merges instead of being emptied: read
# it first and assert one more per run.
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:end_prediction)
[ "$base_before" = 2 ] || fail "the base-drop slot does not hold the wither runs' end_prediction x2: $base_before"
# Two runs at 512 FE/t need more than the chamber holds after the wither, so
# charge it back to its 2,000,000 cap.
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_before" = "2000000" ] || fail "the chamber is not at its cap: $line"
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:enderman"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "enderman model set: $line"
grep -q "model hostilenetworks:enderman" <<<"$line" || fail "the enderman model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the enderman readout data is not 1254: $line"
# The 4x4 outputs are full after the wither row, and the enderman's two rows
# need two slots (ender_pearl x16, end_crystal x1): free two. The inventory is
# cleared first so they land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
for item in minecraft:bone minecraft:coal; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:bone"] // 0' <<<"$inv")" = 24 ] \
    || fail "the taken bone stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:coal"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken coal stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the enderman run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the enderman run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 512 ))" ] \
        || fail "the enderman run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # The base-drop slot held the earlier runs' end_prediction and this run
    # banks the same item, so the stack merges: one more per run.
    has "$X" "$Y" "$Z" hostilenetworks:end_prediction "$(( base_before + row + 1 ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putenderman$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the enderman prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating enderman row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:ender_pearl 16
has "$((X+2))" "$Y" "$Z" minecraft:end_crystal 1
# Every earlier output still held is unchanged; the bone and coal stacks freed
# above are the exception and sit in the inventory.
has "$((X+2))" "$Y" "$Z" minecraft:wither_skeleton_skull 3
has "$((X+2))" "$Y" "$Z" minecraft:shulker_shell 8
has "$((X+2))" "$Y" "$Z" minecraft:end_rod 4
has "$((X+2))" "$Y" "$Z" minecraft:ghast_tear 16
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:magma_cream 32
has "$((X+2))" "$Y" "$Z" minecraft:blaze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" minecraft:rabbit_hide 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:bone"] // 0' <<<"$inv")
[ "$got" = 24 ] || fail "the parked bone stack is not in the inventory: want 24, got $got"
got=$(jq -r '.counts["minecraft:coal"] // 0' <<<"$inv")
[ "$got" = 32 ] || fail "the parked coal stack is not in the inventory: want 32, got $got"

say "an ender_dragon model merges into the base slot and fabricates both rows (gap 3 subset, 0.2.34)"
# The base-drop slot still holds the enderman runs' end_prediction x4 and an
# ender_dragon run banks the same item, so it merges instead of being emptied:
# read it first and assert one more per run.
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:end_prediction)
[ "$base_before" = 4 ] || fail "the base-drop slot does not hold the enderman runs' end_prediction x4: $base_before"
# Two runs at 4096 FE/t need 1,957,888 FE, more than the chamber holds after
# the enderman, so charge it back to its 2,000,000 cap (which still holds
# exactly two runs).
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_before" = "2000000" ] || fail "the chamber is not at its cap: $line"
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:ender_dragon"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "ender_dragon model set: $line"
grep -q "model hostilenetworks:ender_dragon" <<<"$line" || fail "the ender_dragon model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the ender_dragon readout data is not 1254: $line"
# The 4x4 outputs are full after the enderman rows, and the ender_dragon's two
# rows need two slots (dragon_breath x16, dragon_egg x1): free two. The inventory
# is cleared first so they land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
for item in minecraft:ender_pearl minecraft:end_crystal; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:ender_pearl"] // 0' <<<"$inv")" = 16 ] \
    || fail "the taken ender_pearl stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:end_crystal"] // 0' <<<"$inv")" = 1 ] \
    || fail "the taken end_crystal stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the ender_dragon run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the ender_dragon run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 4096 ))" ] \
        || fail "the ender_dragon run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # The base-drop slot held the earlier runs' end_prediction and this run
    # banks the same item, so the stack merges: one more per run.
    has "$X" "$Y" "$Z" hostilenetworks:end_prediction "$(( base_before + row + 1 ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putenderdragon$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the ender_dragon prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating ender_dragon row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:dragon_breath 16
has "$((X+2))" "$Y" "$Z" minecraft:dragon_egg 1
# Every earlier output still held is unchanged; the ender_pearl and end_crystal
# stacks freed above are the exception and sit in the inventory.
has "$((X+2))" "$Y" "$Z" minecraft:wither_skeleton_skull 3
has "$((X+2))" "$Y" "$Z" minecraft:shulker_shell 8
has "$((X+2))" "$Y" "$Z" minecraft:nether_star 2
has "$((X+2))" "$Y" "$Z" minecraft:end_rod 4
has "$((X+2))" "$Y" "$Z" minecraft:ghast_tear 16
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:magma_cream 32
has "$((X+2))" "$Y" "$Z" minecraft:blaze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" minecraft:rabbit_hide 32
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:ender_pearl"] // 0' <<<"$inv")
[ "$got" = 16 ] || fail "the parked ender_pearl stack is not in the inventory: want 16, got $got"
got=$(jq -r '.counts["minecraft:end_crystal"] // 0' <<<"$inv")
[ "$got" = 1 ] || fail "the parked end_crystal stack is not in the inventory: want 1, got $got"

say "a warden model merges into the base slot and fabricates both rows (gap 3 subset, 0.2.35)"
# The base-drop slot still holds the ender_dragon runs' end_prediction x6 and a
# warden run banks the same item, so it merges instead of being emptied: read it
# first and assert one more per run.
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:end_prediction)
[ "$base_before" = 6 ] || fail "the base-drop slot does not hold the ender_dragon runs' end_prediction x6: $base_before"
# Two runs at 2560 FE/t need 1,223,680 FE, more than the chamber holds after the
# ender_dragon, so charge it back to its 2,000,000 cap (which holds three runs).
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_before" = "2000000" ] || fail "the chamber is not at its cap: $line"
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:warden"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "warden model set: $line"
grep -q "model hostilenetworks:warden" <<<"$line" || fail "the warden model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the warden readout data is not 1254: $line"
# The 4x4 outputs are full after the ender_dragon rows, and the warden's two
# rows need two slots (echo_shard x2, sculk_catalyst x4): free two. The inventory
# is cleared first so they land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
for item in minecraft:porkchop minecraft:rabbit_hide; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:porkchop"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken porkchop stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:rabbit_hide"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken rabbit_hide stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the warden run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the warden run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 2560 ))" ] \
        || fail "the warden run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # The base-drop slot held the earlier runs' end_prediction and this run
    # banks the same item, so the stack merges: one more per run.
    has "$X" "$Y" "$Z" hostilenetworks:end_prediction "$(( base_before + row + 1 ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putwarden$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the warden prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating warden row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:echo_shard 2
has "$((X+2))" "$Y" "$Z" minecraft:sculk_catalyst 4
# Every earlier output still held is unchanged; the porkchop and rabbit_hide
# stacks freed above are the exception and sit in the inventory.
has "$((X+2))" "$Y" "$Z" minecraft:dragon_breath 16
has "$((X+2))" "$Y" "$Z" minecraft:dragon_egg 1
has "$((X+2))" "$Y" "$Z" minecraft:nether_star 2
has "$((X+2))" "$Y" "$Z" minecraft:wither_skeleton_skull 3
has "$((X+2))" "$Y" "$Z" minecraft:shulker_shell 8
has "$((X+2))" "$Y" "$Z" minecraft:ghast_tear 16
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:magma_cream 32
has "$((X+2))" "$Y" "$Z" minecraft:blaze_rod 16
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:ink_sac 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:porkchop"] // 0' <<<"$inv")
[ "$got" = 32 ] || fail "the parked porkchop stack is not in the inventory: want 32, got $got"
got=$(jq -r '.counts["minecraft:rabbit_hide"] // 0' <<<"$inv")
[ "$got" = 32 ] || fail "the parked rabbit_hide stack is not in the inventory: want 32, got $got"

say "a zombified_piglin model runs the same loop twice (gap 3 subset, 0.2.36)"
# The chamber's base-drop slot still holds the warden runs' end_prediction x8;
# a run banks nether_prediction, a different item that cannot merge there, so
# empty the slot first.
chat "hostilenetworks take $X $Y $Z 2"
ctl wait 4
has "$X" "$Y" "$Z" hostilenetworks:end_prediction 0
# Two runs at 256 FE/t need 122,368 FE; charge the chamber back to its
# 2,000,000 cap first.
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_before" = "2000000" ] || fail "the chamber is not at its cap: $line"
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:zombified_piglin"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "zombified_piglin model set: $line"
grep -q "model hostilenetworks:zombified_piglin" <<<"$line" || fail "the zombified_piglin model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the zombified_piglin readout data is not 1254: $line"
# The 4x4 outputs are full after the warden rows, and the zombified_piglin's
# two rows need two slots (rotten_flesh x64, gold_ingot x8): free two, neither
# of which collides with the new rows. The inventory is cleared first so the
# taken stacks land in the hotbar and the later
# `select hostilenetworks:prediction` can still reach the prediction (a full
# hotbar sends it to the main inventory, where select refuses it) - the
# mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
for item in minecraft:blaze_rod minecraft:ink_sac; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:blaze_rod"] // 0' <<<"$inv")" = 16 ] \
    || fail "the taken blaze_rod stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:ink_sac"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken ink_sac stack changed: $(jq -c '.counts' <<<"$inv")"
# The fabricator holds 14,400 FE after the warden rows - less than one
# fabrication (60 ticks x 256 = 15,360) - so charge it to its 1,000,000 cap.
chat "hostilenetworks energy $((X+2)) $Y $Z 1000000"
ctl wait 4
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the zombified_piglin run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the zombified_piglin run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 256 ))" ] \
        || fail "the zombified_piglin run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    # The base-drop slot was emptied above, so the runs' nether_prediction is
    # all that is counted there.
    has "$X" "$Y" "$Z" hostilenetworks:nether_prediction "$(( row + 1 ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    # Carry the prediction with the held-stack discipline the earlier phases
    # proved (select explicitly, Put message).
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "putzombified$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the zombified_piglin prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating zombified_piglin row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:gold_ingot 8
# Every earlier output still held is unchanged; the blaze_rod and ink_sac
# stacks parked above are the exception and sit in the inventory.
has "$((X+2))" "$Y" "$Z" minecraft:dragon_breath 16
has "$((X+2))" "$Y" "$Z" minecraft:dragon_egg 1
has "$((X+2))" "$Y" "$Z" minecraft:nether_star 2
has "$((X+2))" "$Y" "$Z" minecraft:wither_skeleton_skull 3
has "$((X+2))" "$Y" "$Z" minecraft:shulker_shell 8
has "$((X+2))" "$Y" "$Z" minecraft:ghast_tear 16
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:magma_cream 32
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:slime_block 3
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" minecraft:echo_shard 2
has "$((X+2))" "$Y" "$Z" minecraft:sculk_catalyst 4
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:blaze_rod"] // 0' <<<"$inv")
[ "$got" = 16 ] || fail "the parked blaze_rod stack is not in the inventory: want 16, got $got"
got=$(jq -r '.counts["minecraft:ink_sac"] // 0' <<<"$inv")
[ "$got" = 32 ] || fail "the parked ink_sac stack is not in the inventory: want 32, got $got"

say "a hoglin model runs the same loop twice (gap 3 subset, 0.2.37)"
# The base-drop slot holds the zombified_piglin runs' nether_prediction x2 and a
# hoglin run banks the same item, so it merges instead of being emptied: read it
# first and assert one more per run.
chat "hostilenetworks energy $X $Y $Z 2000000"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
energy_before=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
[ "$energy_before" = "2000000" ] || fail "the chamber is not at its cap: $line"
base_before=$(count_at "$X" "$Y" "$Z" hostilenetworks:nether_prediction)
[ "$base_before" = 2 ] \
    || fail "the base-drop slot is not the zombified_piglin runs' nether_prediction x2: $base_before"
chat "hostilenetworks modelset $X $Y $Z 0 1254 hostilenetworks:hoglin"
ctl wait 4
line=$(readout "$X" "$Y" "$Z")
echo "hoglin model set: $line"
grep -q "model hostilenetworks:hoglin" <<<"$line" || fail "the hoglin model did not land: $line"
grep -q "tier self_aware" <<<"$line" || fail "1254 data should be self aware: $line"
grep -q "data 1254" <<<"$line" || fail "the hoglin readout data is not 1254: $line"
# The 4x4 outputs are full after the zombified_piglin rows, and the hoglin's
# two rows need two slots (porkchop x32, leather x16): free two old stacks that
# collide with neither. The inventory is cleared first so the taken stacks land
# in the hotbar and the later `select hostilenetworks:prediction` can still
# reach the prediction (a full hotbar sends it to the main inventory, where
# select refuses it) - the mooshroom phase's measured trap.
command_ "clear @s"
ctl wait 4
for item in minecraft:magma_cream minecraft:slime_block; do
    slot=$(ctl container "$((X+2))" "$Y" "$Z" \
        | jq -r --arg i "$item" '.slots | to_entries[] | select(.value.item == $i) | .key')
    [ -n "$slot" ] || fail "no $item stack in the fabricator to free"
    chat "hostilenetworks take $((X+2)) $Y $Z $slot"
    ctl wait 4
done
inv=$(ctl inventory)
[ "$(jq -r '.counts["minecraft:magma_cream"] // 0' <<<"$inv")" = 32 ] \
    || fail "the taken magma_cream stack changed: $(jq -c '.counts' <<<"$inv")"
[ "$(jq -r '.counts["minecraft:slime_block"] // 0' <<<"$inv")" = 3 ] \
    || fail "the taken slime_block stack changed: $(jq -c '.counts' <<<"$inv")"
for row in 0 1; do
    ctl container "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 1 >/dev/null
    ctl wait 280
    line=$(readout "$X" "$Y" "$Z")
    echo "after the hoglin run $row: $line"
    [ "$(field "$line" runtime)" = "0" ] || fail "the hoglin run $row did not finish: $line"
    energy_after=$(sed -n 's/.*Chamber: \([0-9]*\) FE.*/\1/p' <<<"$line")
    [ "$energy_after" = "$(( energy_before - 239 * 256 ))" ] \
        || fail "the hoglin run $row spent the wrong energy: before $energy_before, after $energy_after"
    energy_before=$energy_after
    has "$X" "$Y" "$Z" hostilenetworks:nether_prediction "$(( base_before + row + 1 ))"
    has "$X" "$Y" "$Z" hostilenetworks:prediction 1
    has "$X" "$Y" "$Z" hostilenetworks:prediction_matrix 0
    chat "hostilenetworks take $X $Y $Z 3"
    ctl wait 4
    ctl select hostilenetworks:prediction >/dev/null || true
    ctl wait 4
    chat "hostilenetworks put $((X+2)) $Y $Z 0"
    ctl wait 4
    put_line=$(ctl messages 4 | jq -r '.chat[]' | grep -m1 'Put .* in slot 0' || true)
    echo "puthoglin$row: $put_line"
    grep -q 'Put hostilenetworks:prediction' <<<"$put_line" \
        || fail "the held stack put was not the hoglin prediction $row: $put_line"
    has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 1
    chat "hostilenetworks fab $((X+2)) $Y $Z $row"
    ctl wait 4
    ctl wait 80
    fab_line=$(readout "$((X+2))" "$Y" "$Z")
    echo "after fabricating hoglin row $row: $fab_line"
done
has "$((X+2))" "$Y" "$Z" minecraft:porkchop 32
has "$((X+2))" "$Y" "$Z" minecraft:leather 16
# Every earlier output still held is unchanged; the magma_cream and slime_block
# stacks parked above are the exception and sit in the inventory.
has "$((X+2))" "$Y" "$Z" minecraft:rotten_flesh 64
has "$((X+2))" "$Y" "$Z" minecraft:gold_ingot 8
has "$((X+2))" "$Y" "$Z" minecraft:dragon_breath 16
has "$((X+2))" "$Y" "$Z" minecraft:dragon_egg 1
has "$((X+2))" "$Y" "$Z" minecraft:wither_skeleton_skull 3
has "$((X+2))" "$Y" "$Z" minecraft:prismarine_crystals 8
has "$((X+2))" "$Y" "$Z" minecraft:echo_shard 2
has "$((X+2))" "$Y" "$Z" minecraft:rabbit 32
has "$((X+2))" "$Y" "$Z" minecraft:ghast_tear 16
has "$((X+2))" "$Y" "$Z" minecraft:gunpowder 32
has "$((X+2))" "$Y" "$Z" minecraft:sculk_catalyst 4
has "$((X+2))" "$Y" "$Z" minecraft:shulker_shell 8
has "$((X+2))" "$Y" "$Z" minecraft:nether_star 2
has "$((X+2))" "$Y" "$Z" minecraft:end_rod 4
has "$((X+2))" "$Y" "$Z" hostilenetworks:prediction 0
inv=$(ctl inventory)
got=$(jq -r '.counts["minecraft:magma_cream"] // 0' <<<"$inv")
[ "$got" = 32 ] || fail "the parked magma_cream stack is not in the inventory: want 32, got $got"
got=$(jq -r '.counts["minecraft:slime_block"] // 0' <<<"$inv")
[ "$got" = 3 ] || fail "the parked slime_block stack is not in the inventory: want 3, got $got"

say "every carried recipe crafts in a real crafting table"
CTX=$((X-3))
CTZ=$Z
command_ "setblock $CTX 101 $CTZ minecraft:crafting_table"
ctl tp "$((CTX)).5" 101 "$((CTZ+2)).5" >/dev/null
ctl wait 10
python3 "$PORT/tools/craft_check.py" "$SOCK" "$CTL" "$CTX" 101 "$CTZ" \
    || fail "a carried recipe did not craft (see craft_check.py's line)"
command_ "setblock $CTX 101 $CTZ minecraft:air"

say "every carried item exists and is readable; an unknown id is refused"
for item in hostilenetworks:sim_chamber hostilenetworks:loot_fabricator \
            hostilenetworks:data_model hostilenetworks:blank_data_model \
            hostilenetworks:prediction hostilenetworks:overworld_prediction \
            hostilenetworks:nether_prediction hostilenetworks:end_prediction \
            hostilenetworks:prediction_matrix; do
    ctl give "$item" 1 >/dev/null
    ctl wait 4
    got=$(ctl inventory | jq -r --arg i "$item" '.counts[$i] // 0')
    [ "$got" -ge 1 ] || fail "give $item did not reach the inventory: $(ctl inventory | jq -c '.counts')"
    echo "  $item x1: ok"
done
# The generalized predictions are ordinary items (no model component): give two
# nether_prediction and read back exactly two.
command_ "clear @s"
ctl give hostilenetworks:nether_prediction 2 >/dev/null
ctl wait 4
got=$(ctl inventory | jq -r '.counts["hostilenetworks:nether_prediction"] // 0')
[ "$got" = 2 ] || fail "give nether_prediction 2 read back $got: $(ctl inventory | jq -c '.counts')"
echo "  hostilenetworks:nether_prediction x2: ok"
ctl give hostilenetworks:not_a_real_item 1 >/dev/null 2>&1 || true
ctl wait 4
got=$(ctl inventory | jq -r '.counts["hostilenetworks:not_a_real_item"] // 0')
[ "$got" = 0 ] || fail "an unknown item id was accepted into the inventory"
echo "  hostilenetworks:not_a_real_item: refused"

say "the carried loot tables drop the machine when it is mined (survival)"
LX=$((X-5))
LZ=$Z
command_ "gamemode survival @s"
ctl wait 4
command_ "clear @s"
ctl give minecraft:diamond_pickaxe 1 >/dev/null
ctl wait 4
ctl select minecraft:diamond_pickaxe >/dev/null || fail "the pickaxe is not in the hotbar"
command_ "setblock $LX 101 $LZ hostilenetworks:sim_chamber"
command_ "setblock $((LX+1)) 101 $LZ hostilenetworks:loot_fabricator"
ctl tp "$((LX)).5" 101 "$((LZ+2)).5" >/dev/null
ctl wait 10
for block in "hostilenetworks:sim_chamber $LX" "hostilenetworks:loot_fabricator $((LX+1))"; do
    set -- $block
    id=$1
    bx=$2
    before=$(ctl inventory | jq -r --arg i "$id" '.counts[$i] // 0')
    ctl break "$bx" 101 "$LZ" --timeout 30 >/dev/null || fail "a $id did not break"
    ctl wait 10
    ctl tp "$((bx)).5" 101 "$LZ" >/dev/null
    ctl wait 20
    after=$(ctl inventory | jq -r --arg i "$id" '.counts[$i] // 0')
    [ "$after" = "$((before + 1))" ] \
        || fail "$id's loot table dropped nothing: $before -> $after"
    echo "  $id: $before -> $after"
done
# The differential for the same break path on vanilla data: a stone block drops cobblestone.
command_ "setblock $LX 101 $LZ minecraft:stone"
before=$(ctl inventory | jq -r '.counts["minecraft:cobblestone"] // 0')
ctl break "$LX" 101 "$LZ" --timeout 30 >/dev/null || fail "the stone block did not break"
ctl wait 10
ctl tp "$((LX)).5" 101 "$LZ" >/dev/null
ctl wait 20
after=$(ctl inventory | jq -r '.counts["minecraft:cobblestone"] // 0')
[ "$after" = "$((before + 1))" ] \
    || fail "the vanilla stone differential dropped nothing: $before -> $after"
echo "  minecraft:stone -> cobblestone: $before -> $after"

if [ -n "$CONTROL_GAME" ]; then
    # The differential: the same world in a game built WITHOUT this package. The machine id and
    # the command are unknown there, so everything above is the package's own behaviour.
    say "differential: a game built without the package has no machine and no command"
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    "$CTL" --socket "$SOCK" launch \
        --game "$CONTROL_GAME" --world "$WORLD" --seed 20261105 --creative --offscreen --wait \
        --game-dir "$SCRATCH/control" --resources "$RES"
    ctl wait-ready 180
    ctl command "setblock $X $Y $Z hostilenetworks:sim_chamber" >/dev/null 2>&1 || true
    block=$(ctl block "$X" "$Y" "$Z" | jq -r '.block // "unknown"')
    echo "  control block: $block"
    [ "$block" != "hostilenetworks:sim_chamber" ] || fail "the control game knew the machine id"
    ctl chat "/hostilenetworks info $X $Y $Z" >/dev/null 2>&1 || true
    ctl wait 4 >/dev/null
    if ctl messages 8 | jq -r '.chat[]' | grep -q '^Simulation Chamber:'; then
        fail "the control game answered the mod command"
    fi
    ctl quit >/dev/null 2>&1 || true
fi

echo "PASS: the chamber ran a zombie simulation with FE (no model / no energy controls held), produced a base drop and a typed prediction, the fabricator turned that prediction into iron ingot x8 through its own palette click, a training run upgraded the model to 21 data with no loot and a self-aware model was refused (cannot_train), a skeleton model ran the same loop and its prediction fabricated bone x24 (arrow and skeleton_skull rows untouched), a creeper model ran the same loop and its prediction fabricated gunpowder x32 (creeper_head row untouched, zombie and skeleton outputs unchanged), a spider model ran the same loop and its prediction fabricated string x32 (spider_eye and cobweb rows untouched, zombie, skeleton and creeper outputs unchanged), a drowned model ran the same loop twice (FE -239x128 each run) and its predictions fabricated rotten_flesh x64 (row 0) and copper_ingot x8 (row 1, rotten_flesh still x64, zombie, skeleton, creeper and spider outputs unchanged), a phantom model ran the same loop (FE -239x128) and its prediction fabricated phantom_membrane x8 (row 0, zombie, skeleton, creeper, spider and drowned outputs unchanged), a slime model ran the same loop twice (FE -239x128 each run) and its predictions fabricated slime_ball x32 (row 0) and slime_block x3 (row 1, slime_ball still x32, zombie, skeleton, creeper, spider, drowned and phantom outputs unchanged), a cow model ran the same loop twice (FE -239x64 each run) and its predictions fabricated beef x32 (row 0) and leather x24 (row 1, beef still x32, zombie, skeleton, creeper, spider, drowned, phantom and slime outputs unchanged), a squid model ran the same loop (FE -239x32) and its prediction fabricated ink_sac x32 (row 0, zombie, skeleton, creeper, spider, drowned, phantom, slime and cow outputs unchanged), a pig model ran the same loop (FE -239x64) and its prediction fabricated porkchop x32 (row 0, zombie, skeleton, creeper, spider, drowned, phantom, slime, cow and squid outputs unchanged), a breeze model ran the same loop (FE -239x256) and its prediction fabricated breeze_rod x16 (row 0, zombie, skeleton, creeper, spider, drowned, phantom, slime, cow, squid and pig outputs unchanged), a chicken model ran the same loop twice (FE -239x64 each run) and its predictions fabricated chicken x32 (row 0) and feather x24 (row 1, chicken still x32, every earlier output unchanged), a cod model ran the same loop twice (FE -239x32 each run) and its predictions fabricated cod x32 (row 0) and bone_meal x2 (row 1, cod still x32, every earlier output unchanged), a witch model ran the same loop twice (FE -239x256 each run) and its predictions fabricated redstone x16 (row 0) and glass_bottle x16 (row 5, redstone still x16, every earlier output unchanged), a glow_squid model ran the same loop (FE -239x32) and its prediction fabricated glow_ink_sac x32 (row 0, redstone and glass_bottle moved to the inventory first, every earlier output unchanged), a mooshroom model ran the same loop four times (FE -239x64 each run) and its predictions fabricated beef x32 (row 0), leather x24 (row 1), red_mushroom x16 (row 2) and brown_mushroom x16 (row 3, every earlier output unchanged, the cow's beef/leather and the iron ingot parked in the inventory first), a snow_golem model ran the same loop (FE -239x64) and its prediction fabricated snowball x32 (row 0, brown_mushroom moved to the inventory first, every earlier output unchanged), an iron_golem model ran the same loop twice (FE -239x1024 each run) and its predictions fabricated iron_ingot x32 (row 0) and poppy x24 (row 1, every earlier output unchanged, the snowball stacks parked in the inventory first), an evoker model ran the same loop twice (FE -239x1024 each run) and its predictions fabricated totem_of_undying x2 (row 0) and emerald x16 (row 1, every earlier output unchanged, the iron_ingot, poppy and breeze_rod stacks parked in the inventory first), a vindicator model ran the same loop twice (FE -239x512 each run) and its predictions fabricated emerald x8 (row 0) and iron_axe x1 (row 1, every earlier output unchanged, the totem and emerald stacks parked in the inventory first), a polar_bear model ran the same loop twice (FE -239x64 each run) and its predictions fabricated cod x32 (row 0) and salmon x8 (row 1, every earlier output unchanged, the emerald and iron_axe stacks parked in the inventory first), a guardian model ran the same loop twice (FE -239x256 each run) and its predictions fabricated cod x24 (row 0) and prismarine_crystals x16 (row 1, every earlier output unchanged, the polar_bear cod and salmon stacks parked in the inventory first), an elder_guardian model ran the same loop seven times (FE -239x1024 each run) and its predictions fabricated cod x16 (row 0), salmon x2 (row 1), pufferfish x2 (row 2), tropical_fish x2 (row 3), prismarine_crystals x8 (row 4), prismarine_shard x24 (row 5) and wet_sponge x32 (row 6, every earlier output unchanged, seven stacks including the guardian cod and prismarine_crystals parked in the inventory first), a rabbit model ran the same loop three times (FE -239x64 each run) and its predictions fabricated rabbit_hide x32 (row 0), rabbit x32 (row 1) and rabbit_foot x8 (row 2, every earlier output unchanged, three stacks parked in the inventory first), a blaze model ran the same loop (FE -239x256) banking the carried nether_prediction as its base drop after one inference and its prediction fabricated blaze_rod x16 (row 0, its only row), a magma_cube model ran the same loop (FE -239x256) banking a second nether_prediction and its prediction fabricated magma_cream x32 (row 0, its only row, the blaze_rod and every earlier output unchanged), a ghast model ran the same loop twice (FE -239x256 each run) banking a third and fourth nether_prediction and its predictions fabricated ghast_tear x16 (row 0) and gunpowder x32 (row 1, magma_cream and every earlier output unchanged), a shulker model ran the same loop twice (FE -239x512 each run) banking end_prediction and its predictions fabricated shulker_shell x8 (row 0) and end_rod x4 (row 1, ghast_tear, gunpowder and every earlier output unchanged), a wither_skeleton model ran the same loop three times (FE -239x768 each run) banking nether_prediction and its predictions fabricated bone x24 (row 0), coal x32 (row 1) and wither_skeleton_skull x3 (row 2, shulker_shell, end_rod and every earlier output unchanged), a wither model ran the same loop twice (FE -239x2560 each run, the chamber recharged to its cap first) banking end_prediction and its predictions fabricated nether_star x1 each (row 0, its only row, the wither_skeleton rows and every earlier output unchanged, the totem stack parked in the inventory first), an enderman model ran the same loop twice (FE -239x512 each run, the chamber recharged to its cap first) merging its end_prediction into the base-drop slot that already held the wither runs' x2 (asserted base_before + row + 1) and its predictions fabricated ender_pearl x16 (row 0) and end_crystal x1 (row 1, the wither rows and every earlier output unchanged, the bone and coal stacks parked in the inventory first), an ender_dragon model ran the same loop twice (FE -239x4096 each run, the chamber recharged to its cap first) merging its end_prediction into the base-drop slot that already held the enderman runs' x4 (asserted base_before + row + 1) and its predictions fabricated dragon_breath x16 (row 0) and dragon_egg x1 (row 1, the enderman rows and every earlier output unchanged, the ender_pearl and end_crystal stacks parked in the inventory first), a warden model ran the same loop twice (FE -239x2560 each run, the chamber recharged to its cap first) merging its end_prediction into the base-drop slot that already held the ender_dragon runs' x6 (asserted base_before + row + 1) and its predictions fabricated echo_shard x2 (row 0) and sculk_catalyst x4 (row 1, the ender_dragon rows and every earlier output unchanged, the porkchop and rabbit_hide stacks parked in the inventory first), a zombified_piglin model ran the same loop twice (FE -239x256 each run, the chamber recharged to its cap first) emptying the base-drop slot first (the warden runs' end_prediction cannot merge with its nether_prediction) and its predictions fabricated rotten_flesh x64 (row 0) and gold_ingot x8 (row 1, the warden rows and every earlier output unchanged, the blaze_rod and ink_sac stacks parked in the inventory first), a hoglin model ran the same loop twice (FE -239x256 each run, the chamber recharged to its cap first) merging its nether_prediction into the base-drop slot that already held the zombified_piglin runs' x2 (asserted base_before + row + 1) and its predictions fabricated porkchop x32 (row 0) and leather x16 (row 1, the zombified_piglin rows and every earlier output unchanged, the magma_cream and slime_block stacks parked in the inventory first), every carried recipe crafted and consumed its ingredients, every carried item was given and read back with an unknown id refused, and both loot tables dropped their machine to a survival pickaxe (no-selection, wrong-item, no-energy and comparator-alone controls held); a plain barrel is not a machine"
