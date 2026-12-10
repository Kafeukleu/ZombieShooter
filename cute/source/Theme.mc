import Toybox.Lang;

// Lick Attack! colours for the shared screens (HUD, title, result, glance): the same names as the zombie
// Theme (../../source-zombie/Theme.mc). Also read by the glance.
(:glance)
module Theme {
    // HUD, on a bright sky: dark crosshair, outlined compass strip.
    const CROSSHAIR = 0x0000AA;
    const CROSSHAIR_ON_TARGET = 0xFF0055;
    const STRIP_OUTLINED = true;
    const WAVE_LABEL = 0xFFFFFF;
    const HP = 0xFF55AA;
    const HP_LOW = 0xFF0000;
    const RELOAD = 0xFFAAFF;
    const RELOAD_READY = 0xFF0055;
    const DAMAGE = 0xFF55AA;            // a lick
    const ARC_EDGE = 0xFF0055;          // Toilet mode: the edges of the animals' arc on the compass strip

    // Adventure HUD
    const PICKUP_DOT = 0xFFFF00;    // crates on the compass strip and the radar
    const RAPID = 0xFFFF00;         // reload gauge while the rapid power runs
    const BADGE_BG = 0x550055;      // power slot
    const BADGE_RING = 0xFF55AA;
    const BADGE_READY = 0xFFFF00;   // blinking with the ring: a power is ready
    const BADGE_EMPTY = 0xFFAAFF;
    const BADGE_ACTIVE = 0xFFFF00;  // remaining time of the running power
    const SCRAP = 0xFFFF00;
    const BOMB = 0xFF55AA;
    const SHIELD = 0x55FFFF;
    const RADIO = 0xFFFFFF;

    // Overlays
    const INTRO_TITLE = 0xFFFF00;
    const BOSS_WARNING = 0xFF55AA;
    const CLEAR_TITLE = 0xFF55AA;
    const GAME_OVER = 0x55AAFF;         // drool blue
    const VICTORY = 0xFF55AA;

    // Title screen: the meadow facing TITLE_HEADING (a flower, a tree and the cottage, the rainbow on
    // the left, the sun out of view), with a kitten (ZombieKind.WALKER) licking.
    const TITLE_HEADING = 70.0;
    const TITLE_KIND = 0;
    const TITLE_TOP = 0xFF55AA;
    const TITLE_BOTTOM = 0xFFFFFF;
    const TITLE_PRESS = 0xFFFF00;

    // Result screen
    const RESULT_BG = 0x550055;
    const RESULT_VICTORY = 0xFF55AA;
    const RESULT_GAME_OVER = 0x55AAFF;
    const RESULT_KILLS = 0xFF55AA;

    // Story screen
    const STORY_PANEL = 0x550055;
    const STORY_BORDER = 0xFF55AA;
    const STORY_LABEL = 0xFFAAFF;
    const STORY_TITLE = 0xFFFF00;
    const STORY_TEXT = 0xFFFFFF;

    // Glance
    const GLANCE_TITLE = 0xFF55AA;
}
