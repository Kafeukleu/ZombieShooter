import Toybox.Lang;

// Zombie kinds and their characteristics.
module ZombieKind {
    const WALKER = 0;
    const RUNNER = 1;
    const BRUTE = 2;
    const BOSS = 3;

    function hp(kind as Number) as Number {
        if (kind == BRUTE) {
            return 3;
        } else if (kind == BOSS) {
            return 8;
        }
        return 1;
    }

    // Base speed in units per second (multiplied by the wave speed factor).
    function speed(kind as Number) as Float {
        if (kind == RUNNER) {
            return 2.2;
        } else if (kind == BRUTE) {
            return 0.75;
        } else if (kind == BOSS) {
            return 0.6;
        }
        return 1.1;
    }

    // Visual and hit box size factor.
    function scale(kind as Number) as Float {
        if (kind == RUNNER) {
            return 0.85;
        } else if (kind == BRUTE) {
            return 1.3;
        } else if (kind == BOSS) {
            return 1.7;
        }
        return 1.0;
    }

    function points(kind as Number) as Number {
        if (kind == RUNNER) {
            return 20;
        } else if (kind == BRUTE) {
            return 50;
        } else if (kind == BOSS) {
            return 250;
        }
        return 10;
    }

    function damage(kind as Number) as Number {
        if (kind == BRUTE || kind == BOSS) {
            return 2;
        }
        return 1;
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
    var pendingHits as Number = 0; // bolts in flight towards this zombie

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
}

// A crossbow bolt in flight.
class Bolt {
    var bearing as Float;          // direction of the shot
    var targetDist as Float;       // distance where it lands
    var target as Zombie or Null;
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
