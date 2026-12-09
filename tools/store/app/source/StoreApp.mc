import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Store build: plays scripted clips of the real game for the store GIFs (tools/store/make_store.py).
// GameModel, GameRenderer, ResultView, TitleView and ZombieGlanceView are the game's own: the clips
// only place the zombies, turn the player and pull the trigger at chosen frames.
//
// Timeline, so that tools/store/capture.ps1 grabs every frame without touching the simulator:
//   SYNC_MS of magenta (the capture finds the screen and the start time there),
//   then one frame every SLOT_MS: for each clip a cyan separator, then its frames,
//   then yellow (the end).
class StoreApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary or Null) as Void {
        Math.srand(20261209);
        // The records shown by the result screen and the glance.
        Prefs.setNumber(Prefs.KEY_BEST_SCORE, 3450);
        Prefs.setNumber(Prefs.KEY_BEST_WAVE, 7);
        Prefs.setNumber(Prefs.KEY_CAMPAIGN_LEVEL, 4);
        Prefs.setBool(Prefs.KEY_CAMPAIGN_DONE, false);
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new StoreView(), new WatchUi.BehaviorDelegate()];
    }
}

// No random spawns: the clips place every zombie themselves.
class ScriptDirector extends WaveDirector {
    var done as Boolean = true;      // nothing left to come: killing the last zombie clears the wave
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

    // The clips, in the order of the timeline (their lengths are in _lengths).
    const CLIP_AIM = 0;
    const CLIP_SIDES = 1;
    const CLIP_BOSS = 2;
    const CLIP_WAVES = 3;
    const CLIP_RECORD = 4;
    const CLIP_GLANCE = 5;

    // Where the simulator draws a glance on the fr57042mm (simulator.json), centred vertically.
    const GLANCE_ICON_X = 53;
    const GLANCE_ICON_W = 54;
    const GLANCE_X = 114;
    const GLANCE_W = 257;
    const GLANCE_H = 113;

    private var _lengths as Array<Number>;
    private var _timer as Timer.Timer;
    private var _start as Number = 0;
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
    private var _logged as Number = -1;

    function initialize() {
        View.initialize();
        _lengths = [34, 32, 52, 52, 38, 54] as Array<Number>;
        _timer = new Timer.Timer();
        _renderer = new GameRenderer();
        _compass = new HeadingProvider(false);   // compass mode, never started: only read by the overlays
        _director = new ScriptDirector();
        _m = new GameModel(Config.MODE_SURVIVAL, 1);
    }

    function onShow() as Void {
        _start = System.getTimer();
        _timer.start(method(:onTick), 40, true);
    }

    function onHide() as Void {
        _timer.stop();
    }

    function onTick() as Void {
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        var t = System.getTimer() - _start;
        if (t < SYNC_MS) {
            _fill(dc, COL_SYNC);
            dc.setColor(0x000000, 0x000000);
            dc.fillRectangle(SYNC_LINE, 0, 2, dc.getHeight());
            dc.fillRectangle(0, SYNC_LINE, dc.getWidth(), 2);
            return;
        }
        var slot = (t - SYNC_MS) / SLOT_MS;
        var c = 0;
        while (c < _lengths.size() && slot >= _lengths[c] + 1) {
            slot -= _lengths[c] + 1;
            c += 1;
        }
        if (c >= _lengths.size()) {
            _fill(dc, COL_END);
            return;
        }
        if (slot == 0) {
            _fill(dc, COL_SEP);
            return;
        }
        var f = slot - 1;
        _advance(c, f);
        _draw(dc);
        // When each frame was first drawn, in ms after the start of its slot (make_store.py checks it).
        var key = c * 1000 + f;
        if (key != _logged) {
            _logged = key;
            System.println("FRAME " + c.toString() + " " + f.toString() + " " + ((t - SYNC_MS) % SLOT_MS).toString()
                + " " + (System.getTimer() - _start - t).toString());
        }
    }

    // ---- Timeline ----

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
        if (_show == SHOW_RESULT && result != null) {
            result.onUpdate(dc);
        } else if (_show == SHOW_TITLE && title != null) {
            title.onUpdate(dc);
        } else if (_show == SHOW_GLANCE) {
            _drawGlance(dc);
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
        } else if (c == CLIP_BOSS) {
            // Campaign, level 10: the intro, facing away from the boss so that the text stays clear.
            // Then the player turns to it and puts three bolts in it (3 of its 8 hit points left).
            _newGame(Config.MODE_CAMPAIGN, 10);
            _m.score = 2150;
            _m.hp = 3;
            _m.heading = 340.0;
            _m.state = Config.STATE_WAVE_INTRO;
            _m.stateTime = Config.WAVE_INTRO_TIME - 1.0;
            _director.boss = true;
            var boss = _zombie(ZombieKind.BOSS, 3.0, 9.0, 1.25, 0.0);
            boss.hp = 3;
        } else if (c == CLIP_WAVES) {
            // Survival: the last zombie of wave 4, "Wave cleared!", then wave 5 comes in.
            _newGame(Config.MODE_SURVIVAL, 4);
            _m.score = 760;
            _m.comboHits = 5;
            _m.hp = 4;
            _m.heading = 358.0;
            _zombie(ZombieKind.WALKER, 358.0, 6.0, 1.18, 0.4);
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
        } else {
            // The glance, the title screen, then the start of a first game.
            _newGame(Config.MODE_SURVIVAL, 1);
            _m.state = Config.STATE_WAVE_INTRO;
            _director.done = false;
            _glance = new ZombieGlanceView();
            _title = new TitleView();
            _icon = WatchUi.loadResource(Rez.Drawables.LauncherIcon) as BitmapResource;
            if (Graphics has :createBufferedBitmap) {
                _glanceBmp = Graphics.createBufferedBitmap({:width => GLANCE_W, :height => GLANCE_H}).get() as BufferedBitmap;
            }
            _show = SHOW_GLANCE;
        }
    }

    // Called after each update of the model (and once on the first frame). Times are in seconds.
    private function _script(c as Number, k as Number) as Void {
        if (c == CLIP_AIM) {
            _m.heading = k < _k(1.2) ? _turn(k, 0.2, 0.9, 320.0, 350.0) : _turn(k, 1.4, 2.4, 350.0, 28.0);
            if (k == _k(1.0) || k == _k(2.5)) {
                _m.shoot();
            }
        } else if (c == CLIP_SIDES) {
            _m.heading = _turn(k, 1.5, 2.1, 0.0, 80.0);
            if (k == _k(2.3)) {
                _m.shoot();
            }
        } else if (c == CLIP_BOSS) {
            _m.heading = _turn(k, 1.0, 1.6, 340.0, 3.0);
            if (k == _k(1.8) || k == _k(2.6) || k == _k(3.4)) {
                _m.shoot();
            }
        } else if (c == CLIP_WAVES) {
            _m.heading = _turn(k, 3.3, 4.0, 358.0, 16.0);
            if (k == _k(0.3) || k == _k(4.2)) {
                _m.shoot();
            }
            // Shorter overlays than in the game, to keep the GIF short. The zombies of wave 5 wait
            // at the horizon during its intro, then walk in.
            if (_m.state == Config.STATE_WAVE_CLEAR && _m.stateTime == 0.0) {
                _m.stateTime = Config.WAVE_CLEAR_TIME - 1.0;
            }
            if (_m.state == Config.STATE_WAVE_INTRO && _m.stateTime == 0.0) {
                _m.stateTime = Config.WAVE_INTRO_TIME - 1.2;
                _zombie(ZombieKind.WALKER, 342.0, 16.5, 1.24, 0.2);
                _zombie(ZombieKind.RUNNER, 16.0, 18.0, 1.24, 1.0);
                _zombie(ZombieKind.BRUTE, 40.0, 17.0, 1.24, 2.1);
            }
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
            // The model ran during the glance and the title: the first wave starts afresh at 3 s.
            // "Turn around to aim": the player turns to a walker and shoots it once the intro is over.
            if (k == _k(1.5)) {
                _show = SHOW_TITLE;
            } else if (k == _k(3.0)) {
                _show = SHOW_GAME;
                _m.state = Config.STATE_WAVE_INTRO;
                _m.stateTime = 0.6;
                _m.heading = 0.0;
                _zombie(ZombieKind.WALKER, 336.0, 8.0, 1.0, 0.6);
                _zombie(ZombieKind.RUNNER, 22.0, 14.0, 1.0, 1.4);
            }
            if (k > _k(3.0)) {
                _m.heading = _turn(k, 3.6, 4.3, 0.0, 336.0);
            }
            if (k == _k(4.7)) {
                _m.shoot();
            }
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
