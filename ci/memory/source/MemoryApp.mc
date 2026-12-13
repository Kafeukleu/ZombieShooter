import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Memory check for the watches that give apps little memory (ci/memory.sh).
// Plays the heaviest moments of the game with the game's own screens, while holding Ballast.BYTES bytes
// that the game cannot use: if it gets to the end without an "Out Of Memory Error", the game has at least
// that much memory to spare at its peak, short-lived drawing allocations included.
// Prints "MEM <scene> peak <bytes> total <bytes>" per scene, then "MEMORY CHECK DONE".
class MemoryApp extends Application.AppBase {
    private var _ballast as ByteArray or Null = null;
    private var _pilot as Autopilot or Null = null;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary or Null) as Void {
        Math.srand(7);
        var before = System.getSystemStats().usedMemory;
        _ballast = new [Ballast.BYTES]b;
        System.println("BALLAST " + Ballast.BYTES + " bytes, takes " + (System.getSystemStats().usedMemory - before));
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        // The heaviest adventure: every upgrade (fan shot, piercing bolts...). With everything bought and
        // every story told, the levels follow each other without waiting for a button.
        Prefs.setUpgrades([3, 3, 2, 2, 3] as Array<Number>);
        Prefs.setScrap(999);
        Prefs.setStoryTold(99);
        Prefs.addLaunch(Review.now());
        var pilot = new Autopilot();
        _pilot = pilot;
        pilot.start();
        return [new TitleView(), new TitleDelegate()];
    }
}

// Plays the game in place of the player: one scene per mode and wave (Survival and Toilet mode at wave 20,
// with 10 zombies at once; the adventure's boss levels and world 4). In each scene, the zombies first gather
// around the player (who cannot die), the story, the workshop and the pause menu open on top of the game,
// then the player shoots the nearest zombie and fires the powers, and the result screen closes the scene.
class Autopilot {
    const TICK_MS = 100;
    const SPEEDUP = 2;          // extra model updates per tick: the game runs 3 times faster

    private var _scenes as Array<Array<Number>> = [
        [Config.MODE_SURVIVAL, 20], [Config.MODE_TOILET, 20],
        [Config.MODE_CAMPAIGN, 3], [Config.MODE_CAMPAIGN, 6], [Config.MODE_CAMPAIGN, 9],
        [Config.MODE_CAMPAIGN, 10], [Config.MODE_CAMPAIGN, 11], [Config.MODE_CAMPAIGN, 12]
    ] as Array<Array<Number>>;
    private var _timer as Timer.Timer;
    private var _scene as Number = -1;
    private var _tick as Number = 0;
    private var _view as GameView or Null = null;
    private var _peak as Number = 0;
    private var _allPeak as Number = 0;

    function initialize() {
        _timer = new Timer.Timer();
    }

    function start() as Void {
        _timer.start(method(:onTick), TICK_MS, true);
    }

    function onTick() as Void {
        _tick += 1;
        _sample();
        if (_scene < 0) {
            _menus();
            return;
        }
        if (_scene >= _scenes.size()) {
            return;
        }
        _play();
    }

    // The title screen, then the main menu.
    private function _menus() as Void {
        if (_tick == 10) {
            Nav.pushMainMenu();
        } else if (_tick == 20) {
            _report("title+menu");
            _scene = 0;
            _tick = 0;
            _startScene();
        }
    }

    private function _startScene() as Void {
        var s = _scenes[_scene];
        Nav.releaseMenu();      // as Nav.startGame does
        var view = new GameView(s[0], s[1]);
        _view = view;
        // Like the main menu: the game replaces the menu, the title stays underneath.
        WatchUi.switchToView(view, new GameDelegate(view), WatchUi.SLIDE_IMMEDIATE);
    }

    private function _play() as Void {
        var view = _view;
        if (view == null) {
            return;
        }
        var model = view.model;
        if (_tick == 1) {
            view.compass.manual = true;
        }
        model.hp = model.maxHp;     // nobody dies: the zombies keep coming

        var firing = _tick >= 75 && _tick < 150;
        if (firing) {
            var z = _nearest(model);
            if (z != null) {
                view.compass.heading = z.bearing;
                model.heading = z.bearing;
            }
        }
        if (!model.isOver() && model.state != Config.STATE_INTERMISSION) {
            for (var i = 0; i < SPEEDUP; i++) {
                model.update(TICK_MS / 1000.0);
            }
        }
        if (firing) {
            view.shoot();
            if (model.power != PickupKind.NONE) {
                view.usePower();
            }
        }

        // On top of a full game: the story (the longest pages), the workshop, the pause menu.
        if (_tick == 40) {
            var story = new StoryView(Story.epilogue(), Config.WORLDS - 1, method(:onStoryDone));
            WatchUi.pushView(story, new StoryDelegate(story), WatchUi.SLIDE_IMMEDIATE);
        } else if (_tick == 55) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (_tick == 57) {
            var flow = new AdventureFlow(FlowMode.SHOP, 12, null);
            var menu = Workshop.build(flow);
            WatchUi.pushView(menu, new WorkshopDelegate(flow, menu), WatchUi.SLIDE_IMMEDIATE);
        } else if (_tick == 65) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (_tick == 67) {
            view.pause();
        } else if (_tick == 72) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (_tick == 150) {
            // The end of a game: records, result screen (and maybe the store review request).
            view.recordIfNeeded();
            view.showResultScreen();
        } else if (_tick == 160) {
            var s = _scenes[_scene];
            _report(s[0].toString() + "-" + s[1].toString() + " zombies " + model.zombies.size().toString()
                + " bolts " + model.bolts.size().toString());
            _view = null;
            _scene += 1;
            _tick = 0;
            if (_scene < _scenes.size()) {
                _startScene();
            } else {
                System.println("MEMORY CHECK DONE peak " + _allPeak + " total "
                    + System.getSystemStats().totalMemory);
            }
        }
    }

    function onStoryDone() as Void {
    }

    private function _nearest(model as GameModel) as Zombie or Null {
        var best = null as Zombie or Null;
        for (var i = 0; i < model.zombies.size(); i++) {
            var z = model.zombies[i];
            if (z.isActive() && (best == null || z.dist < best.dist)) {
                best = z;
            }
        }
        return best;
    }

    private function _sample() as Void {
        var used = System.getSystemStats().usedMemory;
        if (used > _peak) {
            _peak = used;
        }
        if (used > _allPeak) {
            _allPeak = used;
        }
    }

    private function _report(scene as String) as Void {
        System.println("MEM " + scene + " peak " + _peak + " total " + System.getSystemStats().totalMemory);
        _peak = 0;
    }
}
