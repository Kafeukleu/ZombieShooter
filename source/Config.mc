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
    const RANGED_DIST = 6.0;             // spitters stop there and attack from afar
    const SPIT_FIRST_DELAY = 1.6;
    const SPIT_INTERVAL = 2.5;
    const SPIT_WINDUP = 1.0;             // visible wind-up before a spit lands
    const SPIT_FLIGHT = 0.35;            // the last part of the wind-up: the blob flies at the player
    const BURST_ANGLE_DEG = 20.0;        // a bloater bursting hurts the zombies this close to it...
    const BURST_DIST = 2.5;              // ...and at most this far in front of or behind it

    // Adventure: crates and powers
    const PICKUP_LIFE = 9.0;
    const PICKUP_BLINK = 2.0;            // blinks for the last seconds of its life
    const PICKUP_MIN_DIST = 4.0;
    const PICKUP_MAX_DIST = 12.0;
    const PICKUP_HALF_WIDTH = 0.6;       // hit box half width (units)
    const PICKUP_COLLECT_TIME = 0.5;     // the collected crate's animation
    const PICKUP_MAX = 3;                // at most this many crates at once
    const SCRAP_CRATE = 10;
    const BOMB_DIST = 8.0;
    const BOMB_DAMAGE = 3;
    const BOMB_FLASH_TIME = 0.5;
    const FREEZE_TIME = 4.0;
    const RAPID_TIME = 6.0;
    const RAPID_RELOAD_MUL = 0.35;
    const SHIELD_TIME = 8.0;
    const RADIO_TIME = 3.8;              // a radio line stays this long on screen

    // Toilet mode: Survival for a seated player, the zombies only come from the front
    const TOILET_HALF_ARC_DEG = 80.0;    // they spawn within +/- this of the front (160 deg in all)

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
    const CAMPAIGN_LEVELS = 12;
    const LEVELS_PER_WORLD = 3;
    const WORLDS = 4;

    // Screen
    const BACKLIGHT_MS = 1000;           // during a game, lights the screen again this often (ms)

    // Modes
    const MODE_SURVIVAL = 0;
    const MODE_CAMPAIGN = 1;
    const MODE_TOILET = 2;               // Survival, seated: zombies on a front arc only

    // Game states
    const STATE_WAVE_INTRO = 0;
    const STATE_PLAYING = 1;
    const STATE_WAVE_CLEAR = 2;
    const STATE_GAME_OVER = 3;
    const STATE_VICTORY = 4;
    const STATE_INTERMISSION = 5;        // adventure: between two levels (workshop, story)

    // Events raised by the model during one update (bit mask)
    const EV_SHOT = 1;
    const EV_HIT = 2;
    const EV_KILL = 4;
    const EV_DAMAGE = 8;
    const EV_WAVE_CLEAR = 16;
    const EV_GAME_OVER = 32;
    const EV_VICTORY = 64;
    const EV_MISS = 128;
    const EV_PICKUP = 256;               // a crate was collected
    const EV_POWER = 512;                // a power was fired
    const EV_BURST = 1024;               // a bloater burst
    const EV_BLOCKED = 2048;             // the shield stopped a hit
}
