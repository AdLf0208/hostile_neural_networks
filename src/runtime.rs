// Pure logic for the Hostile Neural Networks slice: model tiers, the
// Simulation Chamber's run and the Loot Fabricator's production.
//
// This file is both the standalone Cargo library and the injected
// `crate::game::hostilenetworks` module; no generated copy exists. Everything
// here is free of game state, so the behaviour is unit-tested without a
// running world; `support.rs` maps it onto block entities and items.
//
// Behaviour read from Hostile Neural Networks 1.21.1-6.5.1 (MIT) for the
// rewrite; the values are its data files (`model_tiers/*.json`) and its
// `SimChamberTileEntity`/`LootFabTileEntity`.

/// How far from a machine a player without operator rights may still read its contents: the
/// vanilla block-interaction reach (4.5 blocks) plus a block of slack, from the player's position
/// to the block's centre. `/hostilenetworks info` prints slot item ids and counts, so a remote
/// read has to be an operator's.
pub const READ_REACH: f64 = 6.0;

/// Whether a command source may read the machine at `pos`.
///
/// `operator` is the source's permission level reaching 2; a player below it may read only a
/// machine within [`READ_REACH`], and a non-player source without it reads nothing.
#[must_use]
pub fn may_read(operator: bool, player: Option<[f64; 3]>, pos: [i32; 3]) -> bool {
    if operator {
        return true;
    }
    player.is_some_and(|player| {
        let centre = [
            f64::from(pos[0]) + 0.5,
            f64::from(pos[1]) + 0.5,
            f64::from(pos[2]) + 0.5,
        ];
        let distance_squared: f64 = (0..3)
            .map(|axis| (player[axis] - centre[axis]).powi(2))
            .sum();
        distance_squared <= READ_REACH * READ_REACH
    })
}

/// Whether a slot command may run on a machine with `slots` slots: a recipient has to exist
/// before a stack is cleared, and the slot has to be one of the machine's own.
#[must_use]
pub fn take_allowed(recipient: bool, slot: i32, slots: usize) -> bool {
    recipient && usize::try_from(slot).is_ok_and(|slot| slot < slots)
}

/// What a simulation run produces or consumes (`ItemCount` as the port needs it).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ItemCount {
    pub id: &'static str,
    pub count: u32,
}

impl ItemCount {
    /// The stack this item makes.
    #[must_use]
    pub const fn new(id: &'static str, count: u32) -> Self {
        Self { id, count }
    }
}

/// A model tier's data, from `data/hostilenetworks/model_tiers/*.json`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Tier {
    Faulty,
    Basic,
    Advanced,
    Superior,
    SelfAware,
}

impl Tier {
    /// Every tier, lowest first, as `ModelTierRegistry::sorted`.
    pub const VALUES: [Tier; 5] = [
        Tier::Faulty,
        Tier::Basic,
        Tier::Advanced,
        Tier::Superior,
        Tier::SelfAware,
    ];

    /// `required_data`: the data a model needs to be of this tier.
    #[must_use]
    pub const fn required_data(self) -> i32 {
        match self {
            Tier::Faulty => 0,
            Tier::Basic => 6,
            Tier::Advanced => 54,
            Tier::Superior => 354,
            Tier::SelfAware => 1254,
        }
    }

    /// `accuracy`: the guaranteed predictions per run at this tier.
    #[must_use]
    pub const fn accuracy(self) -> f32 {
        match self {
            Tier::Faulty => 0.0,
            Tier::Basic => 0.05,
            Tier::Advanced => 0.22,
            Tier::Superior => 0.65,
            Tier::SelfAware => 1.0,
        }
    }

    /// `can_sim`: only a faulty model cannot be simulated.
    #[must_use]
    pub const fn can_sim(self) -> bool {
        !matches!(self, Tier::Faulty)
    }

    /// The `hostilenetworks.tier.*` key's path.
    #[must_use]
    pub const fn name(self) -> &'static str {
        match self {
            Tier::Faulty => "faulty",
            Tier::Basic => "basic",
            Tier::Advanced => "advanced",
            Tier::Superior => "superior",
            Tier::SelfAware => "self_aware",
        }
    }

    /// `ModelTier.isMax`: the top tier has no next one, and a model that reaches it can no
    /// longer be trained (`SimChamberTileEntity.canUpgrade`).
    #[must_use]
    pub const fn is_max(self) -> bool {
        matches!(self, Tier::SelfAware)
    }

    /// The next tier, or this one at the top (`ModelTierRegistry::next`).
    #[must_use]
    pub fn next(self) -> Tier {
        let index = Self::VALUES
            .iter()
            .position(|tier| *tier == self)
            .unwrap_or(0);
        Self::VALUES.get(index + 1).copied().unwrap_or(self)
    }
}

/// `ModelTierRegistry.getByData`: the highest tier whose requirement `data`
/// reaches. The lowest tier requires zero, so every count has a tier.
#[must_use]
pub fn tier_for(data: i32) -> Tier {
    let data = data.max(0);
    Tier::VALUES
        .iter()
        .rev()
        .copied()
        .find(|tier| data >= tier.required_data())
        .unwrap_or(Tier::Faulty)
}

/// `DataModelInstance.getAccuracy` with continuous accuracy on: the tier's
/// accuracy, plus the next tier's lead in proportion to the progress towards
/// it. The top tier has no next one.
#[must_use]
pub fn accuracy_at(data: i32) -> f32 {
    let tier = tier_for(data);
    let next = tier.next();
    if next == tier {
        return tier.accuracy();
    }
    let span = next.required_data() - tier.required_data();
    let done = (data - tier.required_data()).clamp(0, span);
    let lead = next.accuracy() - tier.accuracy();
    tier.accuracy() + lead * (span - (span - done)) as f32 / span as f32
}

/// `DataModelInstance.rollPredictions` with `sample` as the random float:
/// each whole 100 % is a guaranteed prediction, the fraction is a chance of
/// one more.
#[must_use]
pub fn roll_predictions(accuracy: f32, sample: f32) -> i32 {
    if accuracy <= 0.0 {
        return 0;
    }
    let guaranteed = accuracy.floor();
    let fraction = accuracy - guaranteed;
    let extra = if sample < fraction { 1 } else { 0 };
    guaranteed as i32 + extra
}

/// The chamber's operating mode (`SimChamberTileEntity.SimMode`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mode {
    /// Produces loot; runs 25 % faster than training.
    Inference,
    /// Upgrades the model's data; costs 20 % more per tick.
    Training,
}

impl Mode {
    /// `SimMode.BASE_RUNTIME` is 300 ticks at 100 % speed.
    pub const BASE_RUNTIME: i32 = 300;

    /// The length of one run in this mode: `BASE_RUNTIME / speed`. Inference
    /// runs at 125 %, so 300 * 4 / 5 = 240 ticks.
    #[must_use]
    pub const fn runtime(self) -> i32 {
        match self {
            Mode::Inference => Self::BASE_RUNTIME * 4 / 5,
            Mode::Training => Self::BASE_RUNTIME,
        }
    }

    /// `SimMode.adjustCost`: the mode's multiplier on a model's `sim_cost`.
    #[must_use]
    pub fn cost(self, base: i32) -> i32 {
        match self {
            Mode::Inference => base,
            // Mth.ceil(base * 1.2)
            Mode::Training => (f64::from(base) * 1.2).ceil() as i32,
        }
    }

    /// The mode switched to by a click, as `SimMode.next`.
    #[must_use]
    pub const fn next(self) -> Mode {
        match self {
            Mode::Inference => Mode::Training,
            Mode::Training => Mode::Inference,
        }
    }

    /// The `hostilenetworks.gui.mode.*` key's path.
    #[must_use]
    pub const fn name(self) -> &'static str {
        match self {
            Mode::Inference => "inference",
            Mode::Training => "training",
        }
    }
}

/// `SimChamberTileEntity.FailureState`, for the states this slice can show.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FailState {
    None,
    Output,
    Energy,
    Input,
    Model,
    Faulty,
    EnergyMidCycle,
    Redstone,
    /// Training mode was asked for a model whose tier is already the top one
    /// (`FailureState.CANNOT_TRAIN`).
    CannotTrain,
}

impl FailState {
    /// The `hostilenetworks.fail.*` key's path.
    #[must_use]
    pub const fn name(self) -> &'static str {
        match self {
            FailState::None => "none",
            FailState::Output => "output",
            FailState::Energy => "energy",
            FailState::Input => "input",
            FailState::Model => "model",
            FailState::Faulty => "faulty",
            FailState::EnergyMidCycle => "energy_mid_cycle",
            FailState::Redstone => "redstone",
            FailState::CannotTrain => "cannot_train",
        }
    }
}

/// One data model's data (`data/hostilenetworks/data_models/*.json`), as the
/// port carries it: models are a built-in table here, since Horizon has no
/// data-pack registry for them yet.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Model {
    /// The registry id a model item names (`hostilenetworks:zombie`).
    pub id: &'static str,
    /// The English display name (`EntityType.getDescription`).
    pub name: &'static str,
    /// FE per tick while a simulation runs.
    pub sim_cost: i32,
    /// The item one simulation consumes.
    pub input: &'static str,
    /// The model's base drop: one per completed run.
    pub base_drop: ItemCount,
    /// The Loot Fabricator's table, in the order its screen lists it.
    pub fab_drops: &'static [(&'static str, u32)],
}

/// `minecraft:zombie` (slice 1's one model). `reliquary:zombie_heart` is
/// `optional` upstream and is left out: the mod is not ported.
pub const ZOMBIE: Model = Model {
    id: "hostilenetworks:zombie",
    name: "Zombie",
    sim_cost: 128,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[
        ("minecraft:rotten_flesh", 64),
        ("minecraft:iron_ingot", 8),
        ("minecraft:carrot", 16),
        ("minecraft:potato", 16),
    ],
};

/// `minecraft:skeleton` (gap 3 subset, 0.2.4). `reliquary:rib_bone` is
/// `optional` upstream and is left out, as with the zombie.
pub const SKELETON: Model = Model {
    id: "hostilenetworks:skeleton",
    name: "Skeleton",
    sim_cost: 128,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[
        ("minecraft:arrow", 32),
        ("minecraft:bone", 24),
        ("minecraft:skeleton_skull", 4),
    ],
};

/// `minecraft:creeper` (gap 3 subset, 0.2.5). `reliquary:catalyzing_gland`
/// is `optional` upstream and is left out, as with the zombie and skeleton.
pub const CREEPER: Model = Model {
    id: "hostilenetworks:creeper",
    name: "Creeper",
    sim_cost: 128,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:gunpowder", 32), ("minecraft:creeper_head", 4)],
};

/// `minecraft:spider` (gap 3 subset, 0.2.6). `silentgear:fine_silk` and
/// `reliquary:chelicerae` are `optional` upstream and are left out, as with
/// the zombie and skeleton.
pub const SPIDER: Model = Model {
    id: "hostilenetworks:spider",
    name: "Spider",
    sim_cost: 128,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[
        ("minecraft:string", 32),
        ("minecraft:spider_eye", 16),
        ("minecraft:cobweb", 4),
    ],
};

/// `minecraft:drowned` (gap 3 subset, 0.2.7). No optional rows upstream.
pub const DROWNED: Model = Model {
    id: "hostilenetworks:drowned",
    name: "Drowned",
    sim_cost: 128,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[
        ("minecraft:rotten_flesh", 64),
        ("minecraft:copper_ingot", 8),
    ],
};

/// `minecraft:phantom` (gap 3 subset, 0.2.8). No optional rows upstream.
pub const PHANTOM: Model = Model {
    id: "hostilenetworks:phantom",
    name: "Phantom",
    sim_cost: 128,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:phantom_membrane", 8)],
};

/// `minecraft:slime` (gap 3 subset, 0.2.9). `reliquary:slime_pearl` is
/// `optional` upstream and is left out, as with the zombie; the tconstruct
/// and twilightforest variant entity ids are not carried (attunement stays
/// blocked, so only the main `minecraft:slime` row is modelled).
pub const SLIME: Model = Model {
    id: "hostilenetworks:slime",
    name: "Slime",
    sim_cost: 128,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:slime_ball", 32), ("minecraft:slime_block", 3)],
};

/// `minecraft:cow` (gap 3 subset, 0.2.10). `hexerei:animal_fat` is
/// `optional` upstream and is left out, as with the zombie.
pub const COW: Model = Model {
    id: "hostilenetworks:cow",
    name: "Cow",
    sim_cost: 64,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:beef", 32), ("minecraft:leather", 24)],
};

/// `minecraft:squid` (gap 3 subset, 0.2.11). `croptopia:calamari` and
/// `reliquary:squid_beak` are `optional` upstream and are left out, as
/// with the zombie; ink_sac is the only non-optional row.
pub const SQUID: Model = Model {
    id: "hostilenetworks:squid",
    name: "Squid",
    sim_cost: 32,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:ink_sac", 32)],
};

/// `minecraft:pig` (gap 3 subset, 0.2.12). `hexerei:animal_fat` is
/// `optional` upstream and is left out, as with the cow; the
/// twilightforest and naturalist boar variant ids are not carried
/// (attunement stays blocked, so only the main `minecraft:pig` row is
/// modelled).
pub const PIG: Model = Model {
    id: "hostilenetworks:pig",
    name: "Pig",
    sim_cost: 64,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:porkchop", 32)],
};

/// `minecraft:breeze` (gap 3 subset, 0.2.13). No optional rows upstream.
pub const BREEZE: Model = Model {
    id: "hostilenetworks:breeze",
    name: "Breeze",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:breeze_rod", 16)],
};

/// `minecraft:chicken` (gap 3 subset, 0.2.14). No optional rows upstream;
/// the twilightforest penguin variant id is not carried (attunement stays
/// blocked, so only the main `minecraft:chicken` row is modelled).
pub const CHICKEN: Model = Model {
    id: "hostilenetworks:chicken",
    name: "Chicken",
    sim_cost: 64,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:chicken", 32), ("minecraft:feather", 24)],
};

/// `minecraft:cod` (gap 3 subset, 0.2.15). `croptopia:roe` is `optional`
/// upstream and is left out, as with the zombie; no variants are carried.
pub const COD: Model = Model {
    id: "hostilenetworks:cod",
    name: "Cod",
    sim_cost: 32,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:cod", 32), ("minecraft:bone_meal", 2)],
};

/// `minecraft:witch` (gap 3 subset, 0.2.16). `reliquary:witch_hat` is
/// `optional` upstream and is left out, as with the zombie; `variants` is
/// empty upstream, so the main row is the whole model.
pub const WITCH: Model = Model {
    id: "hostilenetworks:witch",
    name: "Witch",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[
        ("minecraft:redstone", 16),
        ("minecraft:glowstone_dust", 16),
        ("minecraft:sugar", 32),
        ("minecraft:stick", 32),
        ("minecraft:spider_eye", 16),
        ("minecraft:glass_bottle", 16),
    ],
};

/// `minecraft:glow_squid` (gap 3 subset, 0.2.17). `croptopia:glowing_calamari`
/// is `optional` upstream and is left out, as with the squid; glow_ink_sac
/// is the only non-optional row.
pub const GLOW_SQUID: Model = Model {
    id: "hostilenetworks:glow_squid",
    name: "Glow Squid",
    sim_cost: 32,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:glow_ink_sac", 32)],
};

/// `minecraft:mooshroom` (gap 3 subset, 0.2.18). No optional rows upstream and
/// `variants` is empty, so the four non-optional fabricator rows are the whole
/// model.
pub const MOOSHROOM: Model = Model {
    id: "hostilenetworks:mooshroom",
    name: "Mooshroom",
    sim_cost: 64,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[
        ("minecraft:beef", 32),
        ("minecraft:leather", 24),
        ("minecraft:red_mushroom", 16),
        ("minecraft:brown_mushroom", 16),
    ],
};

/// `minecraft:snow_golem` (gap 3 subset, 0.2.19). `reliquary:frozen_core` is
/// `optional` upstream and is left out, as with the zombie; snowball is the
/// only non-optional row and `variants` is empty, so the main row is the
/// whole model.
pub const SNOW_GOLEM: Model = Model {
    id: "hostilenetworks:snow_golem",
    name: "Snow Golem",
    sim_cost: 64,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:snowball", 32)],
};

/// `minecraft:iron_golem` (gap 3 subset, 0.2.20). No optional rows upstream
/// and `variants` is empty, so the two non-optional fabricator rows are the
/// whole model.
pub const IRON_GOLEM: Model = Model {
    id: "hostilenetworks:iron_golem",
    name: "Iron Golem",
    sim_cost: 1024,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:iron_ingot", 32), ("minecraft:poppy", 24)],
};

/// `minecraft:evoker` (gap 3 subset, 0.2.21). No optional rows upstream and
/// `variants` is empty, so the two non-optional fabricator rows are the whole
/// model.
pub const EVOKER: Model = Model {
    id: "hostilenetworks:evoker",
    name: "Evoker",
    sim_cost: 1024,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:totem_of_undying", 2), ("minecraft:emerald", 16)],
};

/// `minecraft:vindicator` (gap 3 subset, 0.2.22). No optional rows upstream
/// and `variants` is empty, so the two non-optional fabricator rows are the
/// whole model.
pub const VINDICATOR: Model = Model {
    id: "hostilenetworks:vindicator",
    name: "Vindicator",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:emerald", 8), ("minecraft:iron_axe", 1)],
};

/// `minecraft:polar_bear` (gap 3 subset, 0.2.23). `potionsmaster:gallbladder`
/// is `optional` upstream and is left out, as with the zombie; `variants` is
/// empty, so the carried rows are cod x32 and salmon x8.
pub const POLAR_BEAR: Model = Model {
    id: "hostilenetworks:polar_bear",
    name: "Polar Bear",
    sim_cost: 64,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:cod", 32), ("minecraft:salmon", 8)],
};

/// `minecraft:guardian` (gap 3 subset, 0.2.24). `reliquary:guardian_spike` is
/// `optional` upstream and is left out, as with the zombie; `variants` is
/// empty, so the carried rows are cod x24 and prismarine_crystals x16.
pub const GUARDIAN: Model = Model {
    id: "hostilenetworks:guardian",
    name: "Guardian",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[("minecraft:cod", 24), ("minecraft:prismarine_crystals", 16)],
};

/// `minecraft:elder_guardian` (gap 3 subset, 0.2.25). No optional rows upstream
/// and `variants` is empty, so the seven non-optional fabricator rows are the
/// whole model.
pub const ELDER_GUARDIAN: Model = Model {
    id: "hostilenetworks:elder_guardian",
    name: "Elder Guardian",
    sim_cost: 1024,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[
        ("minecraft:cod", 16),
        ("minecraft:salmon", 2),
        ("minecraft:pufferfish", 2),
        ("minecraft:tropical_fish", 2),
        ("minecraft:prismarine_crystals", 8),
        ("minecraft:prismarine_shard", 24),
        ("minecraft:wet_sponge", 32),
    ],
};

/// `minecraft:rabbit` (gap 3 subset, 0.2.26). No optional rows upstream; the
/// twilightforest `dwarf_rabbit` variant id is not carried (attunement stays
/// blocked, so only the main `minecraft:rabbit` row is modelled) and the three
/// non-optional fabricator rows are the whole model.
pub const RABBIT: Model = Model {
    id: "hostilenetworks:rabbit",
    name: "Rabbit",
    sim_cost: 64,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[
        ("minecraft:rabbit_hide", 32),
        ("minecraft:rabbit", 32),
        ("minecraft:rabbit_foot", 8),
    ],
};

/// `minecraft:blaze` (gap 3 subset, 0.2.27). `reliquary:molten_core` is
/// `optional` upstream and is left out, as with the zombie. Its base drop is
/// `hostilenetworks:nether_prediction`, carried since 0.2.27 (gap 7 subset).
pub const BLAZE: Model = Model {
    id: "hostilenetworks:blaze",
    name: "Blaze",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:nether_prediction", 1),
    fab_drops: &[("minecraft:blaze_rod", 16)],
};

/// `minecraft:magma_cube` (gap 3 subset, 0.2.28). `reliquary:molten_core` is
/// `optional` upstream and is left out, as with the zombie. Its base drop is
/// `hostilenetworks:nether_prediction`, carried since 0.2.27 (gap 7 subset).
pub const MAGMA_CUBE: Model = Model {
    id: "hostilenetworks:magma_cube",
    name: "Magma Cube",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:nether_prediction", 1),
    fab_drops: &[("minecraft:magma_cream", 32)],
};

/// `minecraft:ghast` (gap 3 subset, 0.2.29). `reliquary:catalyzing_gland` is
/// `optional` upstream and is left out, as with the zombie; its two
/// twilightforest `variants` are not carried (attunement stays blocked). Its
/// base drop is `hostilenetworks:nether_prediction`, carried since 0.2.27
/// (gap 7 subset).
pub const GHAST: Model = Model {
    id: "hostilenetworks:ghast",
    name: "Ghast",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:nether_prediction", 1),
    fab_drops: &[("minecraft:ghast_tear", 16), ("minecraft:gunpowder", 32)],
};

/// `minecraft:shulker` (gap 3 subset, 0.2.30). No optional rows upstream and
/// `variants` is empty, so the two non-optional fabricator rows are the whole
/// model. Its base drop is `hostilenetworks:end_prediction`, carried since
/// 0.2.27 (gap 7 subset) - the first model to bank it.
pub const SHULKER: Model = Model {
    id: "hostilenetworks:shulker",
    name: "Shulker",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:end_prediction", 1),
    fab_drops: &[("minecraft:shulker_shell", 8), ("minecraft:end_rod", 4)],
};

/// `minecraft:wither_skeleton` (gap 3 subset, 0.2.31). `wstweaks:fragment`
/// and `reliquary:withered_rib` are `optional` upstream and are left out, as
/// with the zombie; the three non-optional rows are the whole model and
/// `variants` is empty. Its base drop is `hostilenetworks:nether_prediction`,
/// the second model to bank it after the blaze family.
pub const WITHER_SKELETON: Model = Model {
    id: "hostilenetworks:wither_skeleton",
    name: "Wither Skeleton",
    sim_cost: 768,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:nether_prediction", 1),
    fab_drops: &[
        ("minecraft:bone", 24),
        ("minecraft:coal", 32),
        ("minecraft:wither_skeleton_skull", 3),
    ],
};

/// `minecraft:wither` (gap 3 subset, 0.2.32). `variants` is empty and the one
/// non-optional fabricator row is the whole model. Its base drop is
/// `hostilenetworks:end_prediction`, the second model to bank it after the
/// shulker.
pub const WITHER: Model = Model {
    id: "hostilenetworks:wither",
    name: "Wither",
    sim_cost: 2560,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:end_prediction", 1),
    fab_drops: &[("minecraft:nether_star", 1)],
};

/// `minecraft:enderman` (gap 3 subset, 0.2.33). Its eighteen
/// `endermanoverhaul:*` `variants` are not carried (attunement stays blocked),
/// and the `evilcraft:ender_tear` and `reliquary:nebulous_heart` rows are
/// `optional` upstream, left out as with the zombie. Its base drop is
/// `hostilenetworks:end_prediction`, the third model to bank it after the
/// shulker and the wither.
pub const ENDERMAN: Model = Model {
    id: "hostilenetworks:enderman",
    name: "Enderman",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:end_prediction", 1),
    fab_drops: &[("minecraft:ender_pearl", 16), ("minecraft:end_crystal", 1)],
};

/// `minecraft:ender_dragon` (gap 3 subset, 0.2.34). `variants` is empty and
/// both fabricator rows are non-optional, so the two rows are the whole model.
/// Its base drop is `hostilenetworks:end_prediction`, the fourth model to bank
/// it after the shulker, the wither and the enderman.
pub const ENDER_DRAGON: Model = Model {
    id: "hostilenetworks:ender_dragon",
    name: "Ender Dragon",
    sim_cost: 4096,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:end_prediction", 1),
    fab_drops: &[("minecraft:dragon_breath", 16), ("minecraft:dragon_egg", 1)],
};

/// `minecraft:warden` (gap 3 subset, 0.2.35). The
/// `deeperdarker:heart_of_the_deep`, `deeperdarker:warden_carapace` and
/// `apothic_enchanting:warden_tendril` rows are `optional` upstream and are left
/// out, as with the zombie (their mods are not carried); the two non-optional
/// rows are the whole model. Its base drop is `hostilenetworks:end_prediction`,
/// the fifth model to bank it after the shulker, the wither, the enderman and
/// the ender_dragon.
pub const WARDEN: Model = Model {
    id: "hostilenetworks:warden",
    name: "Warden",
    sim_cost: 2560,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:end_prediction", 1),
    fab_drops: &[("minecraft:echo_shard", 2), ("minecraft:sculk_catalyst", 4)],
};

/// `minecraft:zombified_piglin` (gap 3 subset, 0.2.36). Its one
/// `minecraft:piglin` variant is not carried (attunement stays blocked); the
/// two non-optional fabricator rows are the whole model. Its base drop is
/// `hostilenetworks:nether_prediction`, carried since 0.2.27 (gap 7 subset).
pub const ZOMBIFIED_PIGLIN: Model = Model {
    id: "hostilenetworks:zombified_piglin",
    name: "Zombified Piglin",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:nether_prediction", 1),
    fab_drops: &[("minecraft:rotten_flesh", 64), ("minecraft:gold_ingot", 8)],
};

/// `minecraft:hoglin` (gap 3 subset, 0.2.37). Its one `minecraft:zoglin`
/// variant is not carried (attunement stays blocked) and there is no optional
/// row upstream, so the two non-optional fabricator rows are the whole model.
/// Its base drop is `hostilenetworks:nether_prediction`, carried since 0.2.27
/// (gap 7 subset).
pub const HOGLIN: Model = Model {
    id: "hostilenetworks:hoglin",
    name: "Hoglin",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:nether_prediction", 1),
    fab_drops: &[("minecraft:porkchop", 32), ("minecraft:leather", 16)],
};

/// `minecraft:sheep` (gap 3 subset, 0.2.38). Its one
/// `twilightforest:bighorn_sheep` variant is not carried (attunement stays
/// blocked), and the `potionsmaster:bezoar` row is `optional` upstream and is
/// left out, as with the zombie. The sixteen dyed wools and mutton are the
/// seventeen non-optional rows, in the jar's table order.
pub const SHEEP: Model = Model {
    id: "hostilenetworks:sheep",
    name: "Sheep",
    sim_cost: 64,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:overworld_prediction", 1),
    fab_drops: &[
        ("minecraft:white_wool", 32),
        ("minecraft:orange_wool", 32),
        ("minecraft:magenta_wool", 32),
        ("minecraft:light_blue_wool", 32),
        ("minecraft:yellow_wool", 32),
        ("minecraft:lime_wool", 32),
        ("minecraft:pink_wool", 32),
        ("minecraft:gray_wool", 32),
        ("minecraft:light_gray_wool", 32),
        ("minecraft:cyan_wool", 32),
        ("minecraft:purple_wool", 32),
        ("minecraft:blue_wool", 32),
        ("minecraft:brown_wool", 32),
        ("minecraft:green_wool", 32),
        ("minecraft:red_wool", 32),
        ("minecraft:black_wool", 32),
        ("minecraft:mutton", 32),
    ],
};

/// `minecraft:coal_ore` (gap 3 subset, 0.2.39), the first **block** model
/// (`data/hostilenetworks/data_models/blocks/coal_ore.json`). Its
/// `minecraft:deepslate_coal_ore` variant is not carried (attunement stays
/// blocked), the `not_silk_touch` upgrade condition belongs to the break side
/// (gap 1), and the `block_data_models_enabled` condition is the mod's own
/// config gate, which this port does not carry.
pub const COAL_ORE: Model = Model {
    id: "hostilenetworks:coal_ore",
    name: "Coal Ore",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("minecraft:cobblestone", 1),
    fab_drops: &[("minecraft:coal", 16)],
};

/// `minecraft:copper_ore` (gap 3 subset, 0.2.40), the second **block** model
/// (`data/hostilenetworks/data_models/blocks/copper_ore.json`). Its
/// `minecraft:deepslate_copper_ore` variant is not carried (attunement stays
/// blocked), the `not_silk_touch` upgrade condition belongs to the break side
/// (gap 1), and the `block_data_models_enabled` condition is the mod's own
/// config gate, which this port does not carry.
pub const COPPER_ORE: Model = Model {
    id: "hostilenetworks:copper_ore",
    name: "Copper Ore",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("minecraft:cobblestone", 1),
    fab_drops: &[("minecraft:raw_copper", 16)],
};

/// `minecraft:diamond_ore` (gap 3 subset, 0.2.41), the third **block** model
/// (`data/hostilenetworks/data_models/blocks/diamond_ore.json`). Its
/// `minecraft:deepslate_diamond_ore` variant is not carried (attunement stays
/// blocked), the `not_silk_touch` upgrade condition belongs to the break side
/// (gap 1), and the `block_data_models_enabled` condition is the mod's own
/// config gate, which this port does not carry.
pub const DIAMOND_ORE: Model = Model {
    id: "hostilenetworks:diamond_ore",
    name: "Diamond Ore",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("minecraft:cobblestone", 1),
    fab_drops: &[("minecraft:diamond", 6)],
};

/// `minecraft:emerald_ore` (gap 3 subset, 0.2.42), the fourth **block** model
/// (`data/hostilenetworks/data_models/blocks/emerald_ore.json`). Its
/// `minecraft:deepslate_emerald_ore` variant is not carried (attunement stays
/// blocked), the `not_silk_touch` upgrade condition belongs to the break side
/// (gap 1), and the `block_data_models_enabled` condition is the mod's own
/// config gate, which this port does not carry.
pub const EMERALD_ORE: Model = Model {
    id: "hostilenetworks:emerald_ore",
    name: "Emerald Ore",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("minecraft:cobblestone", 1),
    fab_drops: &[("minecraft:emerald", 6)],
};

/// `minecraft:gold_ore` (gap 3 subset, 0.2.43), the fifth **block** model
/// (`data/hostilenetworks/data_models/blocks/gold_ore.json`). Its
/// `minecraft:deepslate_gold_ore` and `minecraft:nether_gold_ore` variants are
/// not carried (attunement stays blocked), the `not_silk_touch` upgrade
/// condition belongs to the break side (gap 1), and the
/// `block_data_models_enabled` condition is the mod's own config gate, which
/// this port does not carry.
pub const GOLD_ORE: Model = Model {
    id: "hostilenetworks:gold_ore",
    name: "Gold Ore",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("minecraft:cobblestone", 1),
    fab_drops: &[("minecraft:raw_gold", 12)],
};

/// `minecraft:iron_ore` (gap 3 subset, 0.2.44), the sixth **block** model
/// (`data/hostilenetworks/data_models/blocks/iron_ore.json`). Its
/// `minecraft:deepslate_iron_ore` variant is not carried (attunement stays
/// blocked), the `not_silk_touch` upgrade condition belongs to the break side
/// (gap 1), and the `block_data_models_enabled` condition is the mod's own
/// config gate, which this port does not carry.
pub const IRON_ORE: Model = Model {
    id: "hostilenetworks:iron_ore",
    name: "Iron Ore",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("minecraft:cobblestone", 1),
    fab_drops: &[("minecraft:raw_iron", 12)],
};

/// `minecraft:lapis_ore` (gap 3 subset, 0.2.45), the seventh **block** model
/// (`data/hostilenetworks/data_models/blocks/lapis_ore.json`). Its
/// `minecraft:deepslate_lapis_ore` variant is not carried (attunement stays
/// blocked), the `not_silk_touch` upgrade condition belongs to the break side
/// (gap 1), and the `block_data_models_enabled` condition is the mod's own
/// config gate, which this port does not carry.
pub const LAPIS_ORE: Model = Model {
    id: "hostilenetworks:lapis_ore",
    name: "Lapis Ore",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("minecraft:cobblestone", 1),
    fab_drops: &[("minecraft:lapis_lazuli", 16)],
};

/// `minecraft:nether_quartz_ore` (gap 3 subset, 0.2.46), the eighth **block**
/// model (`data/hostilenetworks/data_models/blocks/nether_quartz_ore.json`). It
/// declares no variant; the `not_silk_touch` upgrade condition belongs to the
/// break side (gap 1), and the `block_data_models_enabled` condition is the
/// mod's own config gate, which this port does not carry.
pub const NETHER_QUARTZ_ORE: Model = Model {
    id: "hostilenetworks:nether_quartz_ore",
    name: "Nether Quartz Ore",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("minecraft:netherrack", 1),
    fab_drops: &[("minecraft:quartz", 12)],
};

/// `minecraft:redstone_ore` (gap 3 subset, 0.2.47), the ninth **block** model
/// (`data/hostilenetworks/data_models/blocks/redstone_ore.json`). Its
/// `minecraft:deepslate_redstone_ore` variant is not carried (attunement stays
/// blocked), the `not_silk_touch` upgrade condition belongs to the break side
/// (gap 1), and the `block_data_models_enabled` condition is the mod's own
/// config gate, which this port does not carry.
pub const REDSTONE_ORE: Model = Model {
    id: "hostilenetworks:redstone_ore",
    name: "Redstone Ore",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("minecraft:cobblestone", 1),
    fab_drops: &[
        ("minecraft:redstone", 16),
        ("minecraft:repeater", 4),
        ("minecraft:comparator", 4),
    ],
};

/// `twilightforest:wraith` (gap 3 subset, 0.2.48), the first model from the jar's
/// `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/wraith.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop
/// `hostilenetworks:twilight_prediction` is carried since 0.2.48 (gap 7 subset).
pub const WRAITH: Model = Model {
    id: "hostilenetworks:wraith",
    name: "Wraith",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("minecraft:glowstone_dust", 32)],
};

/// `twilightforest:fire_beetle` (gap 3 subset, 0.2.49), the second model from the
/// jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/fire_beetle.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; the optional
/// `reliquary:catalyzing_gland` x2 fabricator row is left out (Reliquary is not
/// ported), so gunpowder x32 is its only row.
pub const FIRE_BEETLE: Model = Model {
    id: "hostilenetworks:fire_beetle",
    name: "Fire Beetle",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("minecraft:gunpowder", 32)],
};

/// `twilightforest:kobold` (gap 3 subset, 0.2.50), the third model from the jar's
/// `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/kobold.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; its three fabricator rows are
/// all vanilla items (wheat x32, gold nugget x16, candle x8), none optional.
pub const KOBOLD: Model = Model {
    id: "hostilenetworks:kobold",
    name: "Kobold",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("minecraft:wheat", 32),
        ("minecraft:gold_nugget", 16),
        ("minecraft:candle", 8),
    ],
};

/// `twilightforest:redcap` (gap 3 subset, 0.2.51), the fourth model from the jar's
/// `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/redcap.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in); its `variants` (`twilightforest:redcap_sapper`) are
/// not carried. Its base drop is the carried `hostilenetworks:twilight_prediction`;
/// its two fabricator rows are vanilla items (coal x32, iron pickaxe x1).
pub const REDCAP: Model = Model {
    id: "hostilenetworks:redcap",
    name: "Redcap",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("minecraft:coal", 32), ("minecraft:iron_pickaxe", 1)],
};

/// `twilightforest:stable_ice_core` (gap 3 subset, 0.2.52), the fifth model from
/// the jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/stable_ice_core.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in); its `variants` (`twilightforest:ice_crystal`,
/// `twilightforest:unstable_ice_core`) are not carried. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; its two fabricator rows are
/// vanilla items (snowball x32, ice x8), none optional. The jar names it
/// `name.hostilenetworks.twilight_ice` -> "Twilight Ice Elemental".
pub const STABLE_ICE_CORE: Model = Model {
    id: "hostilenetworks:stable_ice_core",
    name: "Twilight Ice Elemental",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("minecraft:snowball", 32), ("minecraft:ice", 8)],
};

/// `twilightforest:deer` (gap 3 subset, 0.2.53), the sixth model from the jar's
/// `twilightforest/` subfolder (`data/hostilenetworks/data_models/twilightforest/deer.json`).
/// Its `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in); its `variants` (`naturalist:deer`) are not carried. Its base
/// drop is the carried `hostilenetworks:twilight_prediction`; row 0 is
/// `twilightforest:raw_venison`, an item this world does not have (the row is carried as
/// data - the fabricator consumes the prediction and writes nothing, never a ghost item)
/// and row 1 is vanilla leather; the three optional rows are excluded. The jar has no
/// `name`, so the entity's description "Deer" is the name.
pub const DEER: Model = Model {
    id: "hostilenetworks:deer",
    name: "Deer",
    sim_cost: 128,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("twilightforest:raw_venison", 32),
        ("minecraft:leather", 24),
    ],
};

/// `twilightforest:death_tome` (gap 3 subset, 0.2.54), the seventh model from the
/// jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/death_tome.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; rows 0-2 are vanilla items
/// (paper x32, book x16, writable book x4), and row 3 is
/// `twilightforest:magic_map_focus`, an item this world does not have (the row is
/// carried as data - the fabricator consumes the prediction and writes nothing,
/// never a ghost item). The jar has no `name`, so the entity's description
/// "Death Tome" is the name.
pub const DEATH_TOME: Model = Model {
    id: "hostilenetworks:death_tome",
    name: "Death Tome",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("minecraft:paper", 32),
        ("minecraft:book", 16),
        ("minecraft:writable_book", 4),
        ("twilightforest:magic_map_focus", 1),
    ],
};

/// `twilightforest:skeleton_druid` (gap 3 subset, 0.2.55), the eighth model from
/// the jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/skeleton_druid.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; row 0 is
/// `twilightforest:torchberries`, an item this world does not have (the row is
/// carried as data - the fabricator consumes the prediction and writes nothing,
/// never a ghost item), rows 1-2 are vanilla bone and skeleton skull, and the
/// optional `reliquary:rib_bone` is excluded. The jar has no `name`, so the
/// entity's description "Skeleton Druid" is the name.
pub const SKELETON_DRUID: Model = Model {
    id: "hostilenetworks:skeleton_druid",
    name: "Skeleton Druid",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("twilightforest:torchberries", 32),
        ("minecraft:bone", 32),
        ("minecraft:skeleton_skull", 4),
    ],
};

/// `twilightforest:carminite_golem` (gap 3 subset, 0.2.56), the ninth model from
/// the jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/carminite_golem.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; row 0 is
/// `twilightforest:towerwood`, an item this world does not have (the row is
/// carried as data - the fabricator consumes the prediction and writes nothing,
/// never a ghost item), and row 1 is a vanilla iron ingot. The jar has no
/// `name`, so the entity's description "Carminite Golem" is the name.
pub const CARMINITE_GOLEM: Model = Model {
    id: "hostilenetworks:carminite_golem",
    name: "Carminite Golem",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("twilightforest:towerwood", 32),
        ("minecraft:iron_ingot", 16),
    ],
};

/// `twilightforest:helmet_crab` (gap 3 subset, 0.2.57), the tenth model from the
/// jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/helmet_crab.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; row 0 is
/// `twilightforest:armor_shard`, an item this world does not have (the row is
/// carried as data - the fabricator consumes the prediction and writes nothing,
/// never a ghost item), and row 1 is vanilla cod. The jar has no `name`, so the
/// entity's description "Helmet Crab" is the name.
pub const HELMET_CRAB: Model = Model {
    id: "hostilenetworks:helmet_crab",
    name: "Helmet Crab",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("twilightforest:armor_shard", 8), ("minecraft:cod", 24)],
};

/// `twilightforest:snow_queen` (gap 3 subset, 0.2.58), the eleventh model from
/// the jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/snow_queen.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; rows 0-1 are vanilla snowball
/// and packed ice, and rows 2-3 (`twilightforest:snow_queen_trophy`,
/// `twilightforest:triple_bow`) are items this world does not have (carried as
/// data - the fabricator consumes the prediction and writes nothing, never a
/// ghost item). The jar has no `name`, so the entity's description "Snow Queen"
/// is the name.
pub const SNOW_QUEEN: Model = Model {
    id: "hostilenetworks:snow_queen",
    name: "Snow Queen",
    sim_cost: 4096,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("minecraft:snowball", 32),
        ("minecraft:packed_ice", 24),
        ("twilightforest:snow_queen_trophy", 4),
        ("twilightforest:triple_bow", 1),
    ],
};

/// `twilightforest:lich` (gap 3 subset, 0.2.59), the twelfth model from the jar's
/// `twilightforest/` subfolder (`data/hostilenetworks/data_models/twilightforest/lich.json`).
/// Its `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; rows 0 and 3-6 are `twilightforest`
/// items this world does not have (carried as data - the fabricator consumes the
/// prediction and writes nothing, never a ghost item), while rows 1-2 are vanilla
/// ender pearls and bone. The jar has no `name`, so the entity's description "Lich"
/// is the name.
pub const LICH: Model = Model {
    id: "hostilenetworks:lich",
    name: "Lich",
    sim_cost: 1024,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("twilightforest:lich_trophy", 4),
        ("minecraft:ender_pearl", 24),
        ("minecraft:bone", 32),
        ("twilightforest:lifedrain_scepter", 1),
        ("twilightforest:fortification_scepter", 1),
        ("twilightforest:zombie_scepter", 1),
        ("twilightforest:twilight_scepter", 1),
    ],
};

/// `twilightforest:hydra` (gap 3 subset, 0.2.60), the thirteenth model from the jar's
/// `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/hydra.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; all three rows
/// (`twilightforest:hydra_trophy`, `hydra_chop`, `fiery_blood`) are items this
/// world does not have (carried as data - the fabricator consumes the prediction
/// and writes nothing, never a ghost item). The jar has no `name`, so the
/// entity's description "Hydra" is the name.
pub const HYDRA: Model = Model {
    id: "hostilenetworks:hydra",
    name: "Hydra",
    sim_cost: 2560,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("twilightforest:hydra_trophy", 4),
        ("twilightforest:hydra_chop", 24),
        ("twilightforest:fiery_blood", 16),
    ],
};

/// `twilightforest:yeti` (gap 3 subset, 0.2.61), the fourteenth model from the jar's
/// `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/yeti.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; the one row
/// (`twilightforest:arctic_fur`) is an item this world does not have (the row is
/// carried as data - the fabricator consumes the prediction and writes nothing,
/// never a ghost item). The jar has no `name`, so the entity's description "Yeti"
/// is the name.
pub const YETI: Model = Model {
    id: "hostilenetworks:yeti",
    name: "Yeti",
    sim_cost: 1024,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("twilightforest:arctic_fur", 32)],
};

/// `twilightforest:raven` (gap 3 subset, 0.2.62), the fifteenth model from the jar's
/// `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/raven.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; the one row
/// (`twilightforest:raven_feather`) is an item this world does not have (the row is
/// carried as data - the fabricator consumes the prediction and writes nothing,
/// never a ghost item). The jar has no `name`, so the entity's description "Raven"
/// is the name.
pub const RAVEN: Model = Model {
    id: "hostilenetworks:raven",
    name: "Raven",
    sim_cost: 256,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("twilightforest:raven_feather", 16)],
};

/// `twilightforest:minotaur` (gap 3 subset, 0.2.63), the sixteenth model from the jar's
/// `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/minotaur.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; both rows
/// (`twilightforest:raw_meef`, `maze_map_focus`) are items this world does not have
/// (carried as data - the fabricator consumes the prediction and writes nothing,
/// never a ghost item). The jar has no `name`, so the entity's description
/// "Minotaur" is the name.
pub const MINOTAUR: Model = Model {
    id: "hostilenetworks:minotaur",
    name: "Minotaur",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("twilightforest:raw_meef", 32),
        ("twilightforest:maze_map_focus", 1),
    ],
};

/// `twilightforest:naga` (gap 3 subset, 0.2.64), the seventeenth model from the jar's
/// `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/naga.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; both rows
/// (`twilightforest:naga_trophy`, `naga_scale`) are items this world does not have
/// (carried as data - the fabricator consumes the prediction and writes nothing,
/// never a ghost item). The jar has no `name`, so the entity's description
/// "Naga" is the name.
pub const NAGA: Model = Model {
    id: "hostilenetworks:naga",
    name: "Naga",
    sim_cost: 1024,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[
        ("twilightforest:naga_trophy", 4),
        ("twilightforest:naga_scale", 16),
    ],
};

/// `twilightforest:towerwood_borer` (gap 3 subset, 0.2.65), the eighteenth model from the
/// jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/towerwood_borer.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; its one row
/// (`twilightforest:borer_essence` x8) is an item this world does not have (carried
/// as data - the fabricator consumes the prediction and writes nothing, never a
/// ghost item). The jar has no `name`, so the entity's description "Towerwood
/// Borer" is the name.
pub const TOWERWOOD_BORER: Model = Model {
    id: "hostilenetworks:towerwood_borer",
    name: "Towerwood Borer",
    sim_cost: 512,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("twilightforest:borer_essence", 8)],
};

/// `twilightforest:troll` (gap 3 subset, 0.2.66), the nineteenth model from the
/// jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/troll.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; its one row
/// (`twilightforest:magic_beans` x4) is an item this world does not have (carried
/// as data - the fabricator consumes the prediction and writes nothing, never a
/// ghost item). The jar has no `name`, so the entity's description "Troll" is the
/// name.
pub const TROLL: Model = Model {
    id: "hostilenetworks:troll",
    name: "Troll",
    sim_cost: 1024,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("twilightforest:magic_beans", 4)],
};

/// `twilightforest:winter_wolf` (gap 3 subset, 0.2.67), the twentieth model from the
/// jar's `twilightforest/` subfolder
/// (`data/hostilenetworks/data_models/twilightforest/winter_wolf.json`). Its
/// `neoforge:mod_loaded(twilightforest)` condition is recorded, not modelled (the
/// model table is built in), and it declares no `variants`. Its base drop is the
/// carried `hostilenetworks:twilight_prediction`; its one row
/// (`twilightforest:arctic_fur` x16) is an item this world does not have (carried
/// as data - the fabricator consumes the prediction and writes nothing, never a
/// ghost item). The jar has no `name`, so the entity's description "Winter Wolf"
/// is the name.
pub const WINTER_WOLF: Model = Model {
    id: "hostilenetworks:winter_wolf",
    name: "Winter Wolf",
    sim_cost: 1024,
    input: "hostilenetworks:prediction_matrix",
    base_drop: ItemCount::new("hostilenetworks:twilight_prediction", 1),
    fab_drops: &[("twilightforest:arctic_fur", 16)],
};

/// Every model this slice knows.
pub const MODELS: &[Model] = &[
    ZOMBIE,
    SKELETON,
    CREEPER,
    SPIDER,
    DROWNED,
    PHANTOM,
    SLIME,
    COW,
    SQUID,
    PIG,
    BREEZE,
    CHICKEN,
    COD,
    WITCH,
    GLOW_SQUID,
    MOOSHROOM,
    SNOW_GOLEM,
    IRON_GOLEM,
    EVOKER,
    VINDICATOR,
    POLAR_BEAR,
    GUARDIAN,
    ELDER_GUARDIAN,
    RABBIT,
    BLAZE,
    MAGMA_CUBE,
    GHAST,
    SHULKER,
    WITHER_SKELETON,
    WITHER,
    ENDERMAN,
    ENDER_DRAGON,
    WARDEN,
    ZOMBIFIED_PIGLIN,
    HOGLIN,
    SHEEP,
    COAL_ORE,
    COPPER_ORE,
    DIAMOND_ORE,
    EMERALD_ORE,
    GOLD_ORE,
    IRON_ORE,
    LAPIS_ORE,
    NETHER_QUARTZ_ORE,
    REDSTONE_ORE,
    WRAITH,
    FIRE_BEETLE,
    KOBOLD,
    REDCAP,
    STABLE_ICE_CORE,
    DEER,
    DEATH_TOME,
    SKELETON_DRUID,
    CARMINITE_GOLEM,
    HELMET_CRAB,
    SNOW_QUEEN,
    LICH,
    HYDRA,
    YETI,
    RAVEN,
    MINOTAUR,
    NAGA,
    TOWERWOOD_BORER,
    TROLL,
    WINTER_WOLF,
];

/// The model an id names, when the slice carries it.
#[must_use]
pub fn model(id: &str) -> Option<&'static Model> {
    MODELS.iter().find(|model| model.id == id)
}

/// The stack a model's Loot Fabricator selection makes, when the index is in
/// its table.
#[must_use]
pub fn fab_drop(model: &Model, index: i32) -> Option<ItemCount> {
    let index = usize::try_from(index).ok()?;
    let (id, count) = model.fab_drops.get(index)?;
    Some(ItemCount::new(id, *count))
}

/// The chamber as one tick sees it: its saved state and what its slots hold.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ChamberView {
    /// The model the model slot holds, resolved.
    pub model: Option<&'static Model>,
    /// The data the model item carries (0 when it carries none).
    pub data: i32,
    /// The input slot holds what the model's input names.
    pub has_input: bool,
    /// The two output slots can take another run's drops.
    pub output_room: bool,
    /// The chamber's redstone rule is satisfied.
    pub powered: bool,
    pub energy: i32,
    pub runtime: i32,
    /// The predictions this run was rolled for at its start.
    pub prediction_success: i32,
    pub mode: Mode,
    /// A random float in `0..1` for this tick's prediction roll.
    pub sample: f32,
}

/// What the chamber's tick does, for the glue to apply.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ChamberAction {
    /// No model in the slot: clear progress, show `model`.
    Idle(FailState),
    /// A run finished: an inference run adds the base drop and the predictions, a training run
    /// upgrades the model's data instead (`SimChamberTileEntity.serverTick`). Both count one
    /// iteration.
    Finish {
        /// The loot an inference run adds; `None` in training mode, which produces none.
        base_drop: Option<ItemCount>,
        predictions: u32,
        /// The data the model gains from this run: one in training mode, none in inference.
        data_gained: u32,
        /// The model gains one iteration per finished run.
        iterations: u32,
    },
    /// A run began: consume one input, count down from `runtime`.
    Start { runtime: i32, predictions: i32 },
    /// One tick of a run: `runtime` counts down by one, the energy drains.
    Step { energy_cost: i32 },
}

/// `SimChamberTileEntity.serverTick`, as a decision. `runtime == 0` is "no run
/// in progress": the chamber starts one when it can, and shows why it cannot.
#[must_use]
pub fn chamber_action(view: &ChamberView) -> ChamberAction {
    let Some(model) = view.model else {
        return ChamberAction::Idle(FailState::Model);
    };
    let tier = tier_for(view.data);
    if !tier.can_sim() {
        return ChamberAction::Idle(FailState::Faulty);
    }
    let cost = view.mode.cost(model.sim_cost);
    if view.runtime <= 0 {
        let blocked = if !view.has_input {
            FailState::Input
        } else if !view.powered {
            FailState::Redstone
        } else if matches!(view.mode, Mode::Training) && tier.is_max() {
            // `canUpgrade`: the top tier has no next one, so training is refused before the
            // output and energy gates (`SimChamberTileEntity.canStartSimulation`).
            FailState::CannotTrain
        } else if !view.output_room {
            FailState::Output
        } else if view.energy < cost {
            FailState::Energy
        } else {
            return ChamberAction::Start {
                runtime: view.mode.runtime(),
                predictions: roll_predictions(accuracy_at(view.data), view.sample),
            };
        };
        return ChamberAction::Idle(blocked);
    }
    if view.energy < cost {
        return ChamberAction::Idle(FailState::EnergyMidCycle);
    }
    if !view.powered {
        return ChamberAction::Idle(FailState::Redstone);
    }
    if view.runtime == 1 {
        // The last tick of a run does not drain energy, as upstream's
        // `--runtime == 0` branch returns before `setEnergy`. Inference mode produces the loot;
        // training mode upgrades the model by one instead, and a run never does both.
        let (base_drop, predictions, data_gained) = if matches!(view.mode, Mode::Training) {
            (None, 0, 1)
        } else {
            (
                Some(model.base_drop),
                view.prediction_success.max(0) as u32,
                0,
            )
        };
        return ChamberAction::Finish {
            base_drop,
            predictions,
            data_gained,
            iterations: 1,
        };
    }
    ChamberAction::Step { energy_cost: cost }
}

/// The Loot Fabricator's ticks per item (`runtime >= 60`).
pub const FAB_RUNTIME: i32 = 60;
/// `fabPowerCost`: FE per tick while an item fabricates.
pub const FAB_POWER_COST: i32 = 256;
/// `simPowerCap`: the Simulation Chamber's FE capacity.
pub const SIM_POWER_CAP: i32 = 2_000_000;
/// `fabPowerCap`: the Loot Fabricator's FE capacity.
pub const FAB_POWER_CAP: i32 = 1_000_000;

/// The fabricator as one tick sees it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FabView {
    /// The prediction slot's model, resolved.
    pub model: Option<&'static Model>,
    /// The selected drop index; `-1` is no selection.
    pub selection: i32,
    /// One of the 16 output slots can take the drop.
    pub output_room: bool,
    pub powered: bool,
    pub energy: i32,
    pub runtime: i32,
}

/// What the fabricator's tick does.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FabAction {
    /// Nothing to fabricate: reset progress.
    Idle(FailState),
    /// One tick of fabrication: progress and drain.
    Step { energy_cost: i32 },
    /// An item is done: add it to the outputs, consume one prediction.
    Produce { drop: ItemCount },
}

/// `LootFabTileEntity.serverTick`, as a decision.
#[must_use]
pub fn fab_action(view: &FabView) -> FabAction {
    let Some(model) = view.model else {
        return FabAction::Idle(FailState::Model);
    };
    let Some(drop) = fab_drop(model, view.selection) else {
        return FabAction::Idle(FailState::Input);
    };
    if !view.powered {
        // Upstream pauses without resetting progress, so a queue can be edited.
        return FabAction::Idle(FailState::Redstone);
    }
    if view.runtime >= FAB_RUNTIME {
        if !view.output_room {
            return FabAction::Idle(FailState::Output);
        }
        return FabAction::Produce { drop };
    }
    if view.energy < FAB_POWER_COST {
        return FabAction::Idle(FailState::Energy);
    }
    FabAction::Step {
        energy_cost: FAB_POWER_COST,
    }
}

/// The component ids the model and prediction items carry. Registered by
/// `component_types` before content loads.
pub const DATA_MODEL_COMPONENT: &str = "hostilenetworks:data_model";
pub const DATA_COMPONENT: &str = "hostilenetworks:data";
pub const ITERATIONS_COMPONENT: &str = "hostilenetworks:iterations";

/// The item ids this slice places and reads.
pub const DATA_MODEL_ITEM: &str = "hostilenetworks:data_model";
pub const PREDICTION_ITEM: &str = "hostilenetworks:prediction";
pub const SIM_CHAMBER: &str = "hostilenetworks:sim_chamber";
pub const LOOT_FABRICATOR: &str = "hostilenetworks:loot_fabricator";

/// Whether a block id is the Simulation Chamber.
#[must_use]
pub fn is_chamber(block: &str) -> bool {
    block == SIM_CHAMBER
}

/// Whether a block id is the Loot Fabricator.
#[must_use]
pub fn is_fabricator(block: &str) -> bool {
    block == LOOT_FABRICATOR
}

/// The FE capacity of a machine block's buffer: the chamber's or the
/// fabricator's, and 0 for any other block.
#[must_use]
pub const fn data_cap_for(block: &str) -> i32 {
    if const_str_eq(block, SIM_CHAMBER) {
        SIM_POWER_CAP
    } else if const_str_eq(block, LOOT_FABRICATOR) {
        FAB_POWER_CAP
    } else {
        0
    }
}

/// `&str` equality in a `const fn` (no `PartialEq` in const context).
const fn const_str_eq(a: &str, b: &str) -> bool {
    let (a, b) = (a.as_bytes(), b.as_bytes());
    if a.len() != b.len() {
        return false;
    }
    let mut i = 0;
    while i < a.len() {
        if a[i] != b[i] {
            return false;
        }
        i += 1;
    }
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tier_thresholds_follow_the_data_files() {
        assert_eq!(tier_for(0), Tier::Faulty);
        assert_eq!(tier_for(5), Tier::Faulty);
        assert_eq!(tier_for(6), Tier::Basic);
        assert_eq!(tier_for(53), Tier::Basic);
        assert_eq!(tier_for(54), Tier::Advanced);
        assert_eq!(tier_for(354), Tier::Superior);
        assert_eq!(tier_for(1253), Tier::Superior);
        assert_eq!(tier_for(1254), Tier::SelfAware);
        assert_eq!(tier_for(99_999), Tier::SelfAware);
    }

    #[test]
    fn only_the_faulty_tier_cannot_simulate() {
        assert!(!Tier::Faulty.can_sim());
        for tier in [Tier::Basic, Tier::Advanced, Tier::Superior, Tier::SelfAware] {
            assert!(tier.can_sim(), "{tier:?} must be simulatable");
        }
    }

    #[test]
    fn accuracy_is_continuous_within_a_tier() {
        assert_eq!(accuracy_at(0), 0.0);
        assert_eq!(accuracy_at(6), 0.05);
        // 14 of the 48 data to advanced: 0.05 + 0.17 * 14/48
        assert!((accuracy_at(20) - 0.099_583_33).abs() < 1e-6);
        assert_eq!(accuracy_at(54), 0.22);
        assert_eq!(accuracy_at(1254), 1.0);
    }

    #[test]
    fn a_fraction_of_a_prediction_is_a_chance_of_one() {
        assert_eq!(roll_predictions(0.65, 0.5), 1);
        assert_eq!(roll_predictions(0.65, 0.7), 0);
        assert_eq!(roll_predictions(0.05, 0.01), 1);
        assert_eq!(roll_predictions(0.05, 0.5), 0);
        assert_eq!(roll_predictions(1.0, 0.99), 1);
        assert_eq!(roll_predictions(0.0, 0.0), 0);
    }

    #[test]
    fn inference_runs_faster_and_training_costs_more() {
        assert_eq!(Mode::Inference.runtime(), 240);
        assert_eq!(Mode::Training.runtime(), 300);
        assert_eq!(Mode::Inference.cost(128), 128);
        assert_eq!(Mode::Training.cost(128), 154);
        assert_eq!(Mode::Inference.next(), Mode::Training);
        assert_eq!(Mode::Training.next(), Mode::Inference);
    }

    fn chamber(model: Option<&'static Model>, data: i32) -> ChamberView {
        ChamberView {
            model,
            data,
            has_input: true,
            output_room: true,
            powered: true,
            energy: SIM_POWER_CAP,
            runtime: 0,
            prediction_success: 0,
            mode: Mode::Inference,
            sample: 0.5,
        }
    }

    #[test]
    fn a_chamber_without_a_model_reports_it_and_stops() {
        let view = chamber(None, 0);
        assert_eq!(chamber_action(&view), ChamberAction::Idle(FailState::Model));
    }

    #[test]
    fn a_faulty_model_cannot_start() {
        let view = chamber(Some(&ZOMBIE), 0);
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Idle(FailState::Faulty)
        );
    }

    #[test]
    fn a_start_needs_input_room_and_power() {
        let mut view = chamber(Some(&ZOMBIE), 20);
        view.has_input = false;
        assert_eq!(chamber_action(&view), ChamberAction::Idle(FailState::Input));
        let mut view = chamber(Some(&ZOMBIE), 20);
        view.output_room = false;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Idle(FailState::Output)
        );
        let mut view = chamber(Some(&ZOMBIE), 20);
        view.energy = 127;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Idle(FailState::Energy)
        );
        let mut view = chamber(Some(&ZOMBIE), 20);
        view.powered = false;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Idle(FailState::Redstone)
        );
    }

    #[test]
    fn a_start_runs_for_the_mode_and_rolls_the_fraction() {
        let mut view = chamber(Some(&ZOMBIE), 20);
        view.sample = 0.01;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Start {
                runtime: 240,
                predictions: 1
            }
        );
        let mut view = chamber(Some(&ZOMBIE), 1254);
        view.sample = 0.99;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Start {
                runtime: 240,
                predictions: 1
            }
        );
        // Training draws the energy cost 20 % up and runs 300 ticks.
        let mut view = chamber(Some(&ZOMBIE), 20);
        view.mode = Mode::Training;
        view.runtime = 10;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Step { energy_cost: 154 }
        );
    }

    #[test]
    fn training_upgrades_the_model_and_produces_no_loot() {
        let mut view = chamber(Some(&ZOMBIE), 20);
        view.mode = Mode::Training;
        view.runtime = 1;
        view.prediction_success = 3;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Finish {
                base_drop: None,
                predictions: 0,
                data_gained: 1,
                iterations: 1,
            },
            "a finished training run upgrades the model by one and produces no loot"
        );
    }

    #[test]
    fn a_self_aware_model_cannot_start_a_training_run() {
        let mut view = chamber(Some(&ZOMBIE), 1254);
        view.mode = Mode::Training;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Idle(FailState::CannotTrain),
            "the top tier cannot be upgraded, so training must refuse to start"
        );
        // Inference still runs on the same model: only training is refused.
        view.mode = Mode::Inference;
        assert!(matches!(
            chamber_action(&view),
            ChamberAction::Start { runtime: 240, .. }
        ));
    }

    #[test]
    fn training_needs_its_input_before_the_tier_gate() {
        let mut view = chamber(Some(&ZOMBIE), 1254);
        view.mode = Mode::Training;
        view.has_input = false;
        assert_eq!(chamber_action(&view), ChamberAction::Idle(FailState::Input));
    }

    #[test]
    fn a_mid_cycle_tick_drains_and_the_last_tick_finishes() {
        let mut view = chamber(Some(&ZOMBIE), 20);
        view.runtime = 10;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Step { energy_cost: 128 }
        );
        view.runtime = 1;
        view.prediction_success = 2;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Finish {
                base_drop: Some(ItemCount::new("hostilenetworks:overworld_prediction", 1)),
                predictions: 2,
                data_gained: 0,
                iterations: 1
            }
        );
    }

    #[test]
    fn a_run_pauses_without_power_or_redstone() {
        let mut view = chamber(Some(&ZOMBIE), 20);
        view.runtime = 10;
        view.energy = 127;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Idle(FailState::EnergyMidCycle)
        );
        view.energy = SIM_POWER_CAP;
        view.powered = false;
        assert_eq!(
            chamber_action(&view),
            ChamberAction::Idle(FailState::Redstone)
        );
    }

    fn fabricator() -> FabView {
        FabView {
            model: Some(&ZOMBIE),
            selection: 0,
            output_room: true,
            powered: true,
            energy: FAB_POWER_CAP,
            runtime: 0,
        }
    }

    #[test]
    fn the_fabricator_needs_a_prediction_and_a_selection() {
        let mut view = fabricator();
        view.model = None;
        assert_eq!(fab_action(&view), FabAction::Idle(FailState::Model));
        let mut view = fabricator();
        view.selection = -1;
        assert_eq!(fab_action(&view), FabAction::Idle(FailState::Input));
        let mut view = fabricator();
        view.selection = 4;
        assert_eq!(fab_action(&view), FabAction::Idle(FailState::Input));
    }

    #[test]
    fn the_fabricator_takes_256_fe_a_tick_and_produces_on_the_sixtieth() {
        let mut view = fabricator();
        assert_eq!(
            fab_action(&view),
            FabAction::Step {
                energy_cost: FAB_POWER_COST
            }
        );
        view.runtime = 59;
        assert_eq!(
            fab_action(&view),
            FabAction::Step {
                energy_cost: FAB_POWER_COST
            }
        );
        view.runtime = 60;
        assert_eq!(
            fab_action(&view),
            FabAction::Produce {
                drop: ItemCount::new("minecraft:rotten_flesh", 64)
            }
        );
    }

    #[test]
    fn the_fabricator_waits_without_power_room_or_redstone() {
        let mut view = fabricator();
        view.energy = 255;
        assert_eq!(fab_action(&view), FabAction::Idle(FailState::Energy));
        let mut view = fabricator();
        view.runtime = 60;
        view.output_room = false;
        assert_eq!(fab_action(&view), FabAction::Idle(FailState::Output));
        let mut view = fabricator();
        view.powered = false;
        assert_eq!(fab_action(&view), FabAction::Idle(FailState::Redstone));
    }

    #[test]
    fn the_second_drop_is_the_selected_one() {
        let mut view = fabricator();
        view.selection = 1;
        view.runtime = 60;
        assert_eq!(
            fab_action(&view),
            FabAction::Produce {
                drop: ItemCount::new("minecraft:iron_ingot", 8)
            }
        );
    }

    #[test]
    fn the_zombie_model_carries_upstreams_table() {
        let zombie = model("hostilenetworks:zombie").expect("zombie is carried");
        assert_eq!(zombie.sim_cost, 128);
        assert_eq!(zombie.input, "hostilenetworks:prediction_matrix");
        assert_eq!(zombie.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(zombie.fab_drops.len(), 4);
        assert_eq!(
            fab_drop(zombie, 0),
            Some(ItemCount::new("minecraft:rotten_flesh", 64))
        );
        assert_eq!(
            fab_drop(zombie, 3),
            Some(ItemCount::new("minecraft:potato", 16))
        );
        assert_eq!(fab_drop(zombie, 4), None);
        assert!(model("hostilenetworks:nope").is_none());
    }

    #[test]
    fn the_skeleton_model_carries_upstreams_table() {
        let skeleton = model("hostilenetworks:skeleton").expect("skeleton is carried");
        assert_eq!(skeleton.name, "Skeleton");
        assert_eq!(skeleton.sim_cost, 128);
        assert_eq!(skeleton.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            skeleton.base_drop.id,
            "hostilenetworks:overworld_prediction"
        );
        assert_eq!(skeleton.fab_drops.len(), 3);
        assert_eq!(
            fab_drop(skeleton, 0),
            Some(ItemCount::new("minecraft:arrow", 32))
        );
        assert_eq!(
            fab_drop(skeleton, 1),
            Some(ItemCount::new("minecraft:bone", 24))
        );
        assert_eq!(
            fab_drop(skeleton, 2),
            Some(ItemCount::new("minecraft:skeleton_skull", 4))
        );
        assert_eq!(fab_drop(skeleton, 3), None);
    }

    #[test]
    fn the_creeper_model_carries_upstreams_table() {
        let creeper = model("hostilenetworks:creeper").expect("creeper is carried");
        assert_eq!(creeper.name, "Creeper");
        assert_eq!(creeper.sim_cost, 128);
        assert_eq!(creeper.input, "hostilenetworks:prediction_matrix");
        assert_eq!(creeper.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(creeper.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(creeper, 0),
            Some(ItemCount::new("minecraft:gunpowder", 32))
        );
        assert_eq!(
            fab_drop(creeper, 1),
            Some(ItemCount::new("minecraft:creeper_head", 4))
        );
        assert_eq!(fab_drop(creeper, 2), None);
    }

    #[test]
    fn the_spider_model_carries_upstreams_table() {
        let spider = model("hostilenetworks:spider").expect("spider is carried");
        assert_eq!(spider.name, "Spider");
        assert_eq!(spider.sim_cost, 128);
        assert_eq!(spider.input, "hostilenetworks:prediction_matrix");
        assert_eq!(spider.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(spider.fab_drops.len(), 3);
        assert_eq!(
            fab_drop(spider, 0),
            Some(ItemCount::new("minecraft:string", 32))
        );
        assert_eq!(
            fab_drop(spider, 1),
            Some(ItemCount::new("minecraft:spider_eye", 16))
        );
        assert_eq!(
            fab_drop(spider, 2),
            Some(ItemCount::new("minecraft:cobweb", 4))
        );
        assert_eq!(fab_drop(spider, 3), None);
    }

    #[test]
    fn the_drowned_model_carries_upstreams_table() {
        let drowned = model("hostilenetworks:drowned").expect("drowned is carried");
        assert_eq!(drowned.name, "Drowned");
        assert_eq!(drowned.sim_cost, 128);
        assert_eq!(drowned.input, "hostilenetworks:prediction_matrix");
        assert_eq!(drowned.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(drowned.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(drowned, 0),
            Some(ItemCount::new("minecraft:rotten_flesh", 64))
        );
        assert_eq!(
            fab_drop(drowned, 1),
            Some(ItemCount::new("minecraft:copper_ingot", 8))
        );
        assert_eq!(fab_drop(drowned, 2), None);
    }

    #[test]
    fn the_phantom_model_carries_upstreams_table() {
        let phantom = model("hostilenetworks:phantom").expect("phantom is carried");
        assert_eq!(phantom.name, "Phantom");
        assert_eq!(phantom.sim_cost, 128);
        assert_eq!(phantom.input, "hostilenetworks:prediction_matrix");
        assert_eq!(phantom.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(phantom.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(phantom, 0),
            Some(ItemCount::new("minecraft:phantom_membrane", 8))
        );
        assert_eq!(fab_drop(phantom, 1), None);
    }

    #[test]
    fn the_slime_model_carries_upstreams_table() {
        let slime = model("hostilenetworks:slime").expect("slime is carried");
        assert_eq!(slime.name, "Slime");
        assert_eq!(slime.sim_cost, 128);
        assert_eq!(slime.input, "hostilenetworks:prediction_matrix");
        assert_eq!(slime.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(slime.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(slime, 0),
            Some(ItemCount::new("minecraft:slime_ball", 32))
        );
        assert_eq!(
            fab_drop(slime, 1),
            Some(ItemCount::new("minecraft:slime_block", 3))
        );
        assert_eq!(fab_drop(slime, 2), None);
    }

    #[test]
    fn the_cow_model_carries_upstreams_table() {
        let cow = model("hostilenetworks:cow").expect("cow is carried");
        assert_eq!(cow.name, "Cow");
        assert_eq!(cow.sim_cost, 64);
        assert_eq!(cow.input, "hostilenetworks:prediction_matrix");
        assert_eq!(cow.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(cow.fab_drops.len(), 2);
        assert_eq!(fab_drop(cow, 0), Some(ItemCount::new("minecraft:beef", 32)));
        assert_eq!(
            fab_drop(cow, 1),
            Some(ItemCount::new("minecraft:leather", 24))
        );
        assert_eq!(fab_drop(cow, 2), None);
    }

    #[test]
    fn the_mooshroom_model_carries_upstreams_table() {
        let mooshroom = model("hostilenetworks:mooshroom").expect("mooshroom is carried");
        assert_eq!(mooshroom.name, "Mooshroom");
        assert_eq!(mooshroom.sim_cost, 64);
        assert_eq!(mooshroom.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            mooshroom.base_drop.id,
            "hostilenetworks:overworld_prediction"
        );
        assert_eq!(mooshroom.fab_drops.len(), 4);
        assert_eq!(
            fab_drop(mooshroom, 0),
            Some(ItemCount::new("minecraft:beef", 32))
        );
        assert_eq!(
            fab_drop(mooshroom, 1),
            Some(ItemCount::new("minecraft:leather", 24))
        );
        assert_eq!(
            fab_drop(mooshroom, 2),
            Some(ItemCount::new("minecraft:red_mushroom", 16))
        );
        assert_eq!(
            fab_drop(mooshroom, 3),
            Some(ItemCount::new("minecraft:brown_mushroom", 16))
        );
        assert_eq!(fab_drop(mooshroom, 4), None);
    }

    #[test]
    fn the_squid_model_carries_upstreams_table() {
        let squid = model("hostilenetworks:squid").expect("squid is carried");
        assert_eq!(squid.name, "Squid");
        assert_eq!(squid.sim_cost, 32);
        assert_eq!(squid.input, "hostilenetworks:prediction_matrix");
        assert_eq!(squid.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(squid.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(squid, 0),
            Some(ItemCount::new("minecraft:ink_sac", 32))
        );
        assert_eq!(fab_drop(squid, 1), None);
    }

    #[test]
    fn the_glow_squid_model_carries_upstreams_table() {
        let glow_squid = model("hostilenetworks:glow_squid").expect("glow_squid is carried");
        assert_eq!(glow_squid.name, "Glow Squid");
        assert_eq!(glow_squid.sim_cost, 32);
        assert_eq!(glow_squid.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            glow_squid.base_drop.id,
            "hostilenetworks:overworld_prediction"
        );
        assert_eq!(glow_squid.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(glow_squid, 0),
            Some(ItemCount::new("minecraft:glow_ink_sac", 32))
        );
        assert_eq!(fab_drop(glow_squid, 1), None);
    }

    #[test]
    fn the_pig_model_carries_upstreams_table() {
        let pig = model("hostilenetworks:pig").expect("pig is carried");
        assert_eq!(pig.name, "Pig");
        assert_eq!(pig.sim_cost, 64);
        assert_eq!(pig.input, "hostilenetworks:prediction_matrix");
        assert_eq!(pig.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(pig.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(pig, 0),
            Some(ItemCount::new("minecraft:porkchop", 32))
        );
        assert_eq!(fab_drop(pig, 1), None);
    }

    #[test]
    fn the_breeze_model_carries_upstreams_table() {
        let breeze = model("hostilenetworks:breeze").expect("breeze is carried");
        assert_eq!(breeze.name, "Breeze");
        assert_eq!(breeze.sim_cost, 256);
        assert_eq!(breeze.input, "hostilenetworks:prediction_matrix");
        assert_eq!(breeze.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(breeze.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(breeze, 0),
            Some(ItemCount::new("minecraft:breeze_rod", 16))
        );
        assert_eq!(fab_drop(breeze, 1), None);
    }

    #[test]
    fn the_chicken_model_carries_upstreams_table() {
        let chicken = model("hostilenetworks:chicken").expect("chicken is carried");
        assert_eq!(chicken.name, "Chicken");
        assert_eq!(chicken.sim_cost, 64);
        assert_eq!(chicken.input, "hostilenetworks:prediction_matrix");
        assert_eq!(chicken.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(chicken.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(chicken, 0),
            Some(ItemCount::new("minecraft:chicken", 32))
        );
        assert_eq!(
            fab_drop(chicken, 1),
            Some(ItemCount::new("minecraft:feather", 24))
        );
        assert_eq!(fab_drop(chicken, 2), None);
    }

    #[test]
    fn the_cod_model_carries_upstreams_table() {
        let cod = model("hostilenetworks:cod").expect("cod is carried");
        assert_eq!(cod.name, "Cod");
        assert_eq!(cod.sim_cost, 32);
        assert_eq!(cod.input, "hostilenetworks:prediction_matrix");
        assert_eq!(cod.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(cod.fab_drops.len(), 2);
        assert_eq!(fab_drop(cod, 0), Some(ItemCount::new("minecraft:cod", 32)));
        assert_eq!(
            fab_drop(cod, 1),
            Some(ItemCount::new("minecraft:bone_meal", 2))
        );
        assert_eq!(fab_drop(cod, 2), None);
    }

    #[test]
    fn the_witch_model_carries_upstreams_table() {
        let witch = model("hostilenetworks:witch").expect("witch is carried");
        assert_eq!(witch.name, "Witch");
        assert_eq!(witch.sim_cost, 256);
        assert_eq!(witch.input, "hostilenetworks:prediction_matrix");
        assert_eq!(witch.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(witch.fab_drops.len(), 6);
        assert_eq!(
            fab_drop(witch, 0),
            Some(ItemCount::new("minecraft:redstone", 16))
        );
        assert_eq!(
            fab_drop(witch, 1),
            Some(ItemCount::new("minecraft:glowstone_dust", 16))
        );
        assert_eq!(
            fab_drop(witch, 2),
            Some(ItemCount::new("minecraft:sugar", 32))
        );
        assert_eq!(
            fab_drop(witch, 3),
            Some(ItemCount::new("minecraft:stick", 32))
        );
        assert_eq!(
            fab_drop(witch, 4),
            Some(ItemCount::new("minecraft:spider_eye", 16))
        );
        assert_eq!(
            fab_drop(witch, 5),
            Some(ItemCount::new("minecraft:glass_bottle", 16))
        );
        assert_eq!(fab_drop(witch, 6), None);
    }

    #[test]
    fn the_snow_golem_model_carries_upstreams_table() {
        let snow_golem = model("hostilenetworks:snow_golem").expect("snow_golem is carried");
        assert_eq!(snow_golem.name, "Snow Golem");
        assert_eq!(snow_golem.sim_cost, 64);
        assert_eq!(snow_golem.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            snow_golem.base_drop.id,
            "hostilenetworks:overworld_prediction"
        );
        assert_eq!(snow_golem.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(snow_golem, 0),
            Some(ItemCount::new("minecraft:snowball", 32))
        );
        assert_eq!(fab_drop(snow_golem, 1), None);
    }

    #[test]
    fn the_iron_golem_model_carries_upstreams_table() {
        let iron_golem = model("hostilenetworks:iron_golem").expect("iron_golem is carried");
        assert_eq!(iron_golem.name, "Iron Golem");
        assert_eq!(iron_golem.sim_cost, 1024);
        assert_eq!(iron_golem.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            iron_golem.base_drop.id,
            "hostilenetworks:overworld_prediction"
        );
        assert_eq!(iron_golem.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(iron_golem, 0),
            Some(ItemCount::new("minecraft:iron_ingot", 32))
        );
        assert_eq!(
            fab_drop(iron_golem, 1),
            Some(ItemCount::new("minecraft:poppy", 24))
        );
        assert_eq!(fab_drop(iron_golem, 2), None);
    }

    #[test]
    fn the_evoker_model_carries_upstreams_table() {
        let evoker = model("hostilenetworks:evoker").expect("evoker is carried");
        assert_eq!(evoker.name, "Evoker");
        assert_eq!(evoker.sim_cost, 1024);
        assert_eq!(evoker.input, "hostilenetworks:prediction_matrix");
        assert_eq!(evoker.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(evoker.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(evoker, 0),
            Some(ItemCount::new("minecraft:totem_of_undying", 2))
        );
        assert_eq!(
            fab_drop(evoker, 1),
            Some(ItemCount::new("minecraft:emerald", 16))
        );
        assert_eq!(fab_drop(evoker, 2), None);
    }

    #[test]
    fn the_vindicator_model_carries_upstreams_table() {
        let vindicator = model("hostilenetworks:vindicator").expect("vindicator is carried");
        assert_eq!(vindicator.name, "Vindicator");
        assert_eq!(vindicator.sim_cost, 512);
        assert_eq!(vindicator.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            vindicator.base_drop.id,
            "hostilenetworks:overworld_prediction"
        );
        assert_eq!(vindicator.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(vindicator, 0),
            Some(ItemCount::new("minecraft:emerald", 8))
        );
        assert_eq!(
            fab_drop(vindicator, 1),
            Some(ItemCount::new("minecraft:iron_axe", 1))
        );
        assert_eq!(fab_drop(vindicator, 2), None);
    }

    #[test]
    fn the_polar_bear_model_carries_upstreams_table() {
        let polar_bear = model("hostilenetworks:polar_bear").expect("polar_bear is carried");
        assert_eq!(polar_bear.name, "Polar Bear");
        assert_eq!(polar_bear.sim_cost, 64);
        assert_eq!(polar_bear.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            polar_bear.base_drop.id,
            "hostilenetworks:overworld_prediction"
        );
        assert_eq!(polar_bear.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(polar_bear, 0),
            Some(ItemCount::new("minecraft:cod", 32))
        );
        assert_eq!(
            fab_drop(polar_bear, 1),
            Some(ItemCount::new("minecraft:salmon", 8))
        );
        assert_eq!(fab_drop(polar_bear, 2), None);
    }

    #[test]
    fn the_guardian_model_carries_upstreams_table() {
        let guardian = model("hostilenetworks:guardian").expect("guardian is carried");
        assert_eq!(guardian.name, "Guardian");
        assert_eq!(guardian.sim_cost, 256);
        assert_eq!(guardian.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            guardian.base_drop.id,
            "hostilenetworks:overworld_prediction"
        );
        assert_eq!(guardian.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(guardian, 0),
            Some(ItemCount::new("minecraft:cod", 24))
        );
        assert_eq!(
            fab_drop(guardian, 1),
            Some(ItemCount::new("minecraft:prismarine_crystals", 16))
        );
        assert_eq!(fab_drop(guardian, 2), None);
    }

    #[test]
    fn the_elder_guardian_model_carries_upstreams_table() {
        let elder_guardian =
            model("hostilenetworks:elder_guardian").expect("elder_guardian is carried");
        assert_eq!(elder_guardian.name, "Elder Guardian");
        assert_eq!(elder_guardian.sim_cost, 1024);
        assert_eq!(elder_guardian.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            elder_guardian.base_drop.id,
            "hostilenetworks:overworld_prediction"
        );
        assert_eq!(elder_guardian.fab_drops.len(), 7);
        assert_eq!(
            fab_drop(elder_guardian, 0),
            Some(ItemCount::new("minecraft:cod", 16))
        );
        assert_eq!(
            fab_drop(elder_guardian, 1),
            Some(ItemCount::new("minecraft:salmon", 2))
        );
        assert_eq!(
            fab_drop(elder_guardian, 2),
            Some(ItemCount::new("minecraft:pufferfish", 2))
        );
        assert_eq!(
            fab_drop(elder_guardian, 3),
            Some(ItemCount::new("minecraft:tropical_fish", 2))
        );
        assert_eq!(
            fab_drop(elder_guardian, 4),
            Some(ItemCount::new("minecraft:prismarine_crystals", 8))
        );
        assert_eq!(
            fab_drop(elder_guardian, 5),
            Some(ItemCount::new("minecraft:prismarine_shard", 24))
        );
        assert_eq!(
            fab_drop(elder_guardian, 6),
            Some(ItemCount::new("minecraft:wet_sponge", 32))
        );
        assert_eq!(fab_drop(elder_guardian, 7), None);
    }

    #[test]
    fn the_rabbit_model_carries_upstreams_table() {
        let rabbit = model("hostilenetworks:rabbit").expect("rabbit is carried");
        assert_eq!(rabbit.name, "Rabbit");
        assert_eq!(rabbit.sim_cost, 64);
        assert_eq!(rabbit.input, "hostilenetworks:prediction_matrix");
        assert_eq!(rabbit.base_drop.id, "hostilenetworks:overworld_prediction");
        assert_eq!(rabbit.fab_drops.len(), 3);
        assert_eq!(
            fab_drop(rabbit, 0),
            Some(ItemCount::new("minecraft:rabbit_hide", 32))
        );
        assert_eq!(
            fab_drop(rabbit, 1),
            Some(ItemCount::new("minecraft:rabbit", 32))
        );
        assert_eq!(
            fab_drop(rabbit, 2),
            Some(ItemCount::new("minecraft:rabbit_foot", 8))
        );
        assert_eq!(fab_drop(rabbit, 3), None);
    }

    #[test]
    fn the_blaze_model_carries_upstreams_table() {
        let blaze = model("hostilenetworks:blaze").expect("blaze is carried");
        assert_eq!(blaze.name, "Blaze");
        assert_eq!(blaze.sim_cost, 256);
        assert_eq!(blaze.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            blaze.base_drop,
            ItemCount::new("hostilenetworks:nether_prediction", 1)
        );
        assert_eq!(blaze.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(blaze, 0),
            Some(ItemCount::new("minecraft:blaze_rod", 16))
        );
        assert_eq!(fab_drop(blaze, 1), None);
    }

    #[test]
    fn the_magma_cube_model_carries_upstreams_table() {
        let magma_cube = model("hostilenetworks:magma_cube").expect("magma_cube is carried");
        assert_eq!(magma_cube.name, "Magma Cube");
        assert_eq!(magma_cube.sim_cost, 256);
        assert_eq!(magma_cube.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            magma_cube.base_drop,
            ItemCount::new("hostilenetworks:nether_prediction", 1)
        );
        assert_eq!(magma_cube.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(magma_cube, 0),
            Some(ItemCount::new("minecraft:magma_cream", 32))
        );
        assert_eq!(fab_drop(magma_cube, 1), None);
    }

    #[test]
    fn the_ghast_model_carries_upstreams_table() {
        let ghast = model("hostilenetworks:ghast").expect("ghast is carried");
        assert_eq!(ghast.name, "Ghast");
        assert_eq!(ghast.sim_cost, 256);
        assert_eq!(ghast.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            ghast.base_drop,
            ItemCount::new("hostilenetworks:nether_prediction", 1)
        );
        assert_eq!(ghast.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(ghast, 0),
            Some(ItemCount::new("minecraft:ghast_tear", 16))
        );
        assert_eq!(
            fab_drop(ghast, 1),
            Some(ItemCount::new("minecraft:gunpowder", 32))
        );
        assert_eq!(fab_drop(ghast, 2), None);
    }

    #[test]
    fn the_shulker_model_carries_upstreams_table() {
        let shulker = model("hostilenetworks:shulker").expect("shulker is carried");
        assert_eq!(shulker.name, "Shulker");
        assert_eq!(shulker.sim_cost, 512);
        assert_eq!(shulker.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            shulker.base_drop,
            ItemCount::new("hostilenetworks:end_prediction", 1)
        );
        assert_eq!(shulker.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(shulker, 0),
            Some(ItemCount::new("minecraft:shulker_shell", 8))
        );
        assert_eq!(
            fab_drop(shulker, 1),
            Some(ItemCount::new("minecraft:end_rod", 4))
        );
        assert_eq!(fab_drop(shulker, 2), None);
    }

    #[test]
    fn the_wither_skeleton_model_carries_upstreams_table() {
        let wither_skeleton =
            model("hostilenetworks:wither_skeleton").expect("wither_skeleton is carried");
        assert_eq!(wither_skeleton.name, "Wither Skeleton");
        assert_eq!(wither_skeleton.sim_cost, 768);
        assert_eq!(wither_skeleton.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            wither_skeleton.base_drop,
            ItemCount::new("hostilenetworks:nether_prediction", 1)
        );
        assert_eq!(wither_skeleton.fab_drops.len(), 3);
        assert_eq!(
            fab_drop(wither_skeleton, 0),
            Some(ItemCount::new("minecraft:bone", 24))
        );
        assert_eq!(
            fab_drop(wither_skeleton, 1),
            Some(ItemCount::new("minecraft:coal", 32))
        );
        assert_eq!(
            fab_drop(wither_skeleton, 2),
            Some(ItemCount::new("minecraft:wither_skeleton_skull", 3))
        );
        assert_eq!(fab_drop(wither_skeleton, 3), None);
    }

    #[test]
    fn the_wither_model_carries_upstreams_table() {
        let wither = model("hostilenetworks:wither").expect("wither is carried");
        assert_eq!(wither.name, "Wither");
        assert_eq!(wither.sim_cost, 2560);
        assert_eq!(wither.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            wither.base_drop,
            ItemCount::new("hostilenetworks:end_prediction", 1)
        );
        assert_eq!(wither.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(wither, 0),
            Some(ItemCount::new("minecraft:nether_star", 1))
        );
        assert_eq!(fab_drop(wither, 1), None);
    }

    #[test]
    fn the_enderman_model_carries_upstreams_table() {
        let enderman = model("hostilenetworks:enderman").expect("enderman is carried");
        assert_eq!(enderman.name, "Enderman");
        assert_eq!(enderman.sim_cost, 512);
        assert_eq!(enderman.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            enderman.base_drop,
            ItemCount::new("hostilenetworks:end_prediction", 1)
        );
        assert_eq!(enderman.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(enderman, 0),
            Some(ItemCount::new("minecraft:ender_pearl", 16))
        );
        assert_eq!(
            fab_drop(enderman, 1),
            Some(ItemCount::new("minecraft:end_crystal", 1))
        );
        assert_eq!(fab_drop(enderman, 2), None);
    }

    #[test]
    fn the_ender_dragon_model_carries_upstreams_table() {
        let ender_dragon = model("hostilenetworks:ender_dragon").expect("ender_dragon is carried");
        assert_eq!(ender_dragon.name, "Ender Dragon");
        assert_eq!(ender_dragon.sim_cost, 4096);
        assert_eq!(ender_dragon.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            ender_dragon.base_drop,
            ItemCount::new("hostilenetworks:end_prediction", 1)
        );
        assert_eq!(ender_dragon.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(ender_dragon, 0),
            Some(ItemCount::new("minecraft:dragon_breath", 16))
        );
        assert_eq!(
            fab_drop(ender_dragon, 1),
            Some(ItemCount::new("minecraft:dragon_egg", 1))
        );
        assert_eq!(fab_drop(ender_dragon, 2), None);
    }

    #[test]
    fn the_warden_model_carries_upstreams_table() {
        let warden = model("hostilenetworks:warden").expect("warden is carried");
        assert_eq!(warden.name, "Warden");
        assert_eq!(warden.sim_cost, 2560);
        assert_eq!(warden.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            warden.base_drop,
            ItemCount::new("hostilenetworks:end_prediction", 1)
        );
        assert_eq!(warden.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(warden, 0),
            Some(ItemCount::new("minecraft:echo_shard", 2))
        );
        assert_eq!(
            fab_drop(warden, 1),
            Some(ItemCount::new("minecraft:sculk_catalyst", 4))
        );
        assert_eq!(fab_drop(warden, 2), None);
    }

    #[test]
    fn the_zombified_piglin_model_carries_upstreams_table() {
        let zombified_piglin =
            model("hostilenetworks:zombified_piglin").expect("zombified_piglin is carried");
        assert_eq!(zombified_piglin.name, "Zombified Piglin");
        assert_eq!(zombified_piglin.sim_cost, 256);
        assert_eq!(zombified_piglin.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            zombified_piglin.base_drop,
            ItemCount::new("hostilenetworks:nether_prediction", 1)
        );
        assert_eq!(zombified_piglin.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(zombified_piglin, 0),
            Some(ItemCount::new("minecraft:rotten_flesh", 64))
        );
        assert_eq!(
            fab_drop(zombified_piglin, 1),
            Some(ItemCount::new("minecraft:gold_ingot", 8))
        );
        assert_eq!(fab_drop(zombified_piglin, 2), None);
    }

    #[test]
    fn the_hoglin_model_carries_upstreams_table() {
        let hoglin = model("hostilenetworks:hoglin").expect("hoglin is carried");
        assert_eq!(hoglin.name, "Hoglin");
        assert_eq!(hoglin.sim_cost, 256);
        assert_eq!(hoglin.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            hoglin.base_drop,
            ItemCount::new("hostilenetworks:nether_prediction", 1)
        );
        assert_eq!(hoglin.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(hoglin, 0),
            Some(ItemCount::new("minecraft:porkchop", 32))
        );
        assert_eq!(
            fab_drop(hoglin, 1),
            Some(ItemCount::new("minecraft:leather", 16))
        );
        assert_eq!(fab_drop(hoglin, 2), None);
    }

    #[test]
    fn the_sheep_model_carries_upstreams_table() {
        let sheep = model("hostilenetworks:sheep").expect("sheep is carried");
        assert_eq!(sheep.name, "Sheep");
        assert_eq!(sheep.sim_cost, 64);
        assert_eq!(sheep.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            sheep.base_drop,
            ItemCount::new("hostilenetworks:overworld_prediction", 1)
        );
        assert_eq!(sheep.fab_drops.len(), 17);
        // The jar's table order: the sixteen dyed wools, then mutton. The
        // potionsmaster:bezoar row is optional upstream and is not carried.
        let rows = [
            "minecraft:white_wool",
            "minecraft:orange_wool",
            "minecraft:magenta_wool",
            "minecraft:light_blue_wool",
            "minecraft:yellow_wool",
            "minecraft:lime_wool",
            "minecraft:pink_wool",
            "minecraft:gray_wool",
            "minecraft:light_gray_wool",
            "minecraft:cyan_wool",
            "minecraft:purple_wool",
            "minecraft:blue_wool",
            "minecraft:brown_wool",
            "minecraft:green_wool",
            "minecraft:red_wool",
            "minecraft:black_wool",
            "minecraft:mutton",
        ];
        for (row, id) in rows.iter().enumerate() {
            assert_eq!(fab_drop(sheep, row as i32), Some(ItemCount::new(id, 32)));
        }
        assert_eq!(fab_drop(sheep, 17), None);
    }

    #[test]
    fn the_coal_ore_model_carries_upstreams_table() {
        let coal_ore = model("hostilenetworks:coal_ore").expect("coal_ore is carried");
        assert_eq!(coal_ore.name, "Coal Ore");
        assert_eq!(coal_ore.sim_cost, 256);
        assert_eq!(coal_ore.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            coal_ore.base_drop,
            ItemCount::new("minecraft:cobblestone", 1)
        );
        assert_eq!(coal_ore.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(coal_ore, 0),
            Some(ItemCount::new("minecraft:coal", 16))
        );
        assert_eq!(fab_drop(coal_ore, 1), None);
    }

    #[test]
    fn the_copper_ore_model_carries_upstreams_table() {
        let copper_ore = model("hostilenetworks:copper_ore").expect("copper_ore is carried");
        assert_eq!(copper_ore.name, "Copper Ore");
        assert_eq!(copper_ore.sim_cost, 256);
        assert_eq!(copper_ore.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            copper_ore.base_drop,
            ItemCount::new("minecraft:cobblestone", 1)
        );
        assert_eq!(copper_ore.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(copper_ore, 0),
            Some(ItemCount::new("minecraft:raw_copper", 16))
        );
        assert_eq!(fab_drop(copper_ore, 1), None);
    }

    #[test]
    fn the_diamond_ore_model_carries_upstreams_table() {
        let diamond_ore = model("hostilenetworks:diamond_ore").expect("diamond_ore is carried");
        assert_eq!(diamond_ore.name, "Diamond Ore");
        assert_eq!(diamond_ore.sim_cost, 256);
        assert_eq!(diamond_ore.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            diamond_ore.base_drop,
            ItemCount::new("minecraft:cobblestone", 1)
        );
        assert_eq!(diamond_ore.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(diamond_ore, 0),
            Some(ItemCount::new("minecraft:diamond", 6))
        );
        assert_eq!(fab_drop(diamond_ore, 1), None);
    }

    #[test]
    fn the_emerald_ore_model_carries_upstreams_table() {
        let emerald_ore = model("hostilenetworks:emerald_ore").expect("emerald_ore is carried");
        assert_eq!(emerald_ore.name, "Emerald Ore");
        assert_eq!(emerald_ore.sim_cost, 256);
        assert_eq!(emerald_ore.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            emerald_ore.base_drop,
            ItemCount::new("minecraft:cobblestone", 1)
        );
        assert_eq!(emerald_ore.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(emerald_ore, 0),
            Some(ItemCount::new("minecraft:emerald", 6))
        );
        assert_eq!(fab_drop(emerald_ore, 1), None);
    }

    #[test]
    fn the_gold_ore_model_carries_upstreams_table() {
        let gold_ore = model("hostilenetworks:gold_ore").expect("gold_ore is carried");
        assert_eq!(gold_ore.name, "Gold Ore");
        assert_eq!(gold_ore.sim_cost, 256);
        assert_eq!(gold_ore.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            gold_ore.base_drop,
            ItemCount::new("minecraft:cobblestone", 1)
        );
        assert_eq!(gold_ore.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(gold_ore, 0),
            Some(ItemCount::new("minecraft:raw_gold", 12))
        );
        assert_eq!(fab_drop(gold_ore, 1), None);
    }

    #[test]
    fn the_iron_ore_model_carries_upstreams_table() {
        let iron_ore = model("hostilenetworks:iron_ore").expect("iron_ore is carried");
        assert_eq!(iron_ore.name, "Iron Ore");
        assert_eq!(iron_ore.sim_cost, 256);
        assert_eq!(iron_ore.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            iron_ore.base_drop,
            ItemCount::new("minecraft:cobblestone", 1)
        );
        assert_eq!(iron_ore.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(iron_ore, 0),
            Some(ItemCount::new("minecraft:raw_iron", 12))
        );
        assert_eq!(fab_drop(iron_ore, 1), None);
    }

    #[test]
    fn the_lapis_ore_model_carries_upstreams_table() {
        let lapis_ore = model("hostilenetworks:lapis_ore").expect("lapis_ore is carried");
        assert_eq!(lapis_ore.name, "Lapis Ore");
        assert_eq!(lapis_ore.sim_cost, 256);
        assert_eq!(lapis_ore.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            lapis_ore.base_drop,
            ItemCount::new("minecraft:cobblestone", 1)
        );
        assert_eq!(lapis_ore.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(lapis_ore, 0),
            Some(ItemCount::new("minecraft:lapis_lazuli", 16))
        );
        assert_eq!(fab_drop(lapis_ore, 1), None);
    }

    #[test]
    fn the_nether_quartz_ore_model_carries_upstreams_table() {
        let nether_quartz_ore =
            model("hostilenetworks:nether_quartz_ore").expect("nether_quartz_ore is carried");
        assert_eq!(nether_quartz_ore.name, "Nether Quartz Ore");
        assert_eq!(nether_quartz_ore.sim_cost, 256);
        assert_eq!(nether_quartz_ore.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            nether_quartz_ore.base_drop,
            ItemCount::new("minecraft:netherrack", 1)
        );
        assert_eq!(nether_quartz_ore.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(nether_quartz_ore, 0),
            Some(ItemCount::new("minecraft:quartz", 12))
        );
        assert_eq!(fab_drop(nether_quartz_ore, 1), None);
    }

    #[test]
    fn the_redstone_ore_model_carries_upstreams_table() {
        let redstone_ore = model("hostilenetworks:redstone_ore").expect("redstone_ore is carried");
        assert_eq!(redstone_ore.name, "Redstone Ore");
        assert_eq!(redstone_ore.sim_cost, 256);
        assert_eq!(redstone_ore.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            redstone_ore.base_drop,
            ItemCount::new("minecraft:cobblestone", 1)
        );
        assert_eq!(redstone_ore.fab_drops.len(), 3);
        assert_eq!(
            fab_drop(redstone_ore, 0),
            Some(ItemCount::new("minecraft:redstone", 16))
        );
        assert_eq!(
            fab_drop(redstone_ore, 1),
            Some(ItemCount::new("minecraft:repeater", 4))
        );
        assert_eq!(
            fab_drop(redstone_ore, 2),
            Some(ItemCount::new("minecraft:comparator", 4))
        );
        assert_eq!(fab_drop(redstone_ore, 3), None);
    }

    #[test]
    fn the_wraith_model_carries_upstreams_table() {
        let wraith = model("hostilenetworks:wraith").expect("wraith is carried");
        assert_eq!(wraith.name, "Wraith");
        assert_eq!(wraith.sim_cost, 512);
        assert_eq!(wraith.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            wraith.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        assert_eq!(wraith.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(wraith, 0),
            Some(ItemCount::new("minecraft:glowstone_dust", 32))
        );
        assert_eq!(fab_drop(wraith, 1), None);
    }

    #[test]
    fn the_fire_beetle_model_carries_upstreams_table() {
        let fire_beetle = model("hostilenetworks:fire_beetle").expect("fire_beetle is carried");
        assert_eq!(fire_beetle.name, "Fire Beetle");
        assert_eq!(fire_beetle.sim_cost, 512);
        assert_eq!(fire_beetle.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            fire_beetle.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        assert_eq!(fire_beetle.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(fire_beetle, 0),
            Some(ItemCount::new("minecraft:gunpowder", 32))
        );
        assert_eq!(fab_drop(fire_beetle, 1), None);
    }

    #[test]
    fn the_kobold_model_carries_upstreams_table() {
        let kobold = model("hostilenetworks:kobold").expect("kobold is carried");
        assert_eq!(kobold.name, "Kobold");
        assert_eq!(kobold.sim_cost, 512);
        assert_eq!(kobold.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            kobold.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        assert_eq!(kobold.fab_drops.len(), 3);
        assert_eq!(
            fab_drop(kobold, 0),
            Some(ItemCount::new("minecraft:wheat", 32))
        );
        assert_eq!(
            fab_drop(kobold, 1),
            Some(ItemCount::new("minecraft:gold_nugget", 16))
        );
        assert_eq!(
            fab_drop(kobold, 2),
            Some(ItemCount::new("minecraft:candle", 8))
        );
        assert_eq!(fab_drop(kobold, 3), None);
    }

    #[test]
    fn the_redcap_model_carries_upstreams_table() {
        let redcap = model("hostilenetworks:redcap").expect("redcap is carried");
        assert_eq!(redcap.name, "Redcap");
        assert_eq!(redcap.sim_cost, 512);
        assert_eq!(redcap.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            redcap.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        assert_eq!(redcap.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(redcap, 0),
            Some(ItemCount::new("minecraft:coal", 32))
        );
        assert_eq!(
            fab_drop(redcap, 1),
            Some(ItemCount::new("minecraft:iron_pickaxe", 1))
        );
        assert_eq!(fab_drop(redcap, 2), None);
    }

    #[test]
    fn the_stable_ice_core_model_carries_upstreams_table() {
        let stable_ice_core =
            model("hostilenetworks:stable_ice_core").expect("stable_ice_core is carried");
        assert_eq!(stable_ice_core.name, "Twilight Ice Elemental");
        assert_eq!(stable_ice_core.sim_cost, 256);
        assert_eq!(stable_ice_core.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            stable_ice_core.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        assert_eq!(stable_ice_core.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(stable_ice_core, 0),
            Some(ItemCount::new("minecraft:snowball", 32))
        );
        assert_eq!(
            fab_drop(stable_ice_core, 1),
            Some(ItemCount::new("minecraft:ice", 8))
        );
        assert_eq!(fab_drop(stable_ice_core, 2), None);
    }

    #[test]
    fn the_deer_model_carries_upstreams_table() {
        let deer = model("hostilenetworks:deer").expect("deer is carried");
        assert_eq!(deer.name, "Deer");
        assert_eq!(deer.sim_cost, 128);
        assert_eq!(deer.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            deer.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // The jar's row 0 is `twilightforest:raw_venison` (not in this world) and row 1
        // is vanilla leather; the three optional rows are excluded, so two remain.
        assert_eq!(deer.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(deer, 0),
            Some(ItemCount::new("twilightforest:raw_venison", 32))
        );
        assert_eq!(
            fab_drop(deer, 1),
            Some(ItemCount::new("minecraft:leather", 24))
        );
        assert_eq!(fab_drop(deer, 2), None);
    }

    #[test]
    fn the_death_tome_model_carries_upstreams_table() {
        let death_tome = model("hostilenetworks:death_tome").expect("death_tome is carried");
        assert_eq!(death_tome.name, "Death Tome");
        assert_eq!(death_tome.sim_cost, 256);
        assert_eq!(death_tome.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            death_tome.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // Rows 0-2 are vanilla (paper, book, writable book); row 3 is
        // `twilightforest:magic_map_focus`, not an item in this world: the row is
        // carried as data and the fabricator consumes the prediction writing
        // nothing, never a ghost item.
        assert_eq!(death_tome.fab_drops.len(), 4);
        assert_eq!(
            fab_drop(death_tome, 0),
            Some(ItemCount::new("minecraft:paper", 32))
        );
        assert_eq!(
            fab_drop(death_tome, 1),
            Some(ItemCount::new("minecraft:book", 16))
        );
        assert_eq!(
            fab_drop(death_tome, 2),
            Some(ItemCount::new("minecraft:writable_book", 4))
        );
        assert_eq!(
            fab_drop(death_tome, 3),
            Some(ItemCount::new("twilightforest:magic_map_focus", 1))
        );
        assert_eq!(fab_drop(death_tome, 4), None);
    }

    #[test]
    fn the_skeleton_druid_model_carries_upstreams_table() {
        let skeleton_druid =
            model("hostilenetworks:skeleton_druid").expect("skeleton_druid is carried");
        assert_eq!(skeleton_druid.name, "Skeleton Druid");
        assert_eq!(skeleton_druid.sim_cost, 512);
        assert_eq!(skeleton_druid.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            skeleton_druid.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // Row 0 is `twilightforest:torchberries`, not an item in this world: the row is
        // carried as data and the fabricator consumes the prediction writing nothing,
        // never a ghost item. Rows 1-2 are vanilla bone and skeleton skull; the
        // optional `reliquary:rib_bone` is excluded.
        assert_eq!(skeleton_druid.fab_drops.len(), 3);
        assert_eq!(
            fab_drop(skeleton_druid, 0),
            Some(ItemCount::new("twilightforest:torchberries", 32))
        );
        assert_eq!(
            fab_drop(skeleton_druid, 1),
            Some(ItemCount::new("minecraft:bone", 32))
        );
        assert_eq!(
            fab_drop(skeleton_druid, 2),
            Some(ItemCount::new("minecraft:skeleton_skull", 4))
        );
        assert_eq!(fab_drop(skeleton_druid, 3), None);
    }

    #[test]
    fn the_carminite_golem_model_carries_upstreams_table() {
        let carminite_golem =
            model("hostilenetworks:carminite_golem").expect("carminite_golem is carried");
        assert_eq!(carminite_golem.name, "Carminite Golem");
        assert_eq!(carminite_golem.sim_cost, 512);
        assert_eq!(carminite_golem.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            carminite_golem.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // Row 0 is `twilightforest:towerwood`, not an item in this world: the row is
        // carried as data and the fabricator consumes the prediction writing nothing,
        // never a ghost item. Row 1 is a vanilla iron ingot.
        assert_eq!(carminite_golem.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(carminite_golem, 0),
            Some(ItemCount::new("twilightforest:towerwood", 32))
        );
        assert_eq!(
            fab_drop(carminite_golem, 1),
            Some(ItemCount::new("minecraft:iron_ingot", 16))
        );
        assert_eq!(fab_drop(carminite_golem, 2), None);
    }

    #[test]
    fn the_helmet_crab_model_carries_upstreams_table() {
        let helmet_crab = model("hostilenetworks:helmet_crab").expect("helmet_crab is carried");
        assert_eq!(helmet_crab.name, "Helmet Crab");
        assert_eq!(helmet_crab.sim_cost, 512);
        assert_eq!(helmet_crab.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            helmet_crab.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // Row 0 is `twilightforest:armor_shard`, not an item in this world: the row is
        // carried as data and the fabricator consumes the prediction writing nothing,
        // never a ghost item. Row 1 is vanilla cod.
        assert_eq!(helmet_crab.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(helmet_crab, 0),
            Some(ItemCount::new("twilightforest:armor_shard", 8))
        );
        assert_eq!(
            fab_drop(helmet_crab, 1),
            Some(ItemCount::new("minecraft:cod", 24))
        );
        assert_eq!(fab_drop(helmet_crab, 2), None);
    }

    #[test]
    fn the_snow_queen_model_carries_upstreams_table() {
        let snow_queen = model("hostilenetworks:snow_queen").expect("snow_queen is carried");
        assert_eq!(snow_queen.name, "Snow Queen");
        assert_eq!(snow_queen.sim_cost, 4096);
        assert_eq!(snow_queen.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            snow_queen.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // Rows 2-3 are `twilightforest` items this world does not have: carried as
        // data, the fabricator consumes the prediction writing nothing, never a
        // ghost item. Rows 0-1 are vanilla snowball and packed ice.
        assert_eq!(snow_queen.fab_drops.len(), 4);
        assert_eq!(
            fab_drop(snow_queen, 0),
            Some(ItemCount::new("minecraft:snowball", 32))
        );
        assert_eq!(
            fab_drop(snow_queen, 1),
            Some(ItemCount::new("minecraft:packed_ice", 24))
        );
        assert_eq!(
            fab_drop(snow_queen, 2),
            Some(ItemCount::new("twilightforest:snow_queen_trophy", 4))
        );
        assert_eq!(
            fab_drop(snow_queen, 3),
            Some(ItemCount::new("twilightforest:triple_bow", 1))
        );
        assert_eq!(fab_drop(snow_queen, 4), None);
    }

    #[test]
    fn the_lich_model_carries_upstreams_table() {
        let lich = model("hostilenetworks:lich").expect("lich is carried");
        assert_eq!(lich.name, "Lich");
        assert_eq!(lich.sim_cost, 1024);
        assert_eq!(lich.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            lich.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // Rows 0 and 3-6 are `twilightforest` items this world does not have: carried
        // as data, the fabricator consumes the prediction writing nothing, never a
        // ghost item. Rows 1-2 are vanilla ender pearl and bone.
        assert_eq!(lich.fab_drops.len(), 7);
        assert_eq!(
            fab_drop(lich, 0),
            Some(ItemCount::new("twilightforest:lich_trophy", 4))
        );
        assert_eq!(
            fab_drop(lich, 1),
            Some(ItemCount::new("minecraft:ender_pearl", 24))
        );
        assert_eq!(
            fab_drop(lich, 2),
            Some(ItemCount::new("minecraft:bone", 32))
        );
        assert_eq!(
            fab_drop(lich, 3),
            Some(ItemCount::new("twilightforest:lifedrain_scepter", 1))
        );
        assert_eq!(
            fab_drop(lich, 4),
            Some(ItemCount::new("twilightforest:fortification_scepter", 1))
        );
        assert_eq!(
            fab_drop(lich, 5),
            Some(ItemCount::new("twilightforest:zombie_scepter", 1))
        );
        assert_eq!(
            fab_drop(lich, 6),
            Some(ItemCount::new("twilightforest:twilight_scepter", 1))
        );
        assert_eq!(fab_drop(lich, 7), None);
    }

    #[test]
    fn the_hydra_model_carries_upstreams_table() {
        let hydra = model("hostilenetworks:hydra").expect("hydra is carried");
        assert_eq!(hydra.name, "Hydra");
        assert_eq!(hydra.sim_cost, 2560);
        assert_eq!(hydra.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            hydra.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // All three rows are `twilightforest` items this world does not have:
        // carried as data, the fabricator consumes the prediction writing
        // nothing, never a ghost item.
        assert_eq!(hydra.fab_drops.len(), 3);
        assert_eq!(
            fab_drop(hydra, 0),
            Some(ItemCount::new("twilightforest:hydra_trophy", 4))
        );
        assert_eq!(
            fab_drop(hydra, 1),
            Some(ItemCount::new("twilightforest:hydra_chop", 24))
        );
        assert_eq!(
            fab_drop(hydra, 2),
            Some(ItemCount::new("twilightforest:fiery_blood", 16))
        );
        assert_eq!(fab_drop(hydra, 3), None);
    }

    #[test]
    fn the_yeti_model_carries_upstreams_table() {
        let yeti = model("hostilenetworks:yeti").expect("yeti is carried");
        assert_eq!(yeti.name, "Yeti");
        assert_eq!(yeti.sim_cost, 1024);
        assert_eq!(yeti.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            yeti.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // The one row is a `twilightforest` item this world does not have:
        // carried as data, the fabricator consumes the prediction writing
        // nothing, never a ghost item.
        assert_eq!(yeti.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(yeti, 0),
            Some(ItemCount::new("twilightforest:arctic_fur", 32))
        );
        assert_eq!(fab_drop(yeti, 1), None);
    }

    #[test]
    fn the_raven_model_carries_upstreams_table() {
        let raven = model("hostilenetworks:raven").expect("raven is carried");
        assert_eq!(raven.name, "Raven");
        assert_eq!(raven.sim_cost, 256);
        assert_eq!(raven.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            raven.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // The one row is a `twilightforest` item this world does not have:
        // carried as data, the fabricator consumes the prediction writing
        // nothing, never a ghost item.
        assert_eq!(raven.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(raven, 0),
            Some(ItemCount::new("twilightforest:raven_feather", 16))
        );
        assert_eq!(fab_drop(raven, 1), None);
    }

    #[test]
    fn the_minotaur_model_carries_upstreams_table() {
        let minotaur = model("hostilenetworks:minotaur").expect("minotaur is carried");
        assert_eq!(minotaur.name, "Minotaur");
        assert_eq!(minotaur.sim_cost, 512);
        assert_eq!(minotaur.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            minotaur.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // Both rows are `twilightforest` items this world does not have:
        // carried as data, the fabricator consumes the prediction writing
        // nothing, never a ghost item.
        assert_eq!(minotaur.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(minotaur, 0),
            Some(ItemCount::new("twilightforest:raw_meef", 32))
        );
        assert_eq!(
            fab_drop(minotaur, 1),
            Some(ItemCount::new("twilightforest:maze_map_focus", 1))
        );
        assert_eq!(fab_drop(minotaur, 2), None);
    }

    #[test]
    fn the_naga_model_carries_upstreams_table() {
        let naga = model("hostilenetworks:naga").expect("naga is carried");
        assert_eq!(naga.name, "Naga");
        assert_eq!(naga.sim_cost, 1024);
        assert_eq!(naga.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            naga.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // Both rows are `twilightforest` items this world does not have:
        // carried as data, the fabricator consumes the prediction writing
        // nothing, never a ghost item.
        assert_eq!(naga.fab_drops.len(), 2);
        assert_eq!(
            fab_drop(naga, 0),
            Some(ItemCount::new("twilightforest:naga_trophy", 4))
        );
        assert_eq!(
            fab_drop(naga, 1),
            Some(ItemCount::new("twilightforest:naga_scale", 16))
        );
        assert_eq!(fab_drop(naga, 2), None);
    }

    #[test]
    fn the_towerwood_borer_model_carries_upstreams_table() {
        let borer = model("hostilenetworks:towerwood_borer").expect("towerwood_borer is carried");
        assert_eq!(borer.name, "Towerwood Borer");
        assert_eq!(borer.sim_cost, 512);
        assert_eq!(borer.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            borer.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // The one row is a `twilightforest` item this world does not have:
        // carried as data, the fabricator consumes the prediction writing
        // nothing, never a ghost item.
        assert_eq!(borer.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(borer, 0),
            Some(ItemCount::new("twilightforest:borer_essence", 8))
        );
        assert_eq!(fab_drop(borer, 1), None);
    }

    #[test]
    fn the_troll_model_carries_upstreams_table() {
        let troll = model("hostilenetworks:troll").expect("troll is carried");
        assert_eq!(troll.name, "Troll");
        assert_eq!(troll.sim_cost, 1024);
        assert_eq!(troll.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            troll.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // The one row is a `twilightforest` item this world does not have:
        // carried as data, the fabricator consumes the prediction writing
        // nothing, never a ghost item.
        assert_eq!(troll.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(troll, 0),
            Some(ItemCount::new("twilightforest:magic_beans", 4))
        );
        assert_eq!(fab_drop(troll, 1), None);
    }

    #[test]
    fn the_winter_wolf_model_carries_upstreams_table() {
        let wolf = model("hostilenetworks:winter_wolf").expect("winter_wolf is carried");
        assert_eq!(wolf.name, "Winter Wolf");
        assert_eq!(wolf.sim_cost, 1024);
        assert_eq!(wolf.input, "hostilenetworks:prediction_matrix");
        assert_eq!(
            wolf.base_drop,
            ItemCount::new("hostilenetworks:twilight_prediction", 1)
        );
        // The one row is a `twilightforest` item this world does not have:
        // carried as data, the fabricator consumes the prediction writing
        // nothing, never a ghost item.
        assert_eq!(wolf.fab_drops.len(), 1);
        assert_eq!(
            fab_drop(wolf, 0),
            Some(ItemCount::new("twilightforest:arctic_fur", 16))
        );
        assert_eq!(fab_drop(wolf, 1), None);
    }

    #[test]
    fn only_an_operator_or_a_nearby_player_reads_a_machine() {
        let pos = [10, 64, 10];
        assert!(may_read(true, Some([500.0, 64.0, 500.0]), pos));
        assert!(may_read(false, Some([13.0, 64.5, 10.5]), pos));
        assert!(!may_read(false, Some([10.5, 64.5, 17.0]), pos));
        assert!(!may_read(false, None, pos));
        assert!(may_read(false, Some([10.5 + READ_REACH, 64.5, 10.5]), pos));
    }

    #[test]
    fn a_slot_command_needs_a_recipient_and_an_own_slot() {
        // The take command clears a slot, so it must never run without a recipient: a console or
        // a command block would destroy the stack.
        assert!(!take_allowed(false, 0, 4), "no recipient, no withdrawal");
        assert!(take_allowed(true, 0, 4));
        assert!(take_allowed(true, 3, 4));
        // The slot must be one of this machine's own: a foreign container's slot is not ours.
        assert!(!take_allowed(true, 4, 4));
        assert!(!take_allowed(true, -1, 4));
        assert!(!take_allowed(true, 0, 0));
    }
}
