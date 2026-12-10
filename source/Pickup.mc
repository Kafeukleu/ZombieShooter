import Toybox.Lang;

// Adventure bonuses, carried by crates floating in the world (gift boxes in Lick Attack!). The player
// shoots a crate to collect it. HEAL and SCRAP apply at once, the other kinds are powers: they go to the
// power slot and are fired later with a button (GameModel.usePower).
module PickupKind {
    const NONE = -1;
    const HEAL = 0;      // +1 health (scrap when the health is full)
    const SCRAP = 1;     // +Config.SCRAP_CRATE scrap
    const BOMB = 2;      // damages every enemy nearby
    const FREEZE = 3;    // enemies stop for a while
    const RAPID = 4;     // much faster reload for a while
    const SHIELD = 5;    // no damage for a while
    const COUNT = 6;

    function isPower(kind as Number) as Boolean {
        return kind >= BOMB;
    }
}

// A crate floating in the world.
class Pickup {
    var kind as Number;
    var bearing as Float;
    var dist as Float;
    var life as Float = Config.PICKUP_LIFE;
    var phase as Float;                 // bobbing animation
    var targeted as Boolean = false;    // a bolt is flying towards it
    var collectTime as Float = -1.0;    // >= 0 once collected: the collect animation's clock

    function initialize(kind_ as Number, bearing_ as Float, dist_ as Float) {
        kind = kind_;
        bearing = MathUtil.norm360(bearing_);
        dist = MathUtil.clampF(dist_, Config.PICKUP_MIN_DIST, Config.PICKUP_MAX_DIST);
        phase = MathUtil.randRange(0.0, 6.28);
    }

    // Can still be shot.
    function isActive() as Boolean {
        return collectTime < 0.0 && !targeted;
    }

    function isCollected() as Boolean {
        return collectTime >= 0.0;
    }
}
