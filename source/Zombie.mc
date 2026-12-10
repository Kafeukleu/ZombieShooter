import Toybox.Lang;

// Zombie kinds and their characteristics, indexed by kind. CRAWLER, SPITTER and BLOATER come with the
// adventure's worlds 2, 3 and 4 (the cute flavor draws them as a crab, a penguin and a fluffy sheep).
module ZombieKind {
    const WALKER = 0;
    const RUNNER = 1;
    const BRUTE = 2;
    const BOSS = 3;      // its health comes from the level (WaveDirector.bossHp)
    const CRAWLER = 4;   // small and low: a narrow hit box
    const SPITTER = 5;   // stops at Config.RANGED_DIST and attacks from there
    const BLOATER = 6;   // bursts on contact, and when killed hurts the zombies around it
    const COUNT = 7;

    //                              walker runner brute boss crawler spitter bloater
    const HP =                     [1,     1,     3,    8,   1,      2,      2];
    const SPEED =                  [1.1,   2.2,   0.75, 0.6, 1.6,    1.0,    0.8];   // units/s, x wave factor
    const SCALE =                  [1.0,   0.85,  1.3,  1.7, 0.6,    1.0,    1.25];  // visual and hit box size
    const POINTS =                 [10,    20,    50,   250, 25,     40,     40];
    const DAMAGE =                 [1,     1,     2,    2,   1,      1,      2];
    const SCRAP =                  [1,     2,     5,    20,  2,      3,      3];     // adventure scrap per kill

    function hp(kind as Number) as Number {
        return HP[kind];
    }

    function speed(kind as Number) as Float {
        return SPEED[kind];
    }

    function scale(kind as Number) as Float {
        return SCALE[kind];
    }

    function points(kind as Number) as Number {
        return POINTS[kind];
    }

    function damage(kind as Number) as Number {
        return DAMAGE[kind];
    }

    function scrap(kind as Number) as Number {
        return SCRAP[kind];
    }

    // Distance where the zombie stops walking and starts attacking.
    function attackDist(kind as Number) as Float {
        return kind == SPITTER ? Config.RANGED_DIST : Config.ATTACK_DIST;
    }

    function burstsOnContact(kind as Number) as Boolean {
        return kind == BLOATER;
    }
}

// Zombie states.
module ZState {
    const WALK = 0;
    const ATTACK = 1;
    const DYING = 2;
    const DEAD = 3;
}

class Zombie {
    var kind as Number;
    var bearing as Float;          // absolute direction, degrees [0, 360[, 0 = north, clockwise
    var dist as Float;             // distance to the player (units)
    var speed as Float;            // units per second
    var hp as Number;
    var maxHp as Number;
    var state as Number = ZState.WALK;
    var stateTime as Float = 0.0;
    var attackTimer as Float = 0.0;
    var animPhase as Float = 0.0;
    var hitFlash as Float = 0.0;
    var pendingHits as Number = 0; // damage of the bolts in flight towards this zombie
    var burst as Boolean = false;  // dying by bursting (bloater) rather than falling

    function initialize(kind_ as Number, bearing_ as Float, dist_ as Float, speedMul as Float) {
        kind = kind_;
        bearing = MathUtil.norm360(bearing_);
        dist = dist_;
        speed = ZombieKind.speed(kind_) * speedMul;
        hp = ZombieKind.hp(kind_);
        maxHp = hp;
        animPhase = MathUtil.randRange(0.0, 6.28);
    }

    // True while the zombie can still be targeted and can hurt the player.
    function isActive() as Boolean {
        return state == ZState.WALK || state == ZState.ATTACK;
    }

    // Hits still needed once the bolts already flying towards it have landed.
    function remainingHp() as Number {
        return hp - pendingHits;
    }

    function startDying() as Void {
        state = ZState.DYING;
        stateTime = 0.0;
    }

    // Bosses: the health of the level's boss.
    function setMaxHp(n as Number) as Void {
        hp = n;
        maxHp = n;
    }

    // Spitter attacking: 0 while resting, then from 0 to 1 during the wind-up before the spit lands.
    function windup() as Float {
        if (kind != ZombieKind.SPITTER || state != ZState.ATTACK || attackTimer > Config.SPIT_WINDUP) {
            return 0.0;
        }
        return 1.0 - MathUtil.clampF(attackTimer / Config.SPIT_WINDUP, 0.0, 1.0);
    }
}

// A crossbow bolt in flight, towards a zombie, a crate, or nothing (a miss).
class Bolt {
    var bearing as Float;          // direction of the shot
    var targetDist as Float;       // distance where it lands
    var target as Zombie or Null;
    var pickup as Pickup or Null = null;
    var damage as Number = 1;      // 2 for a heavy bolt
    var time as Float = 0.0;
    var flightTime as Float;

    function initialize(bearing_ as Float, target_ as Zombie or Null, targetDist_ as Float) {
        bearing = bearing_;
        target = target_;
        targetDist = targetDist_;
        flightTime = targetDist_ / Config.BOLT_SPEED;
        if (flightTime < 0.05) {
            flightTime = 0.05;
        }
    }

    function progress() as Float {
        return MathUtil.clampF(time / flightTime, 0.0, 1.0);
    }
}
