import Toybox.Lang;

// Zombie Shooter FPS colours for the shared screens (HUD, title, result, glance). The other flavor has
// its own Theme with the same names (cute/source/Theme.mc). Also read by the glance.
(:glance)
module Theme {
    // HUD
    const CROSSHAIR = 0xFFFFFF;
    const CROSSHAIR_ON_TARGET = 0xFF0000;
    const STRIP_OUTLINED = false;       // compass strip and wave label drawn with a black outline
    const WAVE_LABEL = 0xAAAAAA;
    const HP = 0xFF0000;
    const HP_LOW = 0xFFAA00;
    const RELOAD = 0xFFFF00;
    const RELOAD_READY = 0x00FF00;
    const DAMAGE = 0xFF0000;
    const ARC_EDGE = 0xFFAA00;          // Toilet mode: the edges of the zombies' arc on the compass strip

    // Adventure HUD
    const PICKUP_DOT = 0xFFFF00;    // crates on the compass strip and the radar
    const RAPID = 0x55FFFF;         // reload gauge while the rapid power runs
    const BADGE_BG = 0x000000;      // power slot
    const BADGE_RING = 0xAAAAAA;
    const BADGE_READY = 0xFFFF00;   // blinking with the ring: a power is ready
    const BADGE_EMPTY = 0x555555;
    const BADGE_ACTIVE = 0x55FFFF;  // remaining time of the running power
    const SCRAP = 0xFFAA00;
    const BOMB = 0xFFAA00;
    const SHIELD = 0x00AAFF;
    const RADIO = 0x55FF55;

    // Overlays
    const INTRO_TITLE = 0xFFFF00;
    const BOSS_WARNING = 0xFF0000;
    const CLEAR_TITLE = 0x00FF00;
    const GAME_OVER = 0xFF0000;
    const VICTORY = 0x00FF00;

    // Title screen: the scene faces TITLE_HEADING, with an enemy of kind TITLE_KIND (ZombieKind).
    const TITLE_HEADING = 70.0;
    const TITLE_KIND = 0;
    const TITLE_TOP = 0x55FF00;
    const TITLE_BOTTOM = 0xFFFFFF;
    const TITLE_PRESS = 0xFFFF00;

    // Result screen
    const RESULT_BG = 0x000000;
    const RESULT_VICTORY = 0x00FF00;
    const RESULT_GAME_OVER = 0xFF0000;
    const RESULT_KILLS = 0x55AA55;

    // Story screen
    const STORY_PANEL = 0x000000;
    const STORY_BORDER = 0x555555;
    const STORY_LABEL = 0xAAAAAA;
    const STORY_TITLE = 0x55FF00;
    const STORY_TEXT = 0xFFFFFF;

    // Glance
    const GLANCE_TITLE = 0x55FF00;
}
