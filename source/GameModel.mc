import Toybox.Lang;

// Pure game logic: no drawing, no sensors, no storage. Driven by GameView, tested by the unit tests.
// The adventure (MODE_CAMPAIGN) adds worlds, crates, powers, scrap, weapon upgrades and radio lines;
// Survival plays without them. Toilet mode (MODE_TOILET) is Survival for a seated player: the zombies
// only come from an arc in front of them.
class GameModel {
    const KNOCKBACK = 0.6;

    var mode as Number;
    var state as Number = Config.STATE_WAVE_INTRO;
    var stateTime as Float = 0.0;
    var time as Float = 0.0;

    var heading as Float = 0.0;             // player direction (degrees), set by the view
    var aimAssist as Float = Config.AIM_ASSIST_DEG;   // extra hit cone (degrees), set by the view
    var arcCenter as Float = 0.0;           // Toilet mode: the front, the heading when the wave started

    var hp as Number = Config.PLAYER_MAX_HP;
    var maxHp as Number = Config.PLAYER_MAX_HP;
    var score as Number = 0;
    var kills as Number = 0;
    var comboHits as Number = 0;
    var wave as Number = 1;                 // survival wave or adventure level
    var world as Number = 0;                // adventure world (0 in Survival)
    var startWave as Number = 1;
    var lastBonus as Number = 0;

    var reload as Float = 0.0;              // seconds before the next shot
    var reloadDuration as Float = Config.RELOAD_TIME;   // length of the current reload
    var lastShotTime as Float = -10.0;
    var shots as Number = 0;
    var damageFlash as Float = 0.0;
    var lastDamageBearing as Float = 0.0;

    // Adventure
    var upgrades as Array<Number> = Adventure.noUpgrades();
    var reloadTime as Float = Config.RELOAD_TIME;
    var scrap as Number = 0;                // the player's scrap, saved by the view
    var scrapEarned as Number = 0;          // during this game
    var lastScrapBonus as Number = 0;
    var power as Number = PickupKind.NONE;  // power waiting in the slot
    var lastPower as Number = PickupKind.NONE;   // last power fired (for the effects)
    var freezeTime as Float = 0.0;
    var rapidTime as Float = 0.0;
    var shieldTime as Float = 0.0;
    var bombFlash as Float = 0.0;
    var pickupFlash as Float = 0.0;
    var radio as Number = -1;               // radio line on screen (Adventure.RADIO_*), -1: none
    var radioTime as Float = 0.0;           // time since it appeared

    var zombies as Array<Zombie> = [] as Array<Zombie>;
    var bolts as Array<Bolt> = [] as Array<Bolt>;
    var pickups as Array<Pickup> = [] as Array<Pickup>;
    var director as WaveDirector;

    private var _events as Number = 0;
    private var _firstSpawnDone as Boolean = false;
    private var _radioQueue as Array<Number> = [] as Array<Number>;
    private var _seenKinds as Number = 0;       // bit per kind already announced on the radio
    private var _crateHintDone as Boolean = false;
    private var _powerHintDone as Boolean = false;

    function initialize(mode_ as Number, startWave_ as Number) {
        mode = mode_;
        wave = startWave_ < 1 ? 1 : startWave_;
        if (mode == Config.MODE_CAMPAIGN && wave > Config.CAMPAIGN_LEVELS) {
            wave = Config.CAMPAIGN_LEVELS;
        }
        startWave = wave;
        director = new WaveDirector();
        _setupWave();
    }

    // ---- Queries ----

    function isCampaign() as Boolean {
        return mode == Config.MODE_CAMPAIGN;
    }

    // Toilet mode: the zombies only come from within Config.TOILET_HALF_ARC_DEG of arcCenter.
    function isSeated() as Boolean {
        return mode == Config.MODE_TOILET;
    }

    function isOver() as Boolean {
        return state == Config.STATE_GAME_OVER || state == Config.STATE_VICTORY;
    }

    function comboMultiplier() as Number {
        return 1 + MathUtil.minN(2, comboHits / 4);
    }

    // 0 = just fired, 1 = loaded.
    function reloadFraction() as Float {
        return 1.0 - MathUtil.clampF(reload / reloadDuration, 0.0, 1.0);
    }

    // True when the next bolt is a heavy one (upgrade).
    function nextShotHeavy() as Boolean {
        var every = Adventure.heavyEvery(upgrades[Adventure.UP_HEAVY]);
        return every > 0 && (shots + 1) % every == 0;
    }

    function aliveCount() as Number {
        var n = 0;
        for (var i = 0; i < zombies.size(); i++) {
            if (zombies[i].isActive()) {
                n += 1;
            }
        }
        return n;
    }

    // Returns and clears the events raised since the last call (Config.EV_* bit mask).
    function consumeEvents() as Number {
        var e = _events;
        _events = 0;
        return e;
    }

    // ---- Adventure setup (called by the view) ----

    // Weapon upgrades bought in the workshop (Adventure.UP_* levels).
    function applyUpgrades(levels as Array<Number>) as Void {
        upgrades = levels;
        reloadTime = Adventure.reloadTime(levels[Adventure.UP_RELOAD]);
        reloadDuration = reloadTime;
        var newMax = Config.PLAYER_MAX_HP + levels[Adventure.UP_ARMOR];
        if (newMax > maxHp) {
            hp += newMax - maxHp;
        }
        maxHp = newMax;
        if (hp > maxHp) {
            hp = maxHp;
        }
    }

    // Starts the next level once the workshop and the story are done.
    function startNextLevel() as Void {
        if (state == Config.STATE_INTERMISSION) {
            _nextWave();
        }
    }

    // ---- Update ----

    function update(dt as Float) as Void {
        time += dt;
        stateTime += dt;
        if (damageFlash > 0.0) {
            damageFlash -= dt;
        }
        if (reload > 0.0) {
            reload -= dt;
            if (reload < 0.0) {
                reload = 0.0;
            }
        }
        _updateTimers(dt);

        if (state == Config.STATE_WAVE_INTRO) {
            updateBolts(dt);
            updateZombies(dt, false);
            if (stateTime >= Config.WAVE_INTRO_TIME) {
                // Toilet mode: the wave comes from where the player faces now. The last wave is over
                // (no zombie left), so the arc can move if they shifted on the seat.
                arcCenter = heading;
                _setState(Config.STATE_PLAYING);
            }
        } else if (state == Config.STATE_PLAYING) {
            var kind = director.update(dt, aliveCount());
            if (kind >= 0) {
                spawn(kind);
            }
            if (isCampaign() && director.crateDue()) {
                _spawnCrate();
            }
            updateBolts(dt);
            updateZombies(dt, true);
            updatePickups(dt);
            _updateRadio(dt);
            if (hp <= 0) {
                hp = 0;
                bolts = [] as Array<Bolt>;   // the score is final: bolts in flight no longer count
                _setState(Config.STATE_GAME_OVER);
                _events |= Config.EV_GAME_OVER;
            } else if (director.isDone() && zombies.size() == 0 && bolts.size() == 0) {
                _waveCleared();
            }
        } else if (state == Config.STATE_WAVE_CLEAR) {
            updatePickups(dt);
            if (stateTime >= Config.WAVE_CLEAR_TIME) {
                if (isCampaign()) {
                    // The view shows the workshop and the story, then calls startNextLevel().
                    _setState(Config.STATE_INTERMISSION);
                } else {
                    _nextWave();
                }
            }
        } else if (state == Config.STATE_INTERMISSION) {
            // Waiting for the view.
        } else {
            // Game over / victory: only let the animations finish.
            updateZombies(dt, false);
        }
    }

    // ---- Shooting ----

    // Fires the crossbow in the current heading. Returns false while reloading or outside of play.
    function shoot() as Boolean {
        if (state != Config.STATE_PLAYING || reload > 0.0) {
            return false;
        }
        reload = rapidTime > 0.0 ? reloadTime * Config.RAPID_RELOAD_MUL : reloadTime;
        reloadDuration = reload;
        lastShotTime = time;
        var damage = nextShotHeavy() ? 2 : 1;
        shots += 1;
        _events |= Config.EV_SHOT;
        var hit = _fireLine(heading, 1 + upgrades[Adventure.UP_PIERCE], damage, true);
        var offsets = Adventure.spreadOffsets(upgrades[Adventure.UP_SPREAD]);
        for (var i = 0; i < offsets.size(); i++) {
            if (_fireLine(heading + offsets[i], 1, damage, false)) {
                hit = true;
            }
        }
        if (!hit) {
            comboHits = 0;
            _events |= Config.EV_MISS;
        }
        return true;
    }

    // Nearest active zombie whose hit box contains the aim direction.
    function findTarget(aimDeg as Float) as Zombie or Null {
        var list = findTargets(aimDeg, 1);
        return list.size() > 0 ? list[0] : null;
    }

    // The `count` nearest active zombies whose hit box contains the aim direction, nearest first.
    function findTargets(aimDeg as Float, count as Number) as Array<Zombie> {
        var out = [] as Array<Zombie>;
        for (var i = 0; i < zombies.size(); i++) {
            var z = zombies[i];
            if (!z.isActive() || z.remainingHp() <= 0) {
                continue;
            }
            var rel = MathUtil.absF(MathUtil.wrapDeg(z.bearing - aimDeg));
            var tol = MathUtil.angularHalfWidth(Config.ZOMBIE_HALF_WIDTH * ZombieKind.scale(z.kind), z.dist)
                + aimAssist;
            if (rel > tol) {
                continue;
            }
            // Insertion sort, nearest first, keeping `count` of them.
            var j = out.size();
            out.add(z);
            while (j > 0 && out[j - 1].dist > z.dist) {
                out[j] = out[j - 1];
                j -= 1;
            }
            out[j] = z;
            if (out.size() > count) {
                out = out.slice(0, count) as Array<Zombie>;
            }
        }
        return out;
    }

    // Nearest crate that can be shot in the aim direction.
    function findPickup(aimDeg as Float) as Pickup or Null {
        var best = null as Pickup or Null;
        for (var i = 0; i < pickups.size(); i++) {
            var p = pickups[i];
            if (!p.isActive()) {
                continue;
            }
            var rel = MathUtil.absF(MathUtil.wrapDeg(p.bearing - aimDeg));
            var tol = MathUtil.angularHalfWidth(Config.PICKUP_HALF_WIDTH, p.dist) + aimAssist;
            if (rel <= tol && (best == null || p.dist < best.dist)) {
                best = p;
            }
        }
        return best;
    }

    function updateBolts(dt as Float) as Void {
        if (bolts.size() == 0) {
            return;
        }
        var keep = [] as Array<Bolt>;
        for (var i = 0; i < bolts.size(); i++) {
            var b = bolts[i];
            b.time += dt;
            if (b.time >= b.flightTime) {
                var t = b.target;
                var p = b.pickup;
                if (t != null) {
                    t.pendingHits -= b.damage;
                    if (t.isActive()) {
                        applyDamage(t, b.damage);
                    }
                } else if (p != null) {
                    _collect(p);
                }
            } else {
                keep.add(b);
            }
        }
        bolts = keep;
    }

    function applyHit(z as Zombie) as Void {
        applyDamage(z, 1);
    }

    function applyDamage(z as Zombie, damage as Number) as Void {
        z.hp -= damage;
        z.hitFlash = Config.HIT_FLASH_TIME;
        comboHits += 1;
        _events |= Config.EV_HIT;
        if (z.hp <= 0) {
            _kill(z);
        } else {
            // A tough zombie is pushed back a little by the bolt.
            z.dist += KNOCKBACK;
            if (z.state == ZState.ATTACK) {
                z.state = ZState.WALK;
            }
        }
    }

    // ---- Powers ----

    // Fires the power waiting in the slot. Returns false when there is none or outside of play.
    function usePower() as Boolean {
        if (state != Config.STATE_PLAYING || power == PickupKind.NONE) {
            return false;
        }
        var p = power;
        power = PickupKind.NONE;
        lastPower = p;
        _events |= Config.EV_POWER;
        if (p == PickupKind.BOMB) {
            bombFlash = Config.BOMB_FLASH_TIME;
            var targets = [] as Array<Zombie>;
            for (var i = 0; i < zombies.size(); i++) {
                var z = zombies[i];
                if (z.isActive() && z.dist <= Config.BOMB_DIST) {
                    targets.add(z);
                }
            }
            for (var j = 0; j < targets.size(); j++) {
                if (targets[j].isActive()) {
                    applyDamage(targets[j], Config.BOMB_DAMAGE);
                }
            }
        } else if (p == PickupKind.FREEZE) {
            freezeTime = Config.FREEZE_TIME;
        } else if (p == PickupKind.RAPID) {
            rapidTime = Config.RAPID_TIME;
            if (reload > reloadTime * Config.RAPID_RELOAD_MUL) {
                reload = reloadTime * Config.RAPID_RELOAD_MUL;
                reloadDuration = reload;
            }
        } else if (p == PickupKind.SHIELD) {
            shieldTime = Config.SHIELD_TIME;
        }
        return true;
    }

    // Remaining part (1 to 0) of the active timed power, or 0.
    function activePowerFraction() as Float {
        if (freezeTime > 0.0) {
            return freezeTime / Config.FREEZE_TIME;
        } else if (rapidTime > 0.0) {
            return rapidTime / Config.RAPID_TIME;
        } else if (shieldTime > 0.0) {
            return shieldTime / Config.SHIELD_TIME;
        }
        return 0.0;
    }

    // ---- Crates ----

    function spawnPickup(kind as Number, bearing as Float, dist as Float) as Pickup {
        var p = new Pickup(kind, bearing, dist);
        pickups.add(p);
        if (!_crateHintDone) {
            _crateHintDone = true;
            _queueRadio(Adventure.RADIO_CRATE);
        }
        return p;
    }

    function updatePickups(dt as Float) as Void {
        if (pickups.size() == 0) {
            return;
        }
        var removed = false;
        for (var i = 0; i < pickups.size(); i++) {
            var p = pickups[i];
            p.phase += dt * 3.0;
            if (p.isCollected()) {
                p.collectTime += dt;
                removed = removed || p.collectTime >= Config.PICKUP_COLLECT_TIME;
            } else if (!p.targeted) {
                p.life -= dt;
                removed = removed || p.life <= 0.0;
            }
        }
        if (removed) {
            var keep = [] as Array<Pickup>;
            for (var j = 0; j < pickups.size(); j++) {
                var q = pickups[j];
                if (q.isCollected() ? q.collectTime < Config.PICKUP_COLLECT_TIME : (q.targeted || q.life > 0.0)) {
                    keep.add(q);
                }
            }
            pickups = keep;
        }
    }

    // ---- Zombies ----

    function spawn(kind as Number) as Zombie {
        var bearing = 0.0;
        if (!_firstSpawnDone) {
            // The very first zombie shows up in front of the player, within the manual mode cone.
            bearing = (isSeated() ? arcCenter : heading) + MathUtil.randRange(-8.0, 8.0);
            _firstSpawnDone = true;
        } else {
            bearing = _pickBearing();
        }
        var dist = Config.SPAWN_DIST + MathUtil.randRange(0.0, Config.SPAWN_DIST_JITTER);
        var z = new Zombie(kind, bearing, dist, director.speedMul);
        if (kind == ZombieKind.BOSS && director.bossHp > 0) {
            z.setMaxHp(director.bossHp);
        }
        zombies.add(z);
        if (isCampaign() && (_seenKinds & (1 << kind)) == 0) {
            _seenKinds |= 1 << kind;
            if (kind == ZombieKind.BOSS) {
                _queueRadio(Adventure.RADIO_BOSS + world);
            } else if (kind >= ZombieKind.CRAWLER) {
                _queueRadio(Adventure.RADIO_KIND + kind);
            }
        }
        return z;
    }

    function updateZombies(dt as Float, allowAttack as Boolean) as Void {
        var removed = false;
        var frozen = freezeTime > 0.0;
        for (var i = 0; i < zombies.size(); i++) {
            var z = zombies[i];
            if (z.hitFlash > 0.0) {
                z.hitFlash -= dt;
            }
            if (z.state == ZState.WALK) {
                if (!allowAttack || frozen) {
                    continue;
                }
                z.dist -= z.speed * dt;
                z.animPhase += dt * (2.0 + z.speed * 3.0);
                var stopDist = ZombieKind.attackDist(z.kind);
                if (z.dist <= stopDist) {
                    z.dist = stopDist;
                    if (ZombieKind.burstsOnContact(z.kind)) {
                        // A bloater bursts in the player's face.
                        _damagePlayer(z);
                        z.burst = true;
                        z.startDying();
                        _events |= Config.EV_BURST;
                        continue;
                    }
                    z.state = ZState.ATTACK;
                    z.stateTime = 0.0;
                    z.attackTimer = z.kind == ZombieKind.SPITTER ? Config.SPIT_FIRST_DELAY : Config.FIRST_ATTACK_DELAY;
                }
            } else if (z.state == ZState.ATTACK) {
                if (frozen) {
                    continue;
                }
                z.animPhase += dt * 6.0;
                z.stateTime += dt;
                if (!allowAttack) {
                    continue;
                }
                z.attackTimer -= dt;
                if (z.attackTimer <= 0.0) {
                    z.attackTimer += z.kind == ZombieKind.SPITTER ? Config.SPIT_INTERVAL : Config.ATTACK_INTERVAL;
                    _damagePlayer(z);
                }
            } else if (z.state == ZState.DYING) {
                z.stateTime += dt;
                if (z.stateTime >= Config.DEATH_TIME) {
                    z.state = ZState.DEAD;
                    removed = true;
                }
            }
        }
        if (removed) {
            var keep = [] as Array<Zombie>;
            for (var j = 0; j < zombies.size(); j++) {
                if (zombies[j].state != ZState.DEAD) {
                    keep.add(zombies[j]);
                }
            }
            zombies = keep;
        }
    }

    // ---- Internals ----

    // Fires one bolt line: towards a crate when one is nearer than the zombies, else through up to
    // `count` zombies (piercing). A side bolt (`main` false) that finds nothing still flies, for the look.
    // Returns true when the line hits something.
    private function _fireLine(aim as Float, count as Number, damage as Number, main as Boolean) as Boolean {
        var targets = findTargets(aim, count);
        var p = findPickup(aim);
        if (p != null && (targets.size() == 0 || p.dist < targets[0].dist)) {
            p.targeted = true;
            var pb = new Bolt(p.bearing, null, p.dist);
            pb.pickup = p;
            bolts.add(pb);
            return true;
        }
        if (targets.size() == 0) {
            var miss = new Bolt(aim, null, Config.MISS_FLIGHT_DIST);
            miss.damage = damage;
            bolts.add(miss);
            return false;
        }
        for (var i = 0; i < targets.size(); i++) {
            var t = targets[i];
            t.pendingHits += damage;
            // Aimed at the zombie: with the aim assist it may be a few degrees off the heading.
            var b = new Bolt(t.bearing, t, t.dist);
            b.damage = damage;
            bolts.add(b);
        }
        return true;
    }

    private function _kill(z as Zombie) as Void {
        z.startDying();
        kills += 1;
        score += ZombieKind.points(z.kind) * comboMultiplier();
        _events |= Config.EV_KILL;
        if (!isCampaign()) {
            return;
        }
        _addScrap(ZombieKind.scrap(z.kind));
        if (z.kind == ZombieKind.BOSS) {
            spawnPickup(Adventure.randomPower(world), z.bearing, z.dist);
        } else if (pickups.size() < Config.PICKUP_MAX && MathUtil.rand01() < Adventure.dropChance(z.kind)) {
            spawnPickup(Adventure.randomDrop(world, hp >= maxHp), z.bearing, z.dist);
        }
        if (ZombieKind.burstsOnContact(z.kind)) {
            _burst(z);
        }
    }

    // A bloater bursts: the zombies right around it take a hit (and may burst in turn).
    private function _burst(src as Zombie) as Void {
        src.burst = true;
        _events |= Config.EV_BURST;
        var near = [] as Array<Zombie>;
        for (var i = 0; i < zombies.size(); i++) {
            var z = zombies[i];
            if (z != src && z.isActive()
                    && MathUtil.absF(MathUtil.wrapDeg(z.bearing - src.bearing)) <= Config.BURST_ANGLE_DEG
                    && MathUtil.absF(z.dist - src.dist) <= Config.BURST_DIST) {
                near.add(z);
            }
        }
        for (var j = 0; j < near.size(); j++) {
            if (near[j].isActive()) {
                applyDamage(near[j], 1);
            }
        }
    }

    private function _collect(p as Pickup) as Void {
        p.targeted = false;
        p.collectTime = 0.0;
        pickupFlash = Config.PICKUP_COLLECT_TIME;
        _events |= Config.EV_PICKUP;
        var k = p.kind;
        if (k == PickupKind.HEAL && hp < maxHp) {
            hp += 1;
        } else if (k == PickupKind.HEAL || k == PickupKind.SCRAP) {
            _addScrap(Config.SCRAP_CRATE);
        } else {
            power = k;
            if (!_powerHintDone) {
                _powerHintDone = true;
                _queueRadio(Adventure.RADIO_POWER);
            }
        }
    }

    private function _addScrap(n as Number) as Void {
        scrap += n;
        scrapEarned += n;
    }

    private function _spawnCrate() as Void {
        var dist = MathUtil.randRange(8.0, 10.0);
        spawnPickup(Adventure.randomDrop(world, hp >= maxHp), _pickBearing(), dist);
    }

    private function _damagePlayer(z as Zombie) as Void {
        if (shieldTime > 0.0) {
            _events |= Config.EV_BLOCKED;
            return;
        }
        hp -= ZombieKind.damage(z.kind);
        if (hp < 0) {
            hp = 0;
        }
        damageFlash = Config.DAMAGE_FLASH_TIME;
        lastDamageBearing = z.bearing;
        comboHits = 0;
        _events |= Config.EV_DAMAGE;
    }

    private function _updateTimers(dt as Float) as Void {
        if (freezeTime > 0.0) {
            freezeTime -= dt;
        }
        if (rapidTime > 0.0) {
            rapidTime -= dt;
        }
        if (shieldTime > 0.0) {
            shieldTime -= dt;
        }
        if (bombFlash > 0.0) {
            bombFlash -= dt;
        }
        if (pickupFlash > 0.0) {
            pickupFlash -= dt;
        }
    }

    // Radio lines: one at a time, the next one once the current one has been read.
    private function _queueRadio(id as Number) as Void {
        _radioQueue.add(id);
    }

    private function _updateRadio(dt as Float) as Void {
        if (radio >= 0) {
            radioTime += dt;
            if (radioTime < Config.RADIO_TIME) {
                return;
            }
            radio = -1;
        }
        if (_radioQueue.size() > 0) {
            radio = _radioQueue[0];
            radioTime = 0.0;
            _radioQueue = _radioQueue.slice(1, null) as Array<Number>;
        }
    }

    // A random direction: all around, or on the front arc in Toilet mode.
    private function _randomBearing() as Float {
        if (isSeated()) {
            var half = Config.TOILET_HALF_ARC_DEG;
            return MathUtil.norm360(arcCenter + MathUtil.randRange(-half, half));
        }
        return MathUtil.randRange(0.0, 360.0);
    }

    // Best of a few random directions: the one furthest from the zombies already there.
    private function _pickBearing() as Float {
        var best = _randomBearing();
        var bestGap = -1.0;
        for (var c = 0; c < 4; c++) {
            var cand = _randomBearing();
            var gap = 360.0;
            for (var i = 0; i < zombies.size(); i++) {
                if (!zombies[i].isActive()) {
                    continue;
                }
                var d = MathUtil.absF(MathUtil.wrapDeg(cand - zombies[i].bearing));
                if (d < gap) {
                    gap = d;
                }
            }
            if (gap > bestGap) {
                bestGap = gap;
                best = cand;
            }
        }
        return best;
    }

    private function _setupWave() as Void {
        if (isCampaign()) {
            director.setupCampaign(wave);
            world = Adventure.worldOf(wave);
            _queueRadio(Adventure.RADIO_LEVEL + wave);
        } else {
            director.setupSurvival(wave);
        }
        bolts = [] as Array<Bolt>;
        pickups = [] as Array<Pickup>;
        freezeTime = 0.0;
        rapidTime = 0.0;
        shieldTime = 0.0;
    }

    private function _waveCleared() as Void {
        radio = -1;
        _radioQueue = [] as Array<Number>;
        if (isCampaign()) {
            lastBonus = 50 * wave + 20 * hp;
            // The crates still floating are collected, and the level pays some scrap.
            for (var i = 0; i < pickups.size(); i++) {
                if (!pickups[i].isCollected()) {
                    _collect(pickups[i]);
                }
            }
            lastScrapBonus = 5 + hp;
            _addScrap(lastScrapBonus);
        } else {
            lastBonus = 25 * wave;
        }
        score += lastBonus;
        _events |= Config.EV_WAVE_CLEAR;
        if (isCampaign() && wave >= Config.CAMPAIGN_LEVELS) {
            _setState(Config.STATE_VICTORY);
            _events |= Config.EV_VICTORY;
        } else {
            _setState(Config.STATE_WAVE_CLEAR);
        }
    }

    private function _nextWave() as Void {
        wave += 1;
        hp = MathUtil.minN(maxHp, hp + (isCampaign() ? 2 : 1));
        _setupWave();
        _setState(Config.STATE_WAVE_INTRO);
    }

    private function _setState(s as Number) as Void {
        state = s;
        stateTime = 0.0;
    }
}
