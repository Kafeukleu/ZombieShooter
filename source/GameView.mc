import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// The in-game screen: runs the game loop, reads the compass and turns model events into
// vibrations and tones.
class GameView extends WatchUi.View {
    var model as GameModel;
    var compass as HeadingProvider;

    private var _renderer as GameRenderer;
    private var _timer as Timer.Timer;
    private var _running as Boolean = false;
    private var _lastMs as Number = 0;
    private var _recorded as Boolean = false;
    private var _newRecord as Boolean = false;
    private var _resultShown as Boolean = false;
    private var _vibe as Boolean;
    private var _sound as Boolean;

    function initialize(mode as Number, startWave as Number) {
        View.initialize();
        model = new GameModel(mode, startWave);
        compass = new HeadingProvider(Prefs.manualControl());
        _renderer = new GameRenderer();
        _timer = new Timer.Timer();
        _vibe = Prefs.vibration();
        _sound = Prefs.sound();
    }

    function onShow() as Void {
        if (_resultShown) {
            return;
        }
        compass.start();
        _lastMs = System.getTimer();
        if (!_running) {
            _timer.start(method(:onTick), Config.FRAME_MS, true);
            _running = true;
        }
    }

    function onHide() as Void {
        _stopLoop();
    }

    function onUpdate(dc as Dc) as Void {
        _renderer.draw(dc, model, compass);
    }

    function onTick() as Void {
        var now = System.getTimer();
        var dt = (now - _lastMs) / 1000.0;
        _lastMs = now;
        dt = MathUtil.clampF(dt, 0.0, Config.MAX_DT);

        compass.update(dt);
        model.heading = compass.heading;
        model.update(dt);
        _handleEvents(model.consumeEvents());

        if (model.isOver() && model.stateTime >= Config.RESULT_DELAY) {
            _showResult();
            return;
        }
        WatchUi.requestUpdate();
    }

    // ---- Called by GameDelegate ----

    function shoot() as Void {
        model.shoot();
    }

    // Manual rotation. Returns false when the compass drives the view.
    function turn(deltaDeg as Float) as Boolean {
        if (!compass.manual || model.isOver()) {
            return false;
        }
        compass.rotate(deltaDeg);
        model.heading = compass.heading;
        WatchUi.requestUpdate();
        return true;
    }

    function pause() as Void {
        if (model.isOver()) {
            return;
        }
        WatchUi.pushView(Nav.buildPauseMenu(), new PauseDelegate(self), WatchUi.SLIDE_UP);
    }

    // Saves the score once (end of game or quitting from the pause menu).
    function recordIfNeeded() as Void {
        if (!_recorded) {
            _recorded = true;
            _newRecord = Prefs.recordResult(model);
        }
    }

    // ---- Internals ----

    private function _stopLoop() as Void {
        if (_running) {
            _timer.stop();
            _running = false;
        }
        compass.stop();
    }

    private function _showResult() as Void {
        _resultShown = true;
        _stopLoop();
        recordIfNeeded();
        WatchUi.switchToView(new ResultView(model, _newRecord), new ResultDelegate(model.mode), WatchUi.SLIDE_UP);
    }

    private function _handleEvents(ev as Number) as Void {
        if (ev == 0) {
            return;
        }
        // Progress and records
        if ((ev & Config.EV_WAVE_CLEAR) != 0 && model.isCampaign() && (ev & Config.EV_VICTORY) == 0) {
            Prefs.onCampaignLevelCleared(model.wave);
        }
        if ((ev & Config.EV_VICTORY) != 0) {
            Prefs.onCampaignWon();
            recordIfNeeded();
        }
        if ((ev & Config.EV_GAME_OVER) != 0) {
            recordIfNeeded();
        }

        // Feedback: the most important event wins.
        if ((ev & Config.EV_GAME_OVER) != 0) {
            _vibrate(100, 700);
            _tone(Attention.TONE_FAILURE);
        } else if ((ev & Config.EV_VICTORY) != 0) {
            _vibrate(60, 400);
            _tone(Attention.TONE_SUCCESS);
        } else if ((ev & Config.EV_DAMAGE) != 0) {
            _vibrate(100, 300);
            _tone(Attention.TONE_ALERT_LO);
        } else if ((ev & Config.EV_WAVE_CLEAR) != 0) {
            _vibrate(50, 200);
            _tone(Attention.TONE_SUCCESS);
        } else if ((ev & Config.EV_KILL) != 0) {
            _vibrate(60, 80);
            _tone(Attention.TONE_KEY);
        } else if ((ev & Config.EV_SHOT) != 0) {
            _vibrate(25, 30);
        }
    }

    private function _vibrate(duty as Number, ms as Number) as Void {
        if (_vibe && (Attention has :vibrate)) {
            Attention.vibrate([new Attention.VibeProfile(duty, ms)] as Array<Attention.VibeProfile>);
        }
    }

    private function _tone(tone as Attention.Tone) as Void {
        if (_sound && (Attention has :playTone)) {
            Attention.playTone(tone);
        }
    }
}

// Inputs during the game.
class GameDelegate extends WatchUi.BehaviorDelegate {
    private var _view as GameView;

    function initialize(view as GameView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    // START / ENTER: fire
    function onSelect() as Boolean {
        _view.shoot();
        return true;
    }

    // Tap on touch screens: fire
    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        _view.shoot();
        return true;
    }

    // DOWN: turn right (manual mode)
    function onNextPage() as Boolean {
        return _view.turn(Config.MANUAL_STEP_DEG);
    }

    // UP: turn left (manual mode)
    function onPreviousPage() as Boolean {
        return _view.turn(-Config.MANUAL_STEP_DEG);
    }

    // Swipes rotate the view in manual mode (swipe left = turn right, like dragging the world).
    function onSwipe(swipeEvent as WatchUi.SwipeEvent) as Boolean {
        var dir = swipeEvent.getDirection();
        if (dir == WatchUi.SWIPE_LEFT) {
            return _view.turn(Config.MANUAL_STEP_DEG);
        } else if (dir == WatchUi.SWIPE_RIGHT) {
            return _view.turn(-Config.MANUAL_STEP_DEG);
        }
        return false;
    }

    function onBack() as Boolean {
        _view.pause();
        return true;
    }

    function onMenu() as Boolean {
        _view.pause();
        return true;
    }
}
