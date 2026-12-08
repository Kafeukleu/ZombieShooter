import Toybox.Lang;

// Pure game logic: no drawing, no sensors, no storage. Driven by GameView, tested by the unit tests.
class GameModel {
    const KNOCKBACK = 0.6;

    var mode as Number;
    var state as Number = Config.STATE_WAVE_INTRO;
    var stateTime as Float = 0.0;
    var time as Float = 0.0;

    var heading as Float = 0.0;             // player direction (degrees), set by the view
    var aimAssist as Float = Config.AIM_ASSIST_DEG;   // extra hit cone (degrees), set by the view

    var hp as Number = Config.PLAYER_MAX_HP;
    var maxHp as Number = Config.PLAYER_MAX_HP;
    var score as Number = 0;
    var kills as Number = 0;
    var comboHits as Number = 0;
    var wave as Number = 1;                 // survival wave or campaign level
    var startWave as Number = 1;
    var lastBonus as Number = 0;

    var reload as Float = 0.0;              // seconds before the next shot
    var lastShotTime as Float = -10.0;
    var damageFlash as Float = 0.0;
    var lastDamageBearing as Float = 0.0;

    var zombies as Array<Zombie> = [] as Array<Zombie>;
    var bolts as Array<Bolt> = [] as Array<Bolt>;
    var director as WaveDirector;

    private var _events as Number = 0;
    private var _firstSpawnDone as Boolean = false;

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

    function isOver() as Boolean {
        return state == Config.STATE_GAME_OVER || state == Config.STATE_VICTORY;
    }

    function comboMultiplier() as Number {
        return 1 + MathUtil.minN(2, comboHits / 4);
    }

    // 0 = just fired, 1 = loaded.
    function reloadFraction() as Float {
        return 1.0 - MathUtil.clampF(reload / Config.RELOAD_TIME, 0.0, 1.0);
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

        if (state == Config.STATE_WAVE_INTRO) {
            updateBolts(dt);
            updateZombies(dt, false);
            if (stateTime >= Config.WAVE_INTRO_TIME) {
                _setState(Config.STATE_PLAYING);
            }
        } else if (state == Config.STATE_PLAYING) {
            var kind = director.update(dt, aliveCount());
            if (kind >= 0) {
                spawn(kind);
            }
            updateBolts(dt);
            updateZombies(dt, true);
            if (hp <= 0) {
                hp = 0;
                bolts = [] as Array<Bolt>;   // the score is final: bolts in flight no longer count
                _setState(Config.STATE_GAME_OVER);
                _events |= Config.EV_GAME_OVER;
            } else if (director.isDone() && zombies.size() == 0 && bolts.size() == 0) {
                _waveCleared();
            }
        } else if (state == Config.STATE_WAVE_CLEAR) {
            if (stateTime >= Config.WAVE_CLEAR_TIME) {
                _nextWave();
            }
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
        reload = Config.RELOAD_TIME;
        lastShotTime = time;
        _events |= Config.EV_SHOT;
        var target = findTarget(heading);
        if (target != null) {
            target.pendingHits += 1;
            // Aimed at the zombie: with the aim assist it may be a few degrees off the heading.
            bolts.add(new Bolt(target.bearing, target, target.dist));
        } else {
            bolts.add(new Bolt(heading, null, Config.MISS_FLIGHT_DIST));
            comboHits = 0;
            _events |= Config.EV_MISS;
        }
        return true;
    }

    // Nearest active zombie whose hit box contains the aim direction.
    function findTarget(aimDeg as Float) as Zombie or Null {
        var best = null as Zombie or Null;
        var bestDist = 1000000.0;
        for (var i = 0; i < zombies.size(); i++) {
            var z = zombies[i];
            if (!z.isActive() || z.remainingHp() <= 0) {
                continue;
            }
            var rel = MathUtil.absF(MathUtil.wrapDeg(z.bearing - aimDeg));
            var tol = MathUtil.angularHalfWidth(Config.ZOMBIE_HALF_WIDTH * ZombieKind.scale(z.kind), z.dist)
                + aimAssist;
            if (rel <= tol && z.dist < bestDist) {
                best = z;
                bestDist = z.dist;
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
                if (t != null) {
                    t.pendingHits -= 1;
                    if (t.isActive()) {
                        applyHit(t);
                    }
                }
            } else {
                keep.add(b);
            }
        }
        bolts = keep;
    }

    function applyHit(z as Zombie) as Void {
        z.hp -= 1;
        z.hitFlash = Config.HIT_FLASH_TIME;
        comboHits += 1;
        _events |= Config.EV_HIT;
        if (z.hp <= 0) {
            z.startDying();
            kills += 1;
            score += ZombieKind.points(z.kind) * comboMultiplier();
            _events |= Config.EV_KILL;
        } else {
            // A tough zombie is pushed back a little by the bolt.
            z.dist += KNOCKBACK;
            if (z.state == ZState.ATTACK) {
                z.state = ZState.WALK;
            }
        }
    }

    // ---- Zombies ----

    function spawn(kind as Number) as Zombie {
        var bearing = 0.0;
        if (!_firstSpawnDone) {
            // The very first zombie shows up in front of the player, within the manual mode cone.
            bearing = heading + MathUtil.randRange(-8.0, 8.0);
            _firstSpawnDone = true;
        } else {
            bearing = _pickBearing();
        }
        var dist = Config.SPAWN_DIST + MathUtil.randRange(0.0, Config.SPAWN_DIST_JITTER);
        var z = new Zombie(kind, bearing, dist, director.speedMul);
        zombies.add(z);
        return z;
    }

    function updateZombies(dt as Float, allowAttack as Boolean) as Void {
        var removed = false;
        for (var i = 0; i < zombies.size(); i++) {
            var z = zombies[i];
            if (z.hitFlash > 0.0) {
                z.hitFlash -= dt;
            }
            if (z.state == ZState.WALK) {
                if (!allowAttack) {
                    continue;
                }
                z.dist -= z.speed * dt;
                z.animPhase += dt * (2.0 + z.speed * 3.0);
                if (z.dist <= Config.ATTACK_DIST) {
                    z.dist = Config.ATTACK_DIST;
                    z.state = ZState.ATTACK;
                    z.stateTime = 0.0;
                    z.attackTimer = Config.FIRST_ATTACK_DELAY;
                }
            } else if (z.state == ZState.ATTACK) {
                z.animPhase += dt * 6.0;
                z.stateTime += dt;
                if (!allowAttack) {
                    continue;
                }
                z.attackTimer -= dt;
                if (z.attackTimer <= 0.0) {
                    z.attackTimer += Config.ATTACK_INTERVAL;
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

    private function _damagePlayer(z as Zombie) as Void {
        hp -= ZombieKind.damage(z.kind);
        if (hp < 0) {
            hp = 0;
        }
        damageFlash = Config.DAMAGE_FLASH_TIME;
        lastDamageBearing = z.bearing;
        comboHits = 0;
        _events |= Config.EV_DAMAGE;
    }

    // Best of a few random directions: the one furthest from the zombies already there.
    private function _pickBearing() as Float {
        var best = MathUtil.randRange(0.0, 360.0);
        var bestGap = -1.0;
        for (var c = 0; c < 4; c++) {
            var cand = MathUtil.randRange(0.0, 360.0);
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
        } else {
            director.setupSurvival(wave);
        }
        bolts = [] as Array<Bolt>;
    }

    private function _waveCleared() as Void {
        if (isCampaign()) {
            lastBonus = 50 * wave + 20 * hp;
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
