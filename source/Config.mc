import Toybox.Lang;

// Tuning constants for the whole game. Tweak these after trying the game on a real watch.
// Also read by the glance.
(:glance)
module Config {
    // Game loop
    const FRAME_MS = 66;                 // ~15 FPS
    const MAX_DT = 0.2;                  // clamp long frames (seconds)

    // Camera / projection
    const FOV_DEG = 70.0;                // horizontal field of view
    const HALF_FOV_DEG = 35.0;

    // World distances (arbitrary units)
    const SPAWN_DIST = 16.0;
    const SPAWN_DIST_JITTER = 3.0;
    const ATTACK_DIST = 2.0;
    const DANGER_DIST = 7.0;             // off-screen warning threshold

    // Player
    const PLAYER_MAX_HP = 5;
    const RELOAD_TIME = 0.7;             // crossbow reload (s)
    const BOLT_SPEED = 45.0;             // units per second
    const MISS_FLIGHT_DIST = 14.0;       // visual distance of a missed bolt
    const ZOMBIE_HALF_WIDTH = 0.55;      // hit box half width at scale 1 (units)
    const AIM_ASSIST_DEG = 2.5;          // extra tolerance added to the hit cone
    const MANUAL_AIM_ASSIST_DEG = 10.0;  // manual mode: half a MANUAL_STEP_DEG, so one step always lines up

    // Zombies
    const ATTACK_INTERVAL = 1.5;         // seconds between two hits
    const FIRST_ATTACK_DELAY = 0.6;
    const DEATH_TIME = 0.45;
    const HIT_FLASH_TIME = 0.12;

    // Compass
    const HEADING_SMOOTHING = 0.45;      // part of the new reading applied each sample (0..1)
    const HEADING_POLL_EVERY = 1;        // read the compass every N frames
    const COMPASS_TIMEOUT = 3.0;         // seconds without heading before manual fallback
    const MANUAL_STEP_DEG = 20.0;

    // Flow
    const WAVE_INTRO_TIME = 2.2;
    const WAVE_CLEAR_TIME = 2.0;
    const RESULT_DELAY = 1.6;            // time on the game over overlay before the result screen
    const DAMAGE_FLASH_TIME = 0.35;
    const CAMPAIGN_LEVELS = 10;

    // Screen
    const BACKLIGHT_MS = 1000;           // during a game, lights the screen again this often (ms)

    // Modes
    const MODE_SURVIVAL = 0;
    const MODE_CAMPAIGN = 1;

    // Game states
    const STATE_WAVE_INTRO = 0;
    const STATE_PLAYING = 1;
    const STATE_WAVE_CLEAR = 2;
    const STATE_GAME_OVER = 3;
    const STATE_VICTORY = 4;

    // Events raised by the model during one update (bit mask)
    const EV_SHOT = 1;
    const EV_HIT = 2;
    const EV_KILL = 4;
    const EV_DAMAGE = 8;
    const EV_WAVE_CLEAR = 16;
    const EV_GAME_OVER = 32;
    const EV_VICTORY = 64;
    const EV_MISS = 128;
}
