import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Store build: plays scripted clips of the real game for the store GIFs (tools/store/make_store.py).
// GameModel, GameRenderer, StoryView, the workshop and main menus (Menu2), ResultView, TitleView and
// ZombieGlanceView are the game's own: the clips only place the enemies and crates, turn the player,
// pull the trigger, fire the powers and pick the menu items at chosen frames.
//
// Timeline, so that tools/store/capture.ps1 grabs every frame without touching the simulator:
//   SYNC_MS of magenta (the capture finds the screen and the start time there),
//   then one frame every SLOT_MS: for each clip a cyan separator, then its frames,
//   then yellow (the end).
// The menus are real Menu2 views, pushed on top of this one for their frames (_isMenuFrame): the timer
// plays the script while they show, and pops them after.
class StoreApp extends Application.AppBase {
    // The adventure's scrap when the workshop clip opens it.
    const SCRAP = 75;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary or Null) as Void {
        Math.srand(20261209);
        // The records and the adventure shown by the result screen, the glance and the menus. Set on
        // every play: the workshop clip spends scrap.
        Prefs.setNumber(Prefs.KEY_BEST_SCORE, 3450);
        Prefs.setNumber(Prefs.KEY_BEST_WAVE, 7);
        Prefs.setNumber(Prefs.KEY_TOILET_BEST, 1280);
        Prefs.setNumber(Prefs.KEY_TOILET_WAVE, 5);
        Prefs.setNumber(Prefs.KEY_CAMPAIGN_LEVEL, 7);
        Prefs.setBool(Prefs.KEY_CAMPAIGN_DONE, false);
        Prefs.setScrap(SCRAP);
        Prefs.setUpgrades(Adventure.noUpgrades());
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new StoreView(), new WatchUi.BehaviorDelegate()];
    }
}

// The store's hero image (W x H), drawn with the game's own scenery, enemies and weapon (WorldArt), one
// column at a time into a bitmap of the column's size: the layout is that of a W x H screen, moved left
// by offsetX. Every x of the scenery comes from projectX or _cx, or spans the whole width, so the columns
// meet without a seam.
class HeroRenderer extends WorldArt {
    const W = 1440;
    const H = 720;
    const WORLD_W = 360.0;            // the 70 degrees in view of a world: about the watch's 5.6 px a degree
    var offsetX as Number = 0;        // the left edge of the column drawn, in the hero
    var centerX as Float = 720.0;     // the middle of the world drawn, in the hero

    function initialize() {
        WorldArt.initialize();
    }

    function setup(dc as Dc) as Void {
        _w = W;
        _h = H;
        _cx = centerX - offsetX;
        _cy = H / 2.0;
        _s = H;
        _u = H / 240.0;
        _horizon = H * 0.50;
        _pxPerDeg = WORLD_W / Config.FOV_DEG;
        _round = false;
    }

    // A world: its scenery, its enemies and crates from the farthest to the nearest, the crossbow.
    function drawWorld(dc as Dc, m as GameModel) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        drawBackground(dc, m.heading, m.world);
        _frozen = false;
        var list = [] as Array<Zombie>;
        for (var i = 0; i < m.zombies.size(); i++) {
            var z = m.zombies[i];
            var j = list.size();
            list.add(z);
            while (j > 0 && list[j - 1].dist < z.dist) {
                list[j] = list[j - 1];
                j -= 1;
            }
            list[j] = z;
        }
        for (var p = 0; p < m.pickups.size(); p++) {
            var c = m.pickups[p];
            var ch = bodyHeight(c.dist, 1.0);
            drawPickup(dc, projectX(MathUtil.wrapDeg(c.bearing - m.heading)), groundY(c.dist), ch, c, m.time);
        }
        for (var k = 0; k < list.size(); k++) {
            var z = list[k];
            var rel = MathUtil.wrapDeg(z.bearing - m.heading);
            drawZombieFigure(dc, projectX(rel), groundY(z.dist), bodyHeight(z.dist, ZombieKind.scale(z.kind)), z);
        }
        _cx = W / 2.0 - offsetX;     // one crossbow, in the middle of the hero
        drawWeapon(dc, m);
    }
}

// No random spawns: the clips place every enemy themselves.
class ScriptDirector extends WaveDirector {
    var done as Boolean = true;      // nothing left to come: killing the last enemy clears the wave
    var boss as Boolean = false;

    function initialize() {
        WaveDirector.initialize();
    }

    function setupSurvival(wave as Number) as Void {
        done = false;
    }

    function setupCampaign(level as Number) as Void {
        done = false;
    }

    function update(dt as Float, alive as Number) as Number {
        return -1;
    }

    function isDone() as Boolean {
        return done;
    }

    function hasBoss() as Boolean {
        return boss;
    }
}

class StoreView extends WatchUi.View {
    const SYNC_MS = 3000;
    const SLOT_MS = 600;             // a frame shows 60 to 250 ms after its slot starts in the simulator
    // 10 frames per second (the game runs at 15): the store takes 150 KB per screenshot, and turning
    // redraws the whole screen.
    const DT = 0.1;
    const SYNC_LINE = 60;            // guide lines of the sync screen: the capture finds the screen's origin
    const COL_SYNC = 0xFF00FF;
    const COL_SEP = 0x00FFFF;
    const COL_END = 0xFFFF00;

    // What the screen shows.
    const SHOW_GAME = 0;
    const SHOW_RESULT = 1;
    const SHOW_TITLE = 2;
    const SHOW_GLANCE = 3;
    const SHOW_STORY = 4;
    const SHOW_MENU = 5;             // _menu, pushed on top of this view
    const SHOW_HERO = 6;             // a tile of the hero image

    // The clips, in the order of the timeline (their lengths are in _lengths).
    const CLIP_AIM = 0;
    const CLIP_WORLDS = 1;
    const CLIP_POWERS = 2;
    const CLIP_BOSS = 3;
    const CLIP_SIDES = 4;
    const CLIP_WORKSHOP = 5;
    const CLIP_RECORD = 6;
    const CLIP_GLANCE = 7;
    const CLIP_HERO = 8;             // not a clip: the tiles of the hero image (make_store.py hero)

    // CLIP_WORLDS: a level of each world, WORLD_FRAMES frames each: its intro, then a shot at SHOT_FRAME
    // (make_store.py keeps two frames of the intro: still frames are cheap, the action is not).
    const WORLD_FRAMES = 15;
    const SHOT_FRAME = 10;
    // CLIP_WORKSHOP: a page of the story, the workshop from frame SHOP_AT, the level from frame PLAY_AT.
    const SHOP_AT = 22;
    const PLAY_AT = 48;
    const SHOP_LEVEL = 7;
    // CLIP_GLANCE: the glance, the title screen from frame TITLE_AT, the main menu from frame MENU_AT.
    const TITLE_AT = 15;
    const MENU_AT = 27;

    // CLIP_HERO: the hero in columns of HERO_COL x 720 px, each shown in HERO_ROWS tiles of HERO_COL x
    // HERO_TILE px, in the middle of the round screen at (HERO_TILE_X, HERO_TILE_Y). A column takes
    // HERO_SLOTS frames: black while the column is drawn, then its tiles from the top: frame f is the
    // tile of column f / HERO_SLOTS, row f % HERO_SLOTS - 1. A world takes a quarter of the width
    // (HeroRenderer.WORLD_W). The bitmap is HERO_PAD px wider than a column: the simulator darkens the
    // last column of pixels of a drawn bitmap, and make_store.py keeps the first HERO_COL.
    const HERO_WORLD_W = 360;
    const HERO_PAD = 2;
    const HERO_COL = 180;
    const HERO_TILE = 240;
    const HERO_ROWS = 3;
    const HERO_SLOTS = 4;            // HERO_ROWS + 1
    const HERO_TILE_X = 105;
    const HERO_TILE_Y = 75;

    // A radio line that has no text (Story.radioText): no radio, unless a clip wants one.
    const RADIO_NONE = 99;

    // Where the simulator draws a glance on the fr57042mm (simulator.json), centred vertically.
    const GLANCE_ICON_X = 53;
    const GLANCE_ICON_W = 54;
    const GLANCE_X = 114;
    const GLANCE_W = 257;
    const GLANCE_H = 113;

    private var _lengths as Array<Number>;
    private var _timer as Timer.Timer;
    private var _start as Number = 0;
    private var _started as Boolean = false;
    private var _renderer as GameRenderer;
    private var _compass as HeadingProvider;
    private var _m as GameModel;
    private var _director as ScriptDirector;
    private var _clip as Number = -1;
    private var _frame as Number = 0;
    private var _show as Number = 0;
    private var _result as ResultView or Null = null;
    private var _title as TitleView or Null = null;
    private var _glance as ZombieGlanceView or Null = null;
    private var _glanceBmp as BufferedBitmap or Null = null;
    private var _icon as BitmapResource or Null = null;
    private var _story as StoryView or Null = null;
    private var _menu as WatchUi.Menu2 or Null = null;        // the menu the script wants on screen
    private var _menuShown as WatchUi.Menu2 or Null = null;   // the menu on screen
    private var _logged as Number = -1;
    private var _hero as HeroRenderer or Null = null;
    // Two columns: the one on screen and the next one (column k in bitmap k % 2).
    private var _heroBmps as Array<BufferedBitmap or Null> = [null, null] as Array<BufferedBitmap or Null>;
    private var _heroCols as Array<Number> = [-1, -1] as Array<Number>;

    function initialize() {
        View.initialize();
        // aim, worlds (4 x WORLD_FRAMES), powers, boss, sides, workshop (PLAY_AT + 16), record,
        // glance (MENU_AT + 25), hero (1440 / HERO_COL x HERO_SLOTS)
        _lengths = [34, 60, 34, 38, 32, 64, 38, 52, 32] as Array<Number>;
        _timer = new Timer.Timer();
        _renderer = new GameRenderer();
        _compass = new HeadingProvider(false);   // compass mode, never started: only read by the overlays
        _director = new ScriptDirector();
        _m = new GameModel(Config.MODE_SURVIVAL, 1);
    }

    function onShow() as Void {
        // Shown again when a menu of the timeline closes: the timeline goes on.
        if (!_started) {
            _started = true;
            _start = System.getTimer();
            _timer.start(method(:onTick), 40, true);
        }
    }

    // The timer keeps running under the menus.
    function onTick() as Void {
        var t = System.getTimer() - _start;
        var at = _at(t);
        var c = at[0];
        var f = at[1];
        if (c >= 0 && c < _lengths.size() && f >= 0 && _isMenuFrame(c, f)) {
            _advance(c, f);
            var menu = _menu;
            if (menu != null && menu != _menuShown) {
                // A new menu, or the same one opened at another item: setFocus moves the highlight of a
                // menu on screen, but does not scroll it.
                if (_menuShown == null) {
                    WatchUi.pushView(menu, new WatchUi.Menu2InputDelegate(), WatchUi.SLIDE_IMMEDIATE);
                } else {
                    WatchUi.switchToView(menu, new WatchUi.Menu2InputDelegate(), WatchUi.SLIDE_IMMEDIATE);
                }
                _menuShown = menu;
            }
            _log(c, f, t, 0);
        } else if (_menuShown != null) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _menuShown = null;
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        var t = System.getTimer() - _start;
        var at = _at(t);
        var c = at[0];
        var f = at[1];
        if (c < 0) {
            _fill(dc, COL_SYNC);
            dc.setColor(0x000000, 0x000000);
            dc.fillRectangle(SYNC_LINE, 0, 2, dc.getHeight());
            dc.fillRectangle(0, SYNC_LINE, dc.getWidth(), 2);
            return;
        }
        if (c >= _lengths.size()) {
            _fill(dc, COL_END);
            return;
        }
        if (f < 0) {
            _fill(dc, COL_SEP);
            return;
        }
        if (_isMenuFrame(c, f)) {
            return;     // onTick shows the menu
        }
        _advance(c, f);
        _draw(dc);
        _log(c, f, t, System.getTimer() - _start - t);
        if (c == CLIP_HERO && f % HERO_SLOTS == 0) {
            // After the log: this frame is not used, and its tiles have the slots after it.
            _heroPrep(f / HERO_SLOTS);
        }
    }

    // ---- Timeline ----

    // Where the timeline is t ms after the start: [clip, frame]. Clip -1 is the sync screen, clip
    // _lengths.size() the end; frame -1 is the clip's separator.
    private function _at(t as Number) as [Number, Number] {
        if (t < SYNC_MS) {
            return [-1, 0];
        }
        var slot = (t - SYNC_MS) / SLOT_MS;
        var c = 0;
        while (c < _lengths.size() && slot >= _lengths[c] + 1) {
            slot -= _lengths[c] + 1;
            c += 1;
        }
        return [c, slot - 1];
    }

    private function _isMenuFrame(c as Number, f as Number) as Boolean {
        return (c == CLIP_WORKSHOP && f >= SHOP_AT && f < PLAY_AT) || (c == CLIP_GLANCE && f >= MENU_AT);
    }

    // When each frame was first drawn, in ms after the start of its slot (make_store.py checks it).
    private function _log(c as Number, f as Number, t as Number, late as Number) as Void {
        var key = c * 1000 + f;
        if (key != _logged) {
            _logged = key;
            System.println("FRAME " + c.toString() + " " + f.toString() + " " + ((t - SYNC_MS) % SLOT_MS).toString()
                + " " + late.toString());
        }
    }

    private function _advance(c as Number, f as Number) as Void {
        if (c != _clip) {
            _clip = c;
            _frame = 0;
            _show = SHOW_GAME;
            _setup(c);
            _script(c, 0);
        }
        while (_frame < f) {
            _frame += 1;
            _m.update(DT);
            _m.consumeEvents();
            _script(c, _frame);
        }
    }

    private function _draw(dc as Dc) as Void {
        var result = _result;
        var title = _title;
        var story = _story;
        if (_show == SHOW_RESULT && result != null) {
            result.onUpdate(dc);
        } else if (_show == SHOW_TITLE && title != null) {
            title.onUpdate(dc);
        } else if (_show == SHOW_GLANCE) {
            _drawGlance(dc);
        } else if (_show == SHOW_STORY && story != null) {
            story.onUpdate(dc);
        } else if (_show == SHOW_HERO) {
            _drawHeroTile(dc);
        } else {
            _renderer.draw(dc, _m, _compass);
        }
    }

    private function _fill(dc as Dc, color as Number) as Void {
        dc.setColor(color, color);
        dc.clear();
    }

    // ---- The clips ----

    private function _setup(c as Number) as Void {
        if (c == CLIP_AIM) {
            // Survival, wave 3: turn to a walker and shoot it, turn on to a runner and shoot it.
            _newGame(Config.MODE_SURVIVAL, 3);
            _m.score = 420;
            _m.comboHits = 3;
            _m.heading = 320.0;
            _zombie(ZombieKind.WALKER, 350.0, 7.5, 1.12, 0.3);
            _zombie(ZombieKind.RUNNER, 28.0, 11.0, 1.12, 1.7);
            _zombie(ZombieKind.WALKER, 302.0, 14.0, 1.12, 2.4);
            _zombie(ZombieKind.BRUTE, 205.0, 15.0, 1.12, 0.9);
        } else if (c == CLIP_POWERS) {
            // Adventure, level 5 (the ruined town): a crate floats in front of the horde. The player shoots
            // it: a bomb goes to the power slot, and takes the whole horde when it comes close. No turning:
            // a turn redraws the whole screen, and the GIF has 150 KB.
            _newGame(Config.MODE_CAMPAIGN, 5);
            _m.score = 1830;
            _m.scrap = 48;
            _m.applyUpgrades([1, 1, 0, 0, 0] as Array<Number>);
            _m.hp = 4;
            _m.heading = 0.0;
            _m.spawnPickup(PickupKind.BOMB, 3.0, 5.0);
            _m.radio = Adventure.RADIO_CRATE;
            _m.radioTime = 0.0;
            _zombie(ZombieKind.CRAWLER, 344.0, 8.2, 0.7, 0.2);
            _zombie(ZombieKind.CRAWLER, 14.0, 9.0, 0.7, 1.1);
            _zombie(ZombieKind.WALKER, 334.0, 8.6, 0.7, 0.6);
            _zombie(ZombieKind.BRUTE, 24.0, 8.8, 0.7, 1.7);
            _zombie(ZombieKind.RUNNER, 190.0, 15.0, 0.3, 0.5);
        } else if (c == CLIP_BOSS) {
            // Adventure, level 12 (the lab), with every upgrade: the intro, facing away from the boss so that
            // the text stays clear. Then the player turns to Patient Zero and its bloaters: a spread of heavy
            // bolts bursts the bloaters, two more shots and it is the victory.
            _newGame(Config.MODE_CAMPAIGN, 12);
            _m.score = 9180;
            _m.scrap = 214;
            _m.applyUpgrades([3, 3, 2, 2, 3] as Array<Number>);
            _m.hp = 6;
            _m.power = PickupKind.FREEZE;
            _m.heading = 310.0;
            _m.state = Config.STATE_WAVE_INTRO;
            _m.stateTime = Config.WAVE_INTRO_TIME - 0.65;   // the level starts at frame 7
            _director.boss = true;
            var boss = _zombie(ZombieKind.BOSS, 3.0, 8.5, 1.0, 0.0);
            boss.setMaxHp(14);
            boss.hp = 6;
            _zombie(ZombieKind.BLOATER, 351.0, 6.5, 1.0, 0.4);
            _zombie(ZombieKind.BLOATER, 16.0, 7.5, 1.0, 1.3);
        } else if (c == CLIP_SIDES) {
            // A runner closes in from the right, out of sight (red arrow, radar), and bites.
            // The player turns round and shoots it point-blank; a walker is now close on the left.
            _newGame(Config.MODE_SURVIVAL, 6);
            _m.score = 1240;
            _m.comboHits = 2;
            _m.hp = 4;
            _zombie(ZombieKind.RUNNER, 80.0, 4.2, 1.3, 0.0);
            _zombie(ZombieKind.WALKER, 348.0, 9.0, 1.3, 1.1);
            _zombie(ZombieKind.WALKER, 225.0, 8.5, 1.3, 2.0);
            _zombie(ZombieKind.WALKER, 20.0, 15.0, 1.3, 0.5);
        } else if (c == CLIP_WORKSHOP) {
            // The story page of the next world, typed out on its scenery.
            _story = new StoryView(Story.pagesForLevel(SHOP_LEVEL), Adventure.worldOf(SHOP_LEVEL), method(:onStoryDone));
            _show = SHOW_STORY;
        } else if (c == CLIP_RECORD) {
            // Survival, wave 7, last hit point: one more kill (3450), then a brute ends the game.
            _newGame(Config.MODE_SURVIVAL, 7);
            _m.score = 3440;
            _m.kills = 41;
            _m.hp = 1;
            _zombie(ZombieKind.WALKER, 2.0, 4.5, 1.36, 0.8);
            var brute = _zombie(ZombieKind.BRUTE, 300.0, Config.ATTACK_DIST, 1.36, 0.0);
            brute.state = ZState.ATTACK;
            brute.attackTimer = 1.2;
        } else if (c == CLIP_GLANCE) {
            // The glance, the title screen, then the main menu.
            _newGame(Config.MODE_SURVIVAL, 1);
            _glance = new ZombieGlanceView();
            _title = new TitleView();
            _icon = WatchUi.loadResource(Rez.Drawables.LauncherIcon) as BitmapResource;
            if (Graphics has :createBufferedBitmap) {
                _glanceBmp = Graphics.createBufferedBitmap({:width => GLANCE_W, :height => GLANCE_H}).get() as BufferedBitmap;
            }
            _show = SHOW_GLANCE;
        } else if (c == CLIP_HERO) {
            _heroStart();
            _show = SHOW_HERO;
        }
        // CLIP_WORLDS: _script sets up each world.
    }

    private function _heroStart() as Void {
        if (_hero != null) {
            return;
        }
        _glanceBmp = null;
        _glance = null;
        _title = null;
        _result = null;
        _menu = null;
        _hero = new HeroRenderer();
        if (Graphics has :createBufferedBitmap) {
            for (var i = 0; i < 2; i++) {
                _heroBmps[i] = Graphics.createBufferedBitmap({:width => HERO_COL + HERO_PAD,
                    :height => HERO_ROWS * HERO_TILE}).get() as BufferedBitmap;
            }
        }
    }

    // Draws column col of the hero into its bitmap, if it is not there yet: in the first slot of the
    // column, after that frame is drawn and logged. Drawn with a tile, a column held it up (more than a
    // slot for Lick Attack!), and the capture got the frame before, which the app's timing did not see.
    private function _heroPrep(col as Number) as Void {
        _heroStart();
        var k = col % 2;
        var hero = _hero;
        var bmp = _heroBmps[k];
        if (_heroCols[k] == col || hero == null || bmp == null) {
            return;
        }
        _heroCols[k] = col;
        var w = col * HERO_COL / HERO_WORLD_W;
        hero.offsetX = col * HERO_COL;
        hero.centerX = (HERO_WORLD_W * w + HERO_WORLD_W / 2).toFloat();
        hero.drawWorld(bmp.getDc(), _heroWorld(w));
    }

    // A tile of the hero, or black in the first slot of a column (onUpdate draws the column then).
    private function _drawHeroTile(dc as Dc) as Void {
        _fill(dc, 0x000000);
        var col = _frame / HERO_SLOTS;
        var row = _frame % HERO_SLOTS - 1;
        if (row < 0) {
            return;
        }
        _heroPrep(col);
        var bmp = _heroBmps[col % 2];
        if (bmp != null) {
            dc.drawBitmap(HERO_TILE_X, HERO_TILE_Y - row * HERO_TILE, bmp);
        }
    }

    // The hero: the four worlds side by side, a quarter of the width each, under one horizon, with their
    // enemies, and the crossbow with its upgrades in the middle. Each world shows its 70 degrees in view
    // around its own heading, chosen for its sky (the moon, or the sun of Lick Attack!) and its props.
    // Enemies: x = 5.1 px a degree from the middle of the world, height = 1037 px x scale / distance.
    private function _heroWorld(w as Number) as GameModel {
        var headings = [110.0, 200.0, 245.0, 285.0] as Array<Float>;
        var h = headings[w];
        var m = new GameModel(Config.MODE_CAMPAIGN, 2 + 3 * w);
        m.heading = h;
        m.time = 5.0;
        m.zombies = [] as Array<Zombie>;
        m.pickups = [] as Array<Pickup>;
        m.applyUpgrades([1, 1, 1, 1, 0] as Array<Number>);
        m.shots = 2;                 // a heavy bolt is loaded (red head)
        if (w == 0) {
            // Moon and house (cottage) left clear
            _heroZombie(m, ZombieKind.RUNNER, h - 25.0, 9.0, 1.8);
            _heroZombie(m, ZombieKind.WALKER, h + 22.0, 13.0, 2.6);
            _heroZombie(m, ZombieKind.WALKER, h + 3.0, 5.0, 0.4);
        } else if (w == 1) {
            // The moon at -20 and the building at +28 left clear
            _heroZombie(m, ZombieKind.RUNNER, h - 27.0, 12.0, 1.3);
            _heroZombie(m, ZombieKind.BRUTE, h + 4.0, 6.5, 0.2);
            m.pickups.add(new Pickup(PickupKind.BOMB, h - 14.0, 7.0));
            _heroZombie(m, ZombieKind.CRAWLER, h + 20.0, 4.5, 0.9);
        } else if (w == 2) {
            // Between the willow (-17), the moon (-5) and the mossy tree (+17)
            _heroZombie(m, ZombieKind.WALKER, h + 28.0, 12.0, 0.7);
            _heroZombie(m, ZombieKind.RUNNER, h - 28.0, 14.0, 2.0);
            var s = _heroZombie(m, ZombieKind.SPITTER, h + 1.0, 5.5, 0.0);
            s.state = ZState.ATTACK;
            s.attackTimer = 0.4;     // its throat glows
        } else {
            // The lab (castle) at -23 left clear
            var boss = _heroZombie(m, ZombieKind.BOSS, h - 2.0, 7.5, 0.6);
            boss.setMaxHp(14);
            boss.hp = 11;
            _heroZombie(m, ZombieKind.BLOATER, h + 22.0, 5.5, 0.5);
            _heroZombie(m, ZombieKind.CRAWLER, h - 15.0, 4.2, 1.4);
        }
        return m;
    }

    private function _heroZombie(m as GameModel, kind as Number, bearing as Float, dist as Float, phase as Float) as Zombie {
        var z = new Zombie(kind, bearing, dist, 1.0);
        z.animPhase = phase;
        m.zombies.add(z);
        return z;
    }

    function onStoryDone() as Void {
    }

    // Called after each update of the model (and once on the first frame). Times are in seconds.
    private function _script(c as Number, k as Number) as Void {
        if (c == CLIP_AIM) {
            _m.heading = k < _k(1.2) ? _turn(k, 0.2, 0.9, 320.0, 350.0) : _turn(k, 1.4, 2.4, 350.0, 28.0);
            if (k == _k(1.0) || k == _k(2.5)) {
                _m.shoot();
            }
        } else if (c == CLIP_WORLDS) {
            var j = k % WORLD_FRAMES;
            if (j == 0) {
                _setupWorld(k / WORLD_FRAMES);
            } else if (j == SHOT_FRAME) {
                _m.shoot();
            }
        } else if (c == CLIP_POWERS) {
            if (k == _k(1.0)) {
                _m.shoot();
            }
            if (_m.power == PickupKind.BOMB && _m.radio == Adventure.RADIO_CRATE) {
                // The crate is open: the radio tells how to fire the power.
                _m.radio = Adventure.RADIO_POWER;
                _m.radioTime = 0.0;
            }
            if (k == _k(2.3)) {
                _m.usePower();
            }
        } else if (c == CLIP_BOSS) {
            _m.heading = _turn(k, 0.6, 1.1, 310.0, 2.0);
            if (_m.state == Config.STATE_PLAYING && _m.radio == RADIO_NONE && k < _k(1.7)) {
                // The boss's name, while the player turns to it; gone before it covers its head.
                _m.radio = Adventure.RADIO_BOSS + 3;
                _m.radioTime = 0.0;
            } else if (k == _k(1.7)) {
                _m.radio = RADIO_NONE;
                _m.radioTime = -1000.0;
            }
            if (k == _k(1.2) || k == _k(1.7) || k == _k(2.2)) {
                _m.shoot();
            }
        } else if (c == CLIP_SIDES) {
            _m.heading = _turn(k, 1.5, 2.1, 0.0, 80.0);
            if (k == _k(2.3)) {
                _m.shoot();
            }
        } else if (c == CLIP_WORKSHOP) {
            _scriptWorkshop(k);
        } else if (c == CLIP_RECORD) {
            _m.heading = _turn(k, 0.5, 1.2, 0.0, 316.0);
            if (k == _k(0.3)) {
                _m.shoot();
            }
            // The result screen after 0.5 s of GAME OVER (1.6 s in the game).
            if (_m.state == Config.STATE_GAME_OVER && _m.stateTime >= 0.49 && _show == SHOW_GAME) {
                _result = new ResultView(_m, true);
                _show = SHOW_RESULT;
            }
        } else if (c == CLIP_GLANCE) {
            if (k == TITLE_AT) {
                _show = SHOW_TITLE;
            } else if (k == MENU_AT) {
                // Opened on its second item, so that the three modes show.
                var menu = Nav.buildMainMenu();
                menu.setFocus(1);
                _menu = menu;
                _show = SHOW_MENU;
            } else if (k == MENU_AT + 8) {
                _focus(2);
            } else if (k == MENU_AT + 16) {
                _focus(0);
            }
        }
    }

    // One level of each world: its intro names the world, then the player shoots the enemy in front.
    // The weapon gets its upgrades along the way.
    private function _setupWorld(w as Number) as Void {
        var headings = [100.0, 160.0, 222.0, 300.0] as Array<Float>;
        var scores = [180, 1460, 4120, 7850] as Array<Number>;
        var scraps = [6, 38, 96, 170] as Array<Number>;
        var upgrades = [[0, 0, 0, 0, 0], [1, 0, 0, 0, 0], [2, 1, 0, 1, 0], [3, 2, 1, 1, 1]] as Array<Array<Number>>;
        var h = headings[w];
        _newGame(Config.MODE_CAMPAIGN, 2 + 3 * w);
        _m.startWave = 1;            // the intro names the world (GameRenderer._drawOverlay)
        _m.state = Config.STATE_WAVE_INTRO;
        _m.stateTime = Config.WAVE_INTRO_TIME - 0.95;    // the level starts at SHOT_FRAME
        _m.heading = h;
        _m.score = scores[w];
        _m.scrap = scraps[w];
        _m.applyUpgrades(upgrades[w]);
        // The next bolt is a heavy one, once the upgrade is there (its red tip shows on the weapon).
        var every = Adventure.heavyEvery(upgrades[w][Adventure.UP_HEAVY]);
        _m.shots = every > 0 ? every - 1 : 0;
        // The target is close (4.3): the bolt lands on the next frame.
        if (w == 0) {
            // The graveyard: walkers and a runner.
            _zombie(ZombieKind.WALKER, h - 3.0, 4.3, 1.0, 0.3);
            _zombie(ZombieKind.RUNNER, h + 19.0, 9.0, 1.0, 1.6);
            _zombie(ZombieKind.WALKER, h - 24.0, 11.5, 1.0, 2.2);
        } else if (w == 1) {
            // The ruined town: crawlers.
            _zombie(ZombieKind.CRAWLER, h + 2.0, 4.3, 1.0, 0.5);
            _zombie(ZombieKind.CRAWLER, h - 19.0, 7.5, 1.0, 1.9);
            _zombie(ZombieKind.BRUTE, h + 22.0, 10.0, 1.0, 0.8);
            _zombie(ZombieKind.WALKER, h - 8.0, 13.0, 1.0, 2.6);
        } else if (w == 2) {
            // The swamp: a spitter about to spit, the spread shot takes a walker and a crawler.
            var s = _zombie(ZombieKind.SPITTER, h + 24.0, Config.RANGED_DIST, 1.0, 0.0);
            s.state = ZState.ATTACK;
            s.attackTimer = 1.15;   // its throat glows from the second frame of the level
            _zombie(ZombieKind.WALKER, h - 2.0, 4.3, 1.0, 1.0);
            _zombie(ZombieKind.CRAWLER, h + 9.0, 5.5, 1.0, 0.4);
            _zombie(ZombieKind.SPITTER, h - 22.0, 10.0, 1.0, 2.0);
        } else {
            // The lab: a heavy bolt bursts a bloater next to a walker.
            _zombie(ZombieKind.BLOATER, h + 2.0, 4.3, 1.0, 0.6);
            _zombie(ZombieKind.WALKER, h + 14.0, 5.5, 1.0, 1.5);
            _zombie(ZombieKind.SPITTER, h - 20.0, 8.5, 1.0, 0.2);
            _zombie(ZombieKind.BLOATER, h - 6.0, 12.0, 1.0, 2.3);
        }
    }

    // The story page types out (faster than in the game), the workshop sells two upgrades, then the
    // level starts with them: the spread shot takes two walkers.
    private function _scriptWorkshop(k as Number) as Void {
        var story = _story;
        if (k < SHOP_AT) {
            if (k > 0 && story != null) {
                story.onTick();
                story.onTick();
                story.onTick();
            }
        } else if (k == SHOP_AT) {
            _story = null;
            _menu = Workshop.build(new AdventureFlow(FlowMode.RESUME, SHOP_LEVEL, null));
            _show = SHOW_MENU;
        } else if (k == SHOP_AT + 4) {
            _focus(1 + Adventure.UP_RELOAD);
        } else if (k == SHOP_AT + 8) {
            _buy(Adventure.UP_RELOAD);
        } else if (k == SHOP_AT + 12) {
            // The same workshop, opened at the spread shot (the menu on screen does not scroll).
            var menu = Workshop.build(new AdventureFlow(FlowMode.RESUME, SHOP_LEVEL, null));
            menu.setFocus(1 + Adventure.UP_SPREAD);
            _menu = menu;
        } else if (k == SHOP_AT + 16) {
            _buy(Adventure.UP_SPREAD);
        } else if (k == PLAY_AT) {
            _menu = null;
            _show = SHOW_GAME;
            var h = 225.0;
            _newGame(Config.MODE_CAMPAIGN, SHOP_LEVEL);
            _m.applyUpgrades(Prefs.upgrades());
            _m.scrap = Prefs.scrap();
            _m.score = 3260;
            _m.startWave = 1;
            _m.state = Config.STATE_WAVE_INTRO;
            _m.stateTime = Config.WAVE_INTRO_TIME - 0.6;
            _m.heading = h;
            _zombie(ZombieKind.WALKER, h - 3.0, 7.0, 1.0, 0.3);
            _zombie(ZombieKind.WALKER, h + 11.0, 8.5, 1.0, 1.2);
            _zombie(ZombieKind.SPITTER, h - 26.0, 12.0, 1.0, 0.7);
        } else if (k == PLAY_AT + 8) {
            _m.shoot();
        }
    }

    private function _focus(index as Number) as Void {
        var menu = _menu;
        if (menu != null) {
            menu.setFocus(index);
        }
    }

    // What WorkshopDelegate does when an upgrade is picked.
    private function _buy(id as Number) as Void {
        var menu = _menu;
        if (menu == null) {
            return;
        }
        var levels = Prefs.upgrades();
        Prefs.setScrap(Prefs.scrap() - Adventure.cost(id, levels[id]));
        levels[id] += 1;
        Prefs.setUpgrades(levels);
        var item = menu.getItem(id + 1);
        if (item != null) {
            item.setSubLabel(Workshop.subLabel(id, levels));
            menu.updateItem(item, id + 1);
        }
        if (menu has :setTitle) {
            menu.setTitle(Workshop.title());
        }
    }

    // The frame at t seconds.
    private function _k(t as Float) as Number {
        return (t / DT + 0.5).toNumber();
    }

    private function _newGame(mode as Number, wave as Number) as Void {
        _m = new GameModel(mode, wave);
        _director = new ScriptDirector();
        _m.director = _director;
        _m.state = Config.STATE_PLAYING;
        _m.stateTime = 0.0;
        _m.time = 5.0;
        _m.heading = 0.0;
        _m.zombies = [] as Array<Zombie>;
        _m.bolts = [] as Array<Bolt>;
        // No radio line unless the clip wants one: the level's line waits behind this one.
        _m.radio = RADIO_NONE;
        _m.radioTime = -1000.0;
    }

    private function _zombie(kind as Number, bearing as Float, dist as Float, speedMul as Float, phase as Float) as Zombie {
        var z = new Zombie(kind, bearing, dist, speedMul);
        z.animPhase = phase;
        _m.zombies.add(z);
        return z;
    }

    // Heading at frame k of a turn from h0 (t0 seconds) to h1 (t1 seconds), eased like the smoothed compass.
    private function _turn(k as Number, t0 as Float, t1 as Float, h0 as Float, h1 as Float) as Float {
        var t = k * DT;
        if (t <= t0) {
            return MathUtil.norm360(h0);
        }
        if (t >= t1) {
            return MathUtil.norm360(h1);
        }
        var s = (t - t0) / (t1 - t0);
        s = s * s * (3.0 - 2.0 * s);
        return MathUtil.norm360(h0 + MathUtil.wrapDeg(h1 - h0) * s);
    }

    // The launcher icon and the game's real glance view, laid out like the simulator draws a glance on
    // this watch, but in the middle of the screen, where the watch shows the selected glance.
    private function _drawGlance(dc as Dc) as Void {
        _fill(dc, 0x000000);
        var h = dc.getHeight();
        var icon = _icon;
        if (icon != null) {
            dc.drawBitmap(GLANCE_ICON_X + (GLANCE_ICON_W - icon.getWidth()) / 2, h / 2 - icon.getHeight() / 2, icon);
        }
        var glance = _glance;
        var bmp = _glanceBmp;
        if (glance != null && bmp != null) {
            var gdc = bmp.getDc();
            gdc.setColor(0x000000, 0x000000);
            gdc.clear();
            glance.onUpdate(gdc);
            dc.drawBitmap(GLANCE_X, h / 2 - GLANCE_H / 2, bmp);
        }
    }
}
