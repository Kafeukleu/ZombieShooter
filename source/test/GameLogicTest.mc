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
    for (var lvl = 1; lvl <= Config.CAMPAIGN_LEVELS; lvl++) {
        var row = WaveDirector.campaignLevel(lvl);
        Test.assertMessage(row.size() == 7, "row has 7 columns");
        Test.assertMessage(row[0] + row[1] + row[2] + row[3] > 0, "level has zombies");
        Test.assertMessage(row[3] == (lvl == Config.CAMPAIGN_LEVELS ? 1 : 0), "boss only in the last level");
    }

    var d = new WaveDirector();
    d.setupCampaign(Config.CAMPAIGN_LEVELS);
    var last = -1;
    var spawned = 0;
    for (var i = 0; i < 200 && !d.isDone(); i++) {
        var k = d.update(10.0, 0);
        if (k >= 0) {
            last = k;
            spawned += 1;
        }
    }
    Test.assertMessage(d.isDone(), "every zombie spawned");
    Test.assertMessage(spawned == d.total, "spawn count matches");
    Test.assertMessage(last == ZombieKind.BOSS, "the boss comes last");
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
