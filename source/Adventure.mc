import Toybox.Lang;

// Rules of the adventure (Config.MODE_CAMPAIGN) that are not tied to one game: worlds, weapon upgrades
// and their prices, crate drops. Pure functions, unit tested.
module Adventure {
    // ---- Worlds: Config.LEVELS_PER_WORLD levels each ----

    // World of a level, 0 to Config.WORLDS - 1.
    function worldOf(level as Number) as Number {
        var w = (level - 1) / Config.LEVELS_PER_WORLD;
        if (w < 0) {
            return 0;
        }
        return w >= Config.WORLDS ? Config.WORLDS - 1 : w;
    }

    // First level of a world: a new chapter of the story.
    function isWorldStart(level as Number) as Boolean {
        return (level - 1) % Config.LEVELS_PER_WORLD == 0;
    }

    // ---- Weapon upgrades, bought in the workshop with scrap ----

    const UP_RELOAD = 0;     // faster reload
    const UP_HEAVY = 1;      // some bolts deal 2 damage
    const UP_PIERCE = 2;     // the bolt goes through and hits the enemies behind
    const UP_SPREAD = 3;     // side bolts
    const UP_ARMOR = 4;      // +1 max health
    const UPGRADES = 5;

    // Price of each level of each upgrade.
    const COSTS = [[20, 45, 90], [25, 55, 100], [35, 80], [40, 90], [25, 50, 100]];

    function noUpgrades() as Array<Number> {
        return [0, 0, 0, 0, 0];
    }

    function maxLevel(id as Number) as Number {
        return (COSTS[id] as Array<Number>).size();
    }

    // Price of the next level of an upgrade, or 0 when it is at its maximum.
    function cost(id as Number, level as Number) as Number {
        var c = COSTS[id] as Array<Number>;
        return level < c.size() ? c[level] : 0;
    }

    // Price of the cheapest upgrade still for sale, or 0 when everything is at its maximum.
    function cheapest(levels as Array<Number>) as Number {
        var best = 0;
        for (var i = 0; i < UPGRADES; i++) {
            var c = cost(i, levels[i]);
            if (c > 0 && (best == 0 || c < best)) {
                best = c;
            }
        }
        return best;
    }

    function reloadTime(reloadLevel as Number) as Float {
        return Config.RELOAD_TIME - 0.1 * reloadLevel;
    }

    // Every how many shots a heavy bolt is fired (0: never): every 3rd, every 2nd, every bolt.
    function heavyEvery(heavyLevel as Number) as Number {
        return heavyLevel <= 0 ? 0 : 4 - heavyLevel;
    }

    // Directions of the side bolts, relative to the aim.
    function spreadOffsets(spreadLevel as Number) as Array<Float> {
        if (spreadLevel <= 0) {
            return [] as Array<Float>;
        } else if (spreadLevel == 1) {
            return [-10.0, 10.0] as Array<Float>;
        }
        return [-10.0, 10.0, -20.0, 20.0] as Array<Float>;
    }

    // ---- Crates ----

    //                         walker runner brute boss crawler spitter bloater
    const DROP_CHANCE =       [0.06,  0.08,  0.30, 1.0, 0.08,   0.12,   0.12];

    function dropChance(kind as Number) as Float {
        return DROP_CHANCE[kind];
    }

    // A random power among those unlocked in this world: the bomb from the start, then freeze, rapid fire
    // and the shield, one more per world.
    function randomPower(world as Number) as Number {
        return PickupKind.BOMB + MathUtil.randInt(MathUtil.minN(world, PickupKind.COUNT - 1 - PickupKind.BOMB) + 1);
    }

    // Content of a crate: health (scrap when the health is full), scrap or a power.
    function randomDrop(world as Number, hpFull as Boolean) as Number {
        var r = MathUtil.rand01();
        if (r < 0.3) {
            return hpFull ? PickupKind.SCRAP : PickupKind.HEAL;
        } else if (r < 0.55) {
            return PickupKind.SCRAP;
        }
        return randomPower(world);
    }

    // ---- Radio lines shown in game (Story.radioText turns them into text) ----

    const RADIO_LEVEL = 0;        // + level (1..12): the line that opens a level
    const RADIO_CRATE = 20;       // the first crate
    const RADIO_POWER = 21;       // the first power in the slot: how to fire it
    const RADIO_KIND = 30;        // + kind: the first enemy of a new kind (crawler, spitter, bloater)
    const RADIO_BOSS = 40;        // + world: the boss arrives
}
