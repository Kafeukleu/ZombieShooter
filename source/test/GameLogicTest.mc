import Toybox.Lang;
import Toybox.Test;

// Run No Evil unit tests for the game logic. Functions annotated (:test) only exist in test builds
// (monkeyc -t). The two helpers are annotated (:debug) so that release builds drop them, and not (:test)
// so that the test runner does not call them as tests.

(:debug)
function approxEq(a as Float, b as Float, eps as Float) as Boolean {
    var d = a - b;
    return d < eps && d > -eps;
}

(:debug)
function newPlayingModel(mode as Number, wave as Number) as GameModel {
    var m = new GameModel(mode, wave);
    m.state = Config.STATE_PLAYING;
    m.zombies = [] as Array<Zombie>;
    return m;
}

(:test)
function testWrapAngles(logger as Logger) as Boolean {
    Test.assertMessage(approxEq(MathUtil.wrapDeg(190.0), -170.0, 0.01), "wrap 190");
    Test.assertMessage(approxEq(MathUtil.wrapDeg(-190.0), 170.0, 0.01), "wrap -190");
    Test.assertMessage(approxEq(MathUtil.wrapDeg(180.0), 180.0, 0.01), "wrap 180");
    Test.assertMessage(approxEq(MathUtil.wrapDeg(-180.0), 180.0, 0.01), "wrap -180");
    Test.assertMessage(approxEq(MathUtil.wrapDeg(359.0), -1.0, 0.01), "wrap 359");
    Test.assertMessage(approxEq(MathUtil.wrapDeg(720.0), 0.0, 0.01), "wrap 720");
    Test.assertMessage(approxEq(MathUtil.wrapDeg(45.0), 45.0, 0.01), "wrap 45");
    Test.assertMessage(approxEq(MathUtil.norm360(-10.0), 350.0, 0.01), "norm -10");
    Test.assertMessage(approxEq(MathUtil.norm360(370.0), 10.0, 0.01), "norm 370");
    Test.assertMessage(approxEq(MathUtil.norm360(0.0), 0.0, 0.01), "norm 0");
    Test.assertMessage(approxEq(MathUtil.norm360(-725.0), 355.0, 0.01), "norm -725");
    return true;
}

(:test)
function testHeadingSmoothingAcrossNorth(logger as Logger) as Boolean {
    var hp = new HeadingProvider(true);
    hp.applyReading(350.0);
    Test.assertMessage(approxEq(hp.heading, 350.0, 0.01), "first reading taken as is");
    hp.applyReading(10.0);
    // Must move forward through north (towards 359), never back through south.
    var expected = MathUtil.norm360(350.0 + 20.0 * Config.HEADING_SMOOTHING);
    Test.assertMessage(approxEq(hp.heading, expected, 0.01), "short arc through north");
    for (var i = 0; i < 40; i++) {
        hp.applyReading(10.0);
    }
    Test.assertMessage(approxEq(hp.heading, 10.0, 0.1), "converges to the reading");
    hp.rotate(-20.0);
    Test.assertMessage(approxEq(hp.heading, 350.0, 0.1), "manual rotation wraps");
    return true;
}

(:test)
function testTargetSelection(logger as Logger) as Boolean {
    var m = newPlayingModel(Config.MODE_SURVIVAL, 1);
    var far = new Zombie(ZombieKind.WALKER, 2.0, 12.0, 1.0);
    var near_ = new Zombie(ZombieKind.WALKER, 359.0, 5.0, 1.0);
    var side = new Zombie(ZombieKind.WALKER, 40.0, 3.0, 1.0);
    m.zombies.add(far);
    m.zombies.add(near_);
    m.zombies.add(side);

    Test.assertMessage(m.findTarget(0.0) == near_, "nearest zombie in the cone");
    Test.assertMessage(m.findTarget(40.0) == side, "zombie on the side");
    Test.assertMessage(m.findTarget(120.0) == null, "nobody behind");

    near_.startDying();
    Test.assertMessage(m.findTarget(0.0) == far, "dying zombies are ignored");
    return true;
}

(:test)
function testManualAimAssist(logger as Logger) as Boolean {
    // Manual mode turns by MANUAL_STEP_DEG: a far zombie half a step away must still be hittable.
    var m = newPlayingModel(Config.MODE_SURVIVAL, 1);
    var z = new Zombie(ZombieKind.WALKER, Config.MANUAL_STEP_DEG / 2.0 - 0.5, Config.SPAWN_DIST, 1.0);
    m.zombies.add(z);
    Test.assertMessage(m.findTarget(0.0) == null, "too far off for the compass cone");
    m.aimAssist = Config.MANUAL_AIM_ASSIST_DEG;
    Test.assertMessage(m.findTarget(0.0) == z, "inside the manual cone");
    m.heading = 0.0;
    Test.assertMessage(m.shoot(), "fires");
    Test.assertMessage(approxEq(m.bolts[0].bearing, z.bearing, 0.01), "the bolt flies towards the zombie");
    return true;
}

(:test)
function testShootHitAndMiss(logger as Logger) as Boolean {
    var m = newPlayingModel(Config.MODE_SURVIVAL, 1);
    var z = new Zombie(ZombieKind.WALKER, 0.0, 10.0, 1.0);
    m.zombies.add(z);
    m.heading = 0.0;

    Test.assertMessage(m.shoot(), "first shot fires");
    Test.assertMessage(!m.shoot(), "cannot fire while reloading");
    Test.assertMessage(m.bolts.size() == 1, "one bolt in flight");
    m.updateBolts(1.0);
    Test.assertMessage(z.state == ZState.DYING, "walker killed in one hit");
    Test.assertMessage(m.kills == 1, "kill counted");
    Test.assertMessage(m.score == ZombieKind.points(ZombieKind.WALKER), "points added");
    Test.assertMessage(m.comboHits == 1, "combo started");

    m.reload = 0.0;
    m.heading = 180.0;
    m.consumeEvents();
    Test.assertMessage(m.shoot(), "second shot fires");
    Test.assertMessage((m.consumeEvents() & Config.EV_MISS) != 0, "shot in the void is a miss");
    Test.assertMessage(m.comboHits == 0, "a miss breaks the combo");
    return true;
}

(:test)
function testBruteNeedsThreeHits(logger as Logger) as Boolean {
    var m = newPlayingModel(Config.MODE_SURVIVAL, 1);
    var b = new Zombie(ZombieKind.BRUTE, 0.0, 6.0, 1.0);
    m.zombies.add(b);
    m.applyHit(b);
    m.applyHit(b);
    Test.assertMessage(b.isActive() && b.hp == 1, "brute still standing after two hits");
    Test.assertMessage(b.dist > 6.0, "knocked back");
    m.applyHit(b);
    Test.assertMessage(b.state == ZState.DYING, "brute down after three hits");
    Test.assertMessage(m.score == ZombieKind.points(ZombieKind.BRUTE), "brute points");
    return true;
}

(:test)
function testComboMultiplier(logger as Logger) as Boolean {
    var m = newPlayingModel(Config.MODE_SURVIVAL, 1);
    Test.assertMessage(m.comboMultiplier() == 1, "x1 at start");
    m.comboHits = 4;
    Test.assertMessage(m.comboMultiplier() == 2, "x2 after 4 hits");
    m.comboHits = 50;
    Test.assertMessage(m.comboMultiplier() == 3, "capped at x3");
    return true;
}

(:test)
function testAttackDamagesPlayerUntilGameOver(logger as Logger) as Boolean {
    var m = newPlayingModel(Config.MODE_SURVIVAL, 1);
    var z = new Zombie(ZombieKind.WALKER, 90.0, Config.ATTACK_DIST + 0.05, 1.0);
    m.zombies.add(z);

    m.updateZombies(0.1, true);
    Test.assertMessage(z.state == ZState.ATTACK, "zombie reaches the player and attacks");
    Test.assertMessage(m.hp == Config.PLAYER_MAX_HP, "no damage before the first strike");

    m.updateZombies(Config.FIRST_ATTACK_DELAY + 0.01, true);
    Test.assertMessage(m.hp == Config.PLAYER_MAX_HP - 1, "first strike removes 1 HP");
    Test.assertMessage(m.damageFlash > 0.0, "damage flash");

    for (var i = 0; i < Config.PLAYER_MAX_HP; i++) {
        m.updateZombies(Config.ATTACK_INTERVAL, true);
    }
    Test.assertMessage(m.hp == 0, "health drops to zero");
    m.consumeEvents();
    m.update(0.01);
    Test.assertMessage(m.state == Config.STATE_GAME_OVER, "game over");
    Test.assertMessage((m.consumeEvents() & Config.EV_GAME_OVER) != 0, "game over event");
    return true;
}

(:test)
function testSurvivalFormulas(logger as Logger) as Boolean {
    var prev = 0;
    for (var w = 1; w <= 40; w++) {
        var count = WaveDirector.survivalCount(w);
        Test.assertMessage(count >= prev && count <= 40, "count grows and is capped");
        prev = count;
        Test.assertMessage(WaveDirector.survivalSpeedMul(w) <= 1.8, "speed capped");
        Test.assertMessage(WaveDirector.survivalInterval(w) >= 0.6, "interval floor");
        Test.assertMessage(WaveDirector.survivalMaxAlive(w) <= 10, "max alive capped");
        Test.assertMessage(WaveDirector.survivalRunnerChance(w) + WaveDirector.survivalBruteChance(w) < 1.0,
            "chances below 1");
    }
    Test.assertMessage(WaveDirector.survivalRunnerChance(2) == 0.0, "no runner in wave 2");
    Test.assertMessage(WaveDirector.survivalBruteChance(4) == 0.0, "no brute in wave 4");

    var d = new WaveDirector();
    d.setupSurvival(3);
    Test.assertMessage(d.total == WaveDirector.survivalCount(3), "queue matches the count");
    return true;
}

(:test)
function testCampaignTable(logger as Logger) as Boolean {
    Test.assertMessage(Config.CAMPAIGN_LEVELS == Config.LEVELS_PER_WORLD * Config.WORLDS, "worlds fill the adventure");
    for (var lvl = 1; lvl <= Config.CAMPAIGN_LEVELS; lvl++) {
        var row = WaveDirector.campaignLevel(lvl);
        Test.assertMessage(row.size() == LevelCol.COUNT, "row has every column");
        var n = 0;
        for (var c = 0; c < WaveDirector.columnKinds().size(); c++) {
            n += row[c];
        }
        Test.assertMessage(n > 0, "level has zombies");
        var bossLevel = lvl % Config.LEVELS_PER_WORLD == 0;
        Test.assertMessage((row[LevelCol.BOSS_HP] > 0) == bossLevel, "a boss closes each world");
        var w = Adventure.worldOf(lvl);
        Test.assertMessage((row[3] > 0) == (w >= 1), "crawlers from world 2");
        Test.assertMessage((row[4] > 0) == (w >= 2), "spitters from world 3");
        Test.assertMessage((row[5] > 0) == (w >= 3), "bloaters in world 4");
    }

    var d = new WaveDirector();
    d.setupCampaign(Config.CAMPAIGN_LEVELS);
    var last = -1;
    var first = -1;
    var spawned = 0;
    var crates = 0;
    for (var i = 0; i < 200 && !d.isDone(); i++) {
        var k = d.update(10.0, 0);
        if (k >= 0) {
            if (first < 0) {
                first = k;
            }
            last = k;
            spawned += 1;
        }
        if (d.crateDue()) {
            crates += 1;
        }
    }
    Test.assertMessage(d.isDone(), "every zombie spawned");
    Test.assertMessage(spawned == d.total, "spawn count matches");
    Test.assertMessage(first == ZombieKind.WALKER, "the level opens with a walker");
    Test.assertMessage(last == ZombieKind.BOSS, "the boss comes last");
    Test.assertMessage(d.bossHp == 14, "final boss health");
    Test.assertMessage(crates == 1, "one scheduled crate");

    d.setupCampaign(1);
    var crate1 = false;
    while (!d.isDone()) {
        d.update(10.0, 0);
        crate1 = crate1 || d.crateDue();
    }
    Test.assertMessage(!crate1, "no scheduled crate in level 1");
    return true;
}

(:test)
function testWaveFlowAndVictory(logger as Logger) as Boolean {
    // Survival: clearing wave 1 leads to wave 2.
    var m = newPlayingModel(Config.MODE_SURVIVAL, 1);
    while (!m.director.isDone()) {
        m.director.update(10.0, 0);
    }
    m.hp = 3;
    m.update(0.01);
    Test.assertMessage(m.state == Config.STATE_WAVE_CLEAR, "wave cleared");
    Test.assertMessage(m.score == m.lastBonus && m.lastBonus > 0, "bonus added");
    m.update(Config.WAVE_CLEAR_TIME + 0.01);
    Test.assertMessage(m.wave == 2 && m.state == Config.STATE_WAVE_INTRO, "next wave");
    Test.assertMessage(m.hp == 4, "one HP back");

    // Campaign: clearing the last level is a victory.
    var c = newPlayingModel(Config.MODE_CAMPAIGN, Config.CAMPAIGN_LEVELS);
    while (!c.director.isDone()) {
        c.director.update(10.0, 0);
    }
    c.update(0.01);
    Test.assertMessage(c.state == Config.STATE_VICTORY, "victory after the last level");
    Test.assertMessage((c.consumeEvents() & Config.EV_VICTORY) != 0, "victory event");
    return true;
}

// ---- Toilet mode ----

(:test)
function testToiletArcFollowsHeading(logger as Logger) as Boolean {
    var m = new GameModel(Config.MODE_TOILET, 1);
    Test.assertMessage(m.isSeated() && !m.isCampaign(), "seated survival");
    m.heading = 120.0;
    m.update(Config.WAVE_INTRO_TIME + 0.01);
    Test.assertMessage(m.state == Config.STATE_PLAYING, "wave started");
    Test.assertMessage(approxEq(m.arcCenter, 120.0, 0.01), "the front is where the player faces");
    var survival = new GameModel(Config.MODE_SURVIVAL, 1);
    Test.assertMessage(!survival.isSeated(), "survival is all around");
    return true;
}

(:test)
function testToiletSpawnsInFront(logger as Logger) as Boolean {
    // The arc crosses north: 270 to 70 degrees.
    var m = newPlayingModel(Config.MODE_TOILET, 1);
    m.arcCenter = 350.0;
    m.heading = 20.0;
    var first = m.spawn(ZombieKind.WALKER);
    Test.assertMessage(MathUtil.absF(MathUtil.wrapDeg(first.bearing - 350.0)) <= 8.01, "first one in the middle");
    for (var i = 0; i < 40; i++) {
        var z = m.spawn(ZombieKind.WALKER);
        Test.assertMessage(MathUtil.absF(MathUtil.wrapDeg(z.bearing - 350.0)) <= Config.TOILET_HALF_ARC_DEG + 0.01,
            "zombie " + i.toString() + " inside the arc");
    }
    return true;
}

(:test)
function testToiletWaveFlow(logger as Logger) as Boolean {
    // Survival rules: clearing wave 1 leads to wave 2 with one HP back.
    var m = newPlayingModel(Config.MODE_TOILET, 1);
    while (!m.director.isDone()) {
        m.director.update(10.0, 0);
    }
    m.hp = 3;
    m.update(0.01);
    Test.assertMessage(m.state == Config.STATE_WAVE_CLEAR, "wave cleared");
    m.update(Config.WAVE_CLEAR_TIME + 0.01);
    Test.assertMessage(m.wave == 2 && m.state == Config.STATE_WAVE_INTRO, "next wave");
    Test.assertMessage(m.hp == 4, "one HP back");
    return true;
}

// ---- Adventure ----

(:debug)
function newAdventureModel(level as Number) as GameModel {
    var m = newPlayingModel(Config.MODE_CAMPAIGN, level);
    m.pickups = [] as Array<Pickup>;
    return m;
}

(:test)
function testWorldsAndUpgradeRules(logger as Logger) as Boolean {
    Test.assertMessage(Adventure.worldOf(1) == 0 && Adventure.worldOf(3) == 0, "world 1");
    Test.assertMessage(Adventure.worldOf(4) == 1 && Adventure.worldOf(9) == 2, "worlds 2 and 3");
    Test.assertMessage(Adventure.worldOf(12) == 3 && Adventure.worldOf(40) == 3, "world 4, clamped");
    Test.assertMessage(Adventure.isWorldStart(1) && Adventure.isWorldStart(4) && !Adventure.isWorldStart(5), "chapters");

    for (var id = 0; id < Adventure.UPGRADES; id++) {
        var max = Adventure.maxLevel(id);
        var prev = 0;
        for (var lv = 0; lv < max; lv++) {
            Test.assertMessage(Adventure.cost(id, lv) > prev, "prices grow");
            prev = Adventure.cost(id, lv);
        }
        Test.assertMessage(Adventure.cost(id, max) == 0, "nothing to buy at the maximum");
    }
    Test.assertMessage(Adventure.cheapest(Adventure.noUpgrades()) == 20, "cheapest upgrade");
    Test.assertMessage(Adventure.cheapest([3, 3, 2, 2, 3] as Array<Number>) == 0, "all bought");
    Test.assertMessage(Adventure.heavyEvery(0) == 0 && Adventure.heavyEvery(3) == 1, "heavy pattern");
    Test.assertMessage(Adventure.spreadOffsets(2).size() == 4, "spread level 2: four side bolts");
    for (var w = 0; w < Config.WORLDS; w++) {
        for (var i = 0; i < 20; i++) {
            var p = Adventure.randomPower(w);
            Test.assertMessage(PickupKind.isPower(p) && p <= PickupKind.BOMB + w, "powers unlocked by world");
        }
    }
    return true;
}

(:test)
function testCrawlerIsSmall(logger as Logger) as Boolean {
    var m = newAdventureModel(4);
    var c = new Zombie(ZombieKind.CRAWLER, 5.0, 10.0, 1.0);
    m.zombies.add(c);
    var w = new Zombie(ZombieKind.WALKER, 185.0, 10.0, 1.0);
    m.zombies.add(w);
    Test.assertMessage(m.findTarget(180.0) == w, "a walker 5 degrees off is hit");
    Test.assertMessage(m.findTarget(0.0) == null, "a crawler 5 degrees off is missed");
    Test.assertMessage(m.findTarget(3.0) == c, "aiming at the crawler hits it");
    return true;
}

(:test)
function testSpitterAttacksFromRange(logger as Logger) as Boolean {
    var m = newAdventureModel(7);
    var s = new Zombie(ZombieKind.SPITTER, 30.0, Config.RANGED_DIST + 0.05, 1.0);
    m.zombies.add(s);
    m.updateZombies(0.1, true);
    Test.assertMessage(s.state == ZState.ATTACK && approxEq(s.dist, Config.RANGED_DIST, 0.01), "stops at range");
    Test.assertMessage(s.windup() == 0.0, "resting first");
    m.updateZombies(Config.SPIT_FIRST_DELAY - Config.SPIT_WINDUP / 2.0, true);
    Test.assertMessage(s.windup() > 0.4 && s.windup() < 0.6, "winding up");
    Test.assertMessage(m.hp == Config.PLAYER_MAX_HP, "not hit yet");
    m.updateZombies(Config.SPIT_WINDUP, true);
    Test.assertMessage(m.hp == Config.PLAYER_MAX_HP - 1, "the spit lands");
    Test.assertMessage(approxEq(s.dist, Config.RANGED_DIST, 0.01), "still at range");
    return true;
}

(:test)
function testBloaterBursts(logger as Logger) as Boolean {
    // On contact: 2 damage, then it is gone.
    var m = newAdventureModel(10);
    var b = new Zombie(ZombieKind.BLOATER, 0.0, Config.ATTACK_DIST + 0.05, 1.0);
    m.zombies.add(b);
    m.consumeEvents();
    m.updateZombies(0.1, true);
    Test.assertMessage(m.hp == Config.PLAYER_MAX_HP - 2, "burst in the face");
    Test.assertMessage(b.state == ZState.DYING && b.burst, "the bloater is gone");
    Test.assertMessage((m.consumeEvents() & Config.EV_BURST) != 0, "burst event");
    Test.assertMessage(m.kills == 0, "not a kill");

    // Shot down: it hurts its neighbours, a chain through another bloater.
    var k = newAdventureModel(10);
    var b1 = new Zombie(ZombieKind.BLOATER, 100.0, 8.0, 1.0);
    var near_ = new Zombie(ZombieKind.WALKER, 110.0, 9.0, 1.0);
    var b2 = new Zombie(ZombieKind.BLOATER, 95.0, 7.0, 1.0);
    var chained = new Zombie(ZombieKind.RUNNER, 77.0, 6.0, 1.0);   // too far from b1, close to b2
    var far = new Zombie(ZombieKind.WALKER, 150.0, 8.0, 1.0);
    b2.hp = 1;
    k.zombies.add(b1);
    k.zombies.add(near_);
    k.zombies.add(b2);
    k.zombies.add(chained);
    k.zombies.add(far);
    k.applyDamage(b1, 2);
    Test.assertMessage(b1.state == ZState.DYING && b1.burst, "bloater down and bursting");
    Test.assertMessage(near_.state == ZState.DYING, "the walker next to it is hit");
    Test.assertMessage(b2.state == ZState.DYING && chained.state == ZState.DYING, "chain burst");
    Test.assertMessage(far.isActive(), "a zombie further away is safe");
    Test.assertMessage(k.kills == 4, "every one of them counts");
    return true;
}

(:test)
function testBossHealthFromTheLevel(logger as Logger) as Boolean {
    var m = newAdventureModel(3);
    var boss = m.spawn(ZombieKind.BOSS);
    Test.assertMessage(boss.maxHp == 5 && boss.hp == 5, "world 1 boss");
    Test.assertMessage(m.scrap == 0, "no scrap yet");
    m.applyDamage(boss, 5);
    Test.assertMessage(m.scrap == ZombieKind.scrap(ZombieKind.BOSS), "boss scrap");
    Test.assertMessage(m.pickups.size() == 1 && PickupKind.isPower(m.pickups[0].kind), "a boss drops a power");
    return true;
}

(:test)
function testPickupCollectedByAShot(logger as Logger) as Boolean {
    var m = newAdventureModel(2);
    m.heading = 0.0;
    m.hp = 3;
    var z = new Zombie(ZombieKind.WALKER, 1.0, 12.0, 1.0);
    m.zombies.add(z);
    var heal = m.spawnPickup(PickupKind.HEAL, 0.0, 6.0);
    Test.assertMessage(m.findPickup(0.0) == heal, "crate in the line of fire");
    Test.assertMessage(m.shoot(), "fires");
    Test.assertMessage(m.bolts[0].pickup == heal && z.pendingHits == 0, "the nearer crate takes the bolt");
    m.consumeEvents();
    m.updateBolts(1.0);
    Test.assertMessage(m.hp == 4, "healed");
    Test.assertMessage((m.consumeEvents() & Config.EV_PICKUP) != 0, "pickup event");
    Test.assertMessage(heal.isCollected() && m.findPickup(0.0) == null, "collected once");

    // Full health: the heal turns into scrap.
    m.hp = m.maxHp;
    var heal2 = m.spawnPickup(PickupKind.HEAL, 90.0, 6.0);
    m.reload = 0.0;
    m.heading = 90.0;
    m.shoot();
    m.updateBolts(1.0);
    Test.assertMessage(heal2.isCollected() && m.scrap == Config.SCRAP_CRATE, "scrap instead of health");

    // Powers go to the slot, the last one replaces the stored one.
    m.spawnPickup(PickupKind.BOMB, 180.0, 6.0);
    m.reload = 0.0;
    m.heading = 180.0;
    m.shoot();
    m.updateBolts(1.0);
    Test.assertMessage(m.power == PickupKind.BOMB, "power stored");
    m.spawnPickup(PickupKind.FREEZE, 270.0, 6.0);
    m.reload = 0.0;
    m.heading = 270.0;
    m.shoot();
    m.updateBolts(1.0);
    Test.assertMessage(m.power == PickupKind.FREEZE, "power replaced");

    // Crates disappear after a while.
    var old = m.spawnPickup(PickupKind.SCRAP, 45.0, 6.0);
    m.updatePickups(Config.PICKUP_LIFE + 0.1);
    Test.assertMessage(m.pickups.indexOf(old) < 0, "expired");
    return true;
}

(:test)
function testPowers(logger as Logger) as Boolean {
    // Bomb: every enemy close enough takes BOMB_DAMAGE.
    var m = newAdventureModel(1);
    Test.assertMessage(!m.usePower(), "nothing in the slot");
    var w = new Zombie(ZombieKind.WALKER, 10.0, 5.0, 1.0);
    var brute = new Zombie(ZombieKind.BRUTE, 200.0, 7.0, 1.0);
    var far = new Zombie(ZombieKind.WALKER, 90.0, 15.0, 1.0);
    m.zombies.add(w);
    m.zombies.add(brute);
    m.zombies.add(far);
    m.power = PickupKind.BOMB;
    m.consumeEvents();
    Test.assertMessage(m.usePower(), "bomb fired");
    Test.assertMessage((m.consumeEvents() & Config.EV_POWER) != 0, "power event");
    Test.assertMessage(m.power == PickupKind.NONE, "slot emptied");
    Test.assertMessage(w.state == ZState.DYING && brute.state == ZState.DYING, "nearby enemies down");
    Test.assertMessage(far.isActive(), "far enemy untouched");

    // Freeze: no movement, no attack.
    var f = newAdventureModel(4);
    var walker = new Zombie(ZombieKind.WALKER, 0.0, 10.0, 1.0);
    var biter = new Zombie(ZombieKind.WALKER, 90.0, Config.ATTACK_DIST + 0.01, 1.0);
    f.zombies.add(walker);
    f.zombies.add(biter);
    f.updateZombies(0.05, true);
    var d0 = walker.dist;
    f.power = PickupKind.FREEZE;
    f.usePower();
    f.update(1.0);
    f.update(1.0);
    Test.assertMessage(approxEq(walker.dist, d0, 0.001), "frozen walker");
    Test.assertMessage(f.hp == Config.PLAYER_MAX_HP, "frozen biter");
    f.update(Config.FREEZE_TIME);
    f.update(0.5);
    Test.assertMessage(walker.dist < d0 - 1.0, "moves again");

    // Shield: hits are blocked.
    var s = newAdventureModel(1);
    var att = new Zombie(ZombieKind.BRUTE, 0.0, Config.ATTACK_DIST + 0.01, 1.0);
    s.zombies.add(att);
    s.power = PickupKind.SHIELD;
    s.usePower();
    s.updateZombies(0.05, true);
    s.consumeEvents();
    s.updateZombies(Config.FIRST_ATTACK_DELAY + 0.01, true);
    Test.assertMessage(s.hp == Config.PLAYER_MAX_HP, "shielded");
    Test.assertMessage((s.consumeEvents() & Config.EV_BLOCKED) != 0, "blocked event");

    // Rapid fire: shorter reload.
    var r = newAdventureModel(1);
    r.power = PickupKind.RAPID;
    r.usePower();
    r.shoot();
    Test.assertMessage(approxEq(r.reload, Config.RELOAD_TIME * Config.RAPID_RELOAD_MUL, 0.01), "rapid reload");
    Test.assertMessage(r.activePowerFraction() > 0.9, "rapid fire running");
    return true;
}

(:test)
function testUpgrades(logger as Logger) as Boolean {
    var m = newAdventureModel(1);
    m.applyUpgrades([2, 0, 0, 0, 2] as Array<Number>);
    Test.assertMessage(m.maxHp == Config.PLAYER_MAX_HP + 2 && m.hp == m.maxHp, "armor");
    m.shoot();
    Test.assertMessage(approxEq(m.reload, Config.RELOAD_TIME - 0.2, 0.01), "quick reload");

    // Heavy level 1: every third bolt deals 2 damage.
    var h = newAdventureModel(1);
    h.applyUpgrades([0, 1, 0, 0, 0] as Array<Number>);
    Test.assertMessage(!h.nextShotHeavy(), "first bolt light");
    h.shoot();
    h.reload = 0.0;
    h.shoot();
    h.reload = 0.0;
    Test.assertMessage(h.nextShotHeavy(), "third bolt heavy");
    var brute = new Zombie(ZombieKind.BRUTE, 0.0, 6.0, 1.0);
    h.zombies.add(brute);
    h.bolts = [] as Array<Bolt>;
    h.shoot();
    h.updateBolts(1.0);
    Test.assertMessage(brute.hp == 1, "two damage");

    // Piercing level 1: the bolt also hits the zombie behind.
    var p = newAdventureModel(1);
    p.applyUpgrades([0, 0, 1, 0, 0] as Array<Number>);
    var front = new Zombie(ZombieKind.WALKER, 0.0, 5.0, 1.0);
    var back = new Zombie(ZombieKind.WALKER, 1.0, 9.0, 1.0);
    var third = new Zombie(ZombieKind.WALKER, 0.5, 12.0, 1.0);
    p.zombies.add(third);
    p.zombies.add(back);
    p.zombies.add(front);
    p.shoot();
    Test.assertMessage(p.bolts.size() == 2, "two bolts");
    p.updateBolts(1.0);
    Test.assertMessage(front.state == ZState.DYING && back.state == ZState.DYING, "front and back hit");
    Test.assertMessage(third.isActive(), "pierces one only");

    // Spread level 1: side bolts at +-10 degrees.
    var s = newAdventureModel(1);
    s.applyUpgrades([0, 0, 0, 1, 0] as Array<Number>);
    var side = new Zombie(ZombieKind.WALKER, 10.0, 8.0, 1.0);
    s.zombies.add(side);
    s.consumeEvents();
    s.shoot();
    Test.assertMessage(s.bolts.size() == 3, "three bolts");
    Test.assertMessage((s.consumeEvents() & Config.EV_MISS) == 0, "a side hit is not a miss");
    s.updateBolts(1.0);
    Test.assertMessage(side.state == ZState.DYING, "side zombie hit");
    return true;
}

(:test)
function testAdventureIntermission(logger as Logger) as Boolean {
    var m = newAdventureModel(1);
    while (!m.director.isDone()) {
        m.director.update(10.0, 0);
    }
    m.spawnPickup(PickupKind.SCRAP, 50.0, 8.0);
    m.update(0.01);
    Test.assertMessage(m.state == Config.STATE_WAVE_CLEAR, "level cleared");
    Test.assertMessage(m.scrap == Config.SCRAP_CRATE + m.lastScrapBonus, "last crate collected, level scrap");
    m.update(Config.WAVE_CLEAR_TIME + 0.01);
    Test.assertMessage(m.state == Config.STATE_INTERMISSION && m.wave == 1, "waits for the workshop");
    m.update(5.0);
    Test.assertMessage(m.state == Config.STATE_INTERMISSION, "still waiting");
    m.applyUpgrades([0, 0, 0, 0, 1] as Array<Number>);
    m.startNextLevel();
    Test.assertMessage(m.wave == 2 && m.state == Config.STATE_WAVE_INTRO, "next level");
    Test.assertMessage(m.maxHp == Config.PLAYER_MAX_HP + 1, "armor bought between levels");
    Test.assertMessage(m.world == 0, "still world 1");

    var w = newAdventureModel(4);
    Test.assertMessage(w.world == 1, "level 4 is in world 2");
    var surv = newPlayingModel(Config.MODE_SURVIVAL, 4);
    Test.assertMessage(surv.world == 0, "survival keeps its world");
    return true;
}

(:test)
function testRadioLines(logger as Logger) as Boolean {
    var m = new GameModel(Config.MODE_CAMPAIGN, 4);
    m.update(Config.WAVE_INTRO_TIME + 0.01);
    m.update(0.01);
    Test.assertMessage(m.radio == Adventure.RADIO_LEVEL + 4, "the level's line");
    m.spawn(ZombieKind.CRAWLER);
    m.update(Config.RADIO_TIME + 0.01);
    Test.assertMessage(m.radio == Adventure.RADIO_KIND + ZombieKind.CRAWLER, "then the new kind's line");
    m.spawn(ZombieKind.CRAWLER);
    m.update(Config.RADIO_TIME + 0.01);
    Test.assertMessage(m.radio == -1 || m.radio != Adventure.RADIO_KIND + ZombieKind.CRAWLER, "announced once");

    var s = new GameModel(Config.MODE_SURVIVAL, 4);
    s.update(Config.WAVE_INTRO_TIME + 0.01);
    s.update(0.01);
    Test.assertMessage(s.radio == -1, "no radio in survival");
    return true;
}

(:test)
function testReviewRule(logger as Logger) as Boolean {
    var day = Review.DAY_SEC;
    var first = 1700000000;
    var now = first + 3 * day;
    // An engaged player at a good moment: asked
    Test.assertMessage(Review.shouldAsk(true, 5, 3, first, 0, 0, now), "engaged player, new record");
    // Never without a good moment
    Test.assertMessage(!Review.shouldAsk(false, 50, 30, first, 0, 0, now), "not after a plain game over");
    // Not too early
    Test.assertMessage(!Review.shouldAsk(true, 4, 3, first, 0, 0, now), "fewer than 5 games");
    Test.assertMessage(!Review.shouldAsk(true, 5, 2, first, 0, 0, now), "fewer than 3 launches");
    Test.assertMessage(!Review.shouldAsk(true, 5, 3, first, 0, 0, first + day), "first launch yesterday");
    Test.assertMessage(!Review.shouldAsk(true, 5, 3, 0, 0, 0, now), "first launch unknown");
    // Months apart, and a few times at most
    var last = now;
    Test.assertMessage(!Review.shouldAsk(true, 20, 10, first, 1, last, last + 89 * day), "within 90 days");
    Test.assertMessage(Review.shouldAsk(true, 20, 10, first, 1, last, last + 90 * day), "after 90 days");
    Test.assertMessage(!Review.shouldAsk(true, 99, 99, first, Review.MAX_ASKS, last, last + 400 * day),
        "no more than MAX_ASKS");
    // A refusal from the store (date, no ask counted) also waits
    Test.assertMessage(!Review.shouldAsk(true, 20, 10, first, 0, last, last + 10 * day), "after a refusal");
    return true;
}

// A story page too long for the screen goes on on the next screens, nothing is cut.
(:test)
function testStoryPageSplitIntoScreens(logger as Logger) as Boolean {
    var lines = ["a", "b", "c", "d", "e", "f", "g"] as Array<String>;
    var s = StoryView.splitScreens(lines, 3);
    Test.assertMessage(s.size() == 3 && s[0].size() == 3 && s[1].size() == 2 && s[2].size() == 2,
        "7 lines, 3 a screen: shared out 3 + 2 + 2");
    Test.assertMessage(s[0][0].equals("a") && s[1][0].equals("d") && s[2][0].equals("f") && s[2][1].equals("g"),
        "in order, nothing lost");
    var six = StoryView.splitScreens(lines.slice(0, 6) as Array<String>, 5);
    Test.assertMessage(six.size() == 2 && six[0].size() == 3 && six[1].size() == 3, "6 lines, 5 a screen: 3 + 3");
    Test.assertMessage(StoryView.splitScreens(lines, 7).size() == 1, "fits on one screen");
    Test.assertMessage(StoryView.splitScreens(lines, 0).size() == 7, "at least one line a screen");
    Test.assertMessage(StoryView.splitScreens([] as Array<String>, 4).size() == 1, "an empty page still shows");
    return true;
}
