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
    private var _lastLightMs as Number = 0;
    private var _lightRefused as Boolean = false;
    private var _flowRunning as Boolean = false;    // adventure: workshop / story between two levels

    function initialize(mode as Number, startWave as Number) {
        View.initialize();
        model = new GameModel(mode, startWave);
        if (model.isCampaign()) {
            model.scrap = Prefs.scrap();
            model.applyUpgrades(Prefs.upgrades());
        }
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
        _lightRefused = false;
        _keepLightOn(_lastMs);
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
        if (now - _lastLightMs >= Config.BACKLIGHT_MS) {
            _keepLightOn(now);
        }

        compass.update(dt);
        model.heading = compass.heading;
        model.aimAssist = compass.manual ? Config.MANUAL_AIM_ASSIST_DEG : Config.AIM_ASSIST_DEG;
        model.update(dt);
        _handleEvents(model.consumeEvents());

        if (model.isOver() && model.stateTime >= Config.RESULT_DELAY) {
            _showResult();
            return;
        }
        if (model.state == Config.STATE_INTERMISSION && !_flowRunning) {
            _startIntermission();
            return;
        }
        WatchUi.requestUpdate();
    }

    // Called by the AdventureFlow once the workshop and the story are done: the next level starts with
    // what was bought.
    function onFlowDone() as Void {
        _flowRunning = false;
        model.scrap = Prefs.scrap();
        model.applyUpgrades(Prefs.upgrades());
        model.startNextLevel();
    }

    // Shows the epilogue's end: the result screen. After a good moment, a store review may be asked for:
    // the token is requested now, the review screen comes on the player's next action. Good moments: the
    // adventure won, or a new Survival record (in the adventure, this screen otherwise follows a lost level).
    function showResultScreen() as Void {
        var review = null as ReviewRequest or Null;
        var positive = model.state == Config.STATE_VICTORY || (_newRecord && !model.isCampaign());
        if (Review.isDue(positive)) {
            review = new ReviewRequest(false);
        }
        WatchUi.switchToView(new ResultView(model, _newRecord), new ResultDelegate(model.mode, review),
            WatchUi.SLIDE_UP);
    }

    // ---- Called by GameDelegate ----

    function shoot() as Void {
        model.shoot();
    }

    // Fires the power waiting in the slot (adventure). Returns false when there is none.
    function usePower() as Boolean {
        if (model.usePower()) {
            _handleEvents(model.consumeEvents());
            WatchUi.requestUpdate();
            return true;
        }
        return false;
    }

    // True when the buttons and the touch screen turn the view (manual mode, game running).
    function canTurn() as Boolean {
        return compass.manual && !model.isOver();
    }

    // Manual rotation. Returns false when the compass drives the view.
    function turn(deltaDeg as Float) as Boolean {
        if (!canTurn()) {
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
            Prefs.addGamePlayed();
            _newRecord = Prefs.recordResult(model);
            // The scrap earned is kept, even after a game over (not after a victory: the next adventure
            // starts from scratch).
            if (model.isCampaign() && model.state != Config.STATE_VICTORY) {
                Prefs.setScrap(model.scrap);
            }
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

    // Keeps the screen lit during the game: in compass mode the player aims by turning around without
    // touching the watch, so the light would go off after the system timeout. Watches with burn-in
    // protection (AMOLED) refuse after about a minute: from then on the system settings apply again
    // (buttons and wrist gestures light the screen) until the game is resumed from the pause menu.
    private function _keepLightOn(now as Number) as Void {
        _lastLightMs = now;
        if (_lightRefused || !(Attention has :backlight)) {
            return;
        }
        try {
            Attention.backlight(true);
        } catch (e) {
            _lightRefused = true;      // BacklightOnTooLongException
        }
    }

    private function _showResult() as Void {
        _resultShown = true;
        _stopLoop();
        recordIfNeeded();
        if (model.isCampaign() && model.state == Config.STATE_VICTORY) {
            // The adventure is won: the epilogue first.
            var story = new StoryView(Story.epilogue(), Config.WORLDS - 1, method(:showResultScreen));
            WatchUi.switchToView(story, new StoryDelegate(story), WatchUi.SLIDE_UP);
            return;
        }
        showResultScreen();
    }

    // Level cleared and its overlay shown: save, then the workshop and the next level's story.
    private function _startIntermission() as Void {
        _flowRunning = true;
        Prefs.setScrap(model.scrap);
        new AdventureFlow(FlowMode.RESUME, model.wave + 1, self).start();
    }

    private function _handleEvents(ev as Number) as Void {
        if (ev == 0) {
            return;
        }
        // Progress and records
        if ((ev & Config.EV_WAVE_CLEAR) != 0 && model.isCampaign() && (ev & Config.EV_VICTORY) == 0) {
            Prefs.onCampaignLevelCleared(model.wave);
            Prefs.setScrap(model.scrap);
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
        } else if ((ev & Config.EV_POWER) != 0) {
            _vibrate(100, 250);
            _tone(Attention.TONE_START);
        } else if ((ev & Config.EV_WAVE_CLEAR) != 0) {
            _vibrate(50, 200);
            _tone(Attention.TONE_SUCCESS);
        } else if ((ev & Config.EV_BURST) != 0) {
            _vibrate(80, 200);
            _tone(Attention.TONE_ALERT_HI);
        } else if ((ev & Config.EV_PICKUP) != 0) {
            _vibrate(40, 150);
            _tone(Attention.TONE_LOUD_BEEP);
        } else if ((ev & Config.EV_BLOCKED) != 0) {
            _vibrate(30, 80);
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
    (:drag) private var _dragX as Number or Null = null;
    (:drag) private var _degPerPx as Float = 0.0;     // set on the first drag
    private var _lastDragMs as Number = 0;
    private var _swipeTurns as Boolean;     // this build has no onDrag: swipes turn the view

    function initialize(view as GameView) {
        BehaviorDelegate.initialize();
        _view = view;
        // From the build, not from the firmware: a Venu Mercedes-Benz on Connect IQ 3.3 has drag events,
        // but its build (shared with the 3.2 firmware) has no onDrag.
        _swipeTurns = !(self has :hasDragHandler);
    }

    // START / ENTER: fire. Handled as a key because on some touch watches (Venu Sq 2, vivoactive...)
    // this button does not raise onSelect. Returning true keeps onSelect from firing a second time.
    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_ENTER) {
            _view.shoot();
            return true;
        }
        return BehaviorDelegate.onKey(keyEvent);
    }

    function onSelect() as Boolean {
        _view.shoot();
        return true;
    }

    // Tap on touch screens: fire
    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        _view.shoot();
        return true;
    }

    // DOWN: turn right in manual mode, else fire the power (adventure).
    function onNextPage() as Boolean {
        return _view.turn(Config.MANUAL_STEP_DEG) || _view.usePower();
    }

    // UP: turn left in manual mode, else fire the power (adventure).
    function onPreviousPage() as Boolean {
        return _view.turn(-Config.MANUAL_STEP_DEG) || _view.usePower();
    }

    // Long press on touch screens: fire the power (adventure).
    function onHold(clickEvent as WatchUi.ClickEvent) as Boolean {
        return _view.usePower();
    }

    // Touch screens, manual mode: the landscape follows the finger (drag left = turn right).
    // Dragging rather than swiping: some watches (Venu 3) never report a swipe to the right.
    // Drag events arrived with Connect IQ 3.3: the jungles leave this out (:drag) on older watches.
    (:drag)
    function onDrag(dragEvent as WatchUi.DragEvent) as Boolean {
        if (!_view.canTurn()) {
            _dragX = null;
            return false;
        }
        _lastDragMs = System.getTimer();
        if (_degPerPx == 0.0) {
            _degPerPx = Config.FOV_DEG / System.getDeviceSettings().screenWidth;
        }
        var x = dragEvent.getCoordinates()[0];
        var type = dragEvent.getType();
        var last = type == WatchUi.DRAG_TYPE_START ? null : _dragX;
        _dragX = type == WatchUi.DRAG_TYPE_STOP ? null : x;
        if (last != null && x != last) {
            _view.turn((last - x) * _degPerPx);
        }
        return true;
    }

    // Present only when onDrag above is (same annotation): tested in initialize().
    (:drag)
    function hasDragHandler() as Boolean {
        return true;
    }

    // The drag above already turned the view: swallow the horizontal swipe that ends it.
    // In the builds without onDrag (watches with a Connect IQ 3.1 or 3.2 firmware: D2 Air, vivoactive 3
    // Music...), the swipe turns the view by one manual step instead (swipe left = turn right, like the drag).
    function onSwipe(swipeEvent as WatchUi.SwipeEvent) as Boolean {
        var dir = swipeEvent.getDirection();
        if (dir == WatchUi.SWIPE_LEFT || dir == WatchUi.SWIPE_RIGHT) {
            if (!_view.canTurn()) {
                return false;
            }
            if (_swipeTurns) {
                _view.turn(dir == WatchUi.SWIPE_LEFT ? Config.MANUAL_STEP_DEG : -Config.MANUAL_STEP_DEG);
            }
            return true;
        }
        return false;
    }

    function onBack() as Boolean {
        // Some touch watches (Venu Sq 2) also turn a swipe to the right into BACK. Right after a drag,
        // the player is turning, not asking for the pause menu.
        if (_lastDragMs != 0 && System.getTimer() - _lastDragMs < 500) {
            return true;
        }
        _view.pause();
        return true;
    }

    // MENU (hold UP): fires the power in the adventure, where UP and DOWN may be turning; pause in Survival.
    function onMenu() as Boolean {
        if (_view.model.isCampaign()) {
            _view.usePower();
        } else {
            _view.pause();
        }
        return true;
    }
}
