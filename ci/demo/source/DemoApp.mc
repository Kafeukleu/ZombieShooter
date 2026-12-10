import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Screenshot build: displays fixed scenes so that ci/screenshots.sh can capture them.
// Scene 0 is plain magenta (used to locate the watch screen in the simulator window),
// then one scene every SCENE_MS milliseconds: game attack intro title result town swamp lab toilet story
// (the names used by ci/screenshots.sh).
class DemoApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new DemoView(), new WatchUi.BehaviorDelegate()];
    }
}

class DemoView extends WatchUi.View {
    const SCENE_MS = 5000;

    private var _start as Number = 0;
    private var _lastScene as Number = -1;
    private var _timer as Timer.Timer;
    private var _renderer as GameRenderer;
    private var _compass as HeadingProvider;
    private var _game as GameModel;
    private var _attack as GameModel;
    private var _intro as GameModel;
    private var _title as TitleView;
    private var _result as ResultView;
    private var _town as GameModel;
    private var _swamp as GameModel;
    private var _lab as GameModel;
    private var _toilet as GameModel;
    private var _story as StoryView;
    private var _storyReady as Boolean = false;

    function initialize() {
        View.initialize();
        _timer = new Timer.Timer();
        _renderer = new GameRenderer();
        _compass = new HeadingProvider(true);
        _game = _buildGameScene();
        _attack = _buildAttackScene();
        _intro = _buildIntroScene();
        _title = new TitleView();
        var over = new GameModel(Config.MODE_SURVIVAL, 7);
        over.state = Config.STATE_GAME_OVER;
        over.score = 3450;
        over.kills = 42;
        _result = new ResultView(over, true);
        _town = _buildTownScene();
        _swamp = _buildSwampScene();
        _lab = _buildLabScene();
        _toilet = _buildToiletScene();
        _story = new StoryView(Story.pagesForLevel(4), 1, method(:onStoryDone));
    }

    function onStoryDone() as Void {
    }

    function onShow() as Void {
        _start = System.getTimer();
        _timer.start(method(:onTick), 250, true);
    }

    function onHide() as Void {
        _timer.stop();
    }

    function onTick() as Void {
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        var scene = (System.getTimer() - _start) / SCENE_MS;
        if (scene != _lastScene) {
            System.println("DEMO scene " + scene.toString());
            _lastScene = scene;
        }
        if (scene == 0) {
            dc.setColor(0xFF00FF, 0xFF00FF);
            dc.clear();
        } else if (scene == 1) {
            _renderer.draw(dc, _game, _compass);
        } else if (scene == 2) {
            _renderer.draw(dc, _attack, _compass);
        } else if (scene == 3) {
            _renderer.draw(dc, _intro, _compass);
        } else if (scene == 4) {
            _title.onUpdate(dc);
        } else if (scene == 5) {
            _result.onUpdate(dc);
        } else if (scene == 6) {
            _renderer.draw(dc, _town, _compass);
        } else if (scene == 7) {
            _renderer.draw(dc, _swamp, _compass);
        } else if (scene == 8) {
            _renderer.draw(dc, _lab, _compass);
        } else if (scene == 9) {
            _renderer.draw(dc, _toilet, _compass);
        } else {
            if (!_storyReady) {
                // Lays the page out, then shows it whole.
                _story.onUpdate(dc);
                _story.advance();
                _storyReady = true;
            }
            _story.onUpdate(dc);
        }
    }

    // Several zombies at various distances, a bolt in flight, a combo, a threat behind.
    private function _buildGameScene() as GameModel {
        var m = new GameModel(Config.MODE_SURVIVAL, 4);
        m.state = Config.STATE_PLAYING;
        m.zombies = [] as Array<Zombie>;
        m.heading = 0.0;
        m.time = 10.0;
        m.score = 1240;
        m.comboHits = 5;
        m.hp = 3;

        var far = new Zombie(ZombieKind.WALKER, 340.0, 12.0, 1.0);
        far.animPhase = 0.5;
        m.zombies.add(far);
        var runner = new Zombie(ZombieKind.RUNNER, 16.0, 7.0, 1.0);
        runner.animPhase = 2.0;
        m.zombies.add(runner);
        var dying = new Zombie(ZombieKind.WALKER, 352.0, 9.5, 1.0);
        dying.startDying();
        dying.stateTime = 0.15;
        m.zombies.add(dying);
        var brute = new Zombie(ZombieKind.BRUTE, 3.0, 3.4, 1.0);
        brute.hp = 2;
        brute.animPhase = 1.0;
        m.zombies.add(brute);
        m.zombies.add(new Zombie(ZombieKind.WALKER, 150.0, 4.5, 1.0));
        m.zombies.add(new Zombie(ZombieKind.WALKER, 230.0, 14.0, 1.0));

        var bolt = new Bolt(16.0, runner, 7.0);
        bolt.time = bolt.flightTime * 0.5;
        runner.pendingHits = 1;
        m.bolts.add(bolt);
        m.reload = 0.0;
        return m;
    }

    // A zombie attacking in the player's face, low health, reloading crossbow.
    private function _buildAttackScene() as GameModel {
        var m = new GameModel(Config.MODE_CAMPAIGN, 6);
        m.state = Config.STATE_PLAYING;
        m.zombies = [] as Array<Zombie>;
        m.heading = 90.0;
        m.time = 20.0;
        m.score = 860;
        m.hp = 1;
        m.reload = Config.RELOAD_TIME * 0.5;
        m.damageFlash = Config.DAMAGE_FLASH_TIME * 0.6;

        var attacker = new Zombie(ZombieKind.WALKER, 95.0, Config.ATTACK_DIST, 1.0);
        attacker.state = ZState.ATTACK;
        attacker.animPhase = 0.8;
        m.zombies.add(attacker);
        m.zombies.add(new Zombie(ZombieKind.RUNNER, 350.0, 5.0, 1.0));
        m.zombies.add(new Zombie(ZombieKind.BOSS, 120.0, 10.0, 1.0));
        return m;
    }

    // Adventure, the ruined town (the beach): crawlers, a crate, a power ready in the slot, a radio line,
    // upgraded weapon (crank, spread shot, heavy bolt loaded).
    private function _buildTownScene() as GameModel {
        var m = new GameModel(Config.MODE_CAMPAIGN, 5);
        m.state = Config.STATE_PLAYING;
        m.zombies = [] as Array<Zombie>;
        m.heading = 0.0;
        m.time = 12.0;
        m.score = 2150;
        m.scrap = 52;
        m.applyUpgrades([1, 1, 0, 1, 1] as Array<Number>);
        m.shots = 2;
        m.hp = 5;
        m.power = PickupKind.FREEZE;
        m.radio = Adventure.RADIO_KIND + ZombieKind.CRAWLER;
        m.radioTime = 3.0;

        var c1 = new Zombie(ZombieKind.CRAWLER, 352.0, 4.0, 1.0);
        c1.animPhase = 0.7;
        m.zombies.add(c1);
        var c2 = new Zombie(ZombieKind.CRAWLER, 18.0, 8.0, 1.0);
        c2.animPhase = 2.1;
        m.zombies.add(c2);
        var walker = new Zombie(ZombieKind.WALKER, 330.0, 11.0, 1.0);
        walker.animPhase = 1.2;
        m.zombies.add(walker);
        var brute = new Zombie(ZombieKind.BRUTE, 25.0, 13.0, 1.0);
        m.zombies.add(brute);
        m.zombies.add(new Zombie(ZombieKind.RUNNER, 200.0, 5.0, 1.0));
        m.spawnPickup(PickupKind.BOMB, 8.0, 6.0);

        var bolt = new Bolt(18.0, c2, 8.0);
        bolt.damage = 2;
        bolt.time = bolt.flightTime * 0.4;
        c2.pendingHits = 2;
        m.bolts.add(bolt);
        return m;
    }

    // Adventure, the swamp (the snowy peak): a spitter throwing, another one gathering, the rapid power
    // running, a crate just collected.
    private function _buildSwampScene() as GameModel {
        var m = new GameModel(Config.MODE_CAMPAIGN, 8);
        m.state = Config.STATE_PLAYING;
        m.zombies = [] as Array<Zombie>;
        m.heading = 250.0;
        m.time = 30.0;
        m.score = 4870;
        m.scrap = 118;
        m.applyUpgrades([2, 0, 1, 0, 1] as Array<Number>);
        m.hp = 4;
        m.rapidTime = Config.RAPID_TIME * 0.6;
        m.lastPower = PickupKind.RAPID;
        m.reload = m.reloadTime * Config.RAPID_RELOAD_MUL * 0.5;
        m.reloadDuration = m.reloadTime * Config.RAPID_RELOAD_MUL;

        var s1 = new Zombie(ZombieKind.SPITTER, 262.0, Config.RANGED_DIST, 1.0);
        s1.state = ZState.ATTACK;
        s1.attackTimer = Config.SPIT_WINDUP * 0.2;
        m.zombies.add(s1);
        var s2 = new Zombie(ZombieKind.SPITTER, 236.0, Config.RANGED_DIST, 1.0);
        s2.state = ZState.ATTACK;
        s2.attackTimer = Config.SPIT_WINDUP * 0.6;
        s2.hp = 1;
        m.zombies.add(s2);
        var crawler = new Zombie(ZombieKind.CRAWLER, 250.0, 3.0, 1.0);
        crawler.animPhase = 1.4;
        m.zombies.add(crawler);
        m.zombies.add(new Zombie(ZombieKind.WALKER, 275.0, 12.0, 1.0));
        var heal = m.spawnPickup(PickupKind.HEAL, 244.0, 7.0);
        heal.collectTime = Config.PICKUP_COLLECT_TIME * 0.3;
        return m;
    }

    // Adventure, the lab (candy land): the last boss, bloaters (one bursting), the shield on, a bomb in
    // the slot.
    private function _buildLabScene() as GameModel {
        var m = new GameModel(Config.MODE_CAMPAIGN, 12);
        m.state = Config.STATE_PLAYING;
        m.zombies = [] as Array<Zombie>;
        m.heading = 130.0;
        m.time = 41.0;
        m.score = 9620;
        m.scrap = 240;
        m.applyUpgrades([3, 3, 2, 2, 3] as Array<Number>);
        m.hp = 6;
        m.shieldTime = Config.SHIELD_TIME * 0.7;
        m.lastPower = PickupKind.SHIELD;
        m.power = PickupKind.BOMB;

        var boss = new Zombie(ZombieKind.BOSS, 128.0, 6.5, 1.0);
        boss.setMaxHp(14);
        boss.hp = 9;
        boss.animPhase = 0.9;
        m.zombies.add(boss);
        var b1 = new Zombie(ZombieKind.BLOATER, 112.0, 4.0, 1.0);
        b1.animPhase = 0.4;
        m.zombies.add(b1);
        var b2 = new Zombie(ZombieKind.BLOATER, 147.0, 5.0, 1.0);
        b2.burst = true;
        b2.startDying();
        b2.stateTime = Config.DEATH_TIME * 0.35;
        m.zombies.add(b2);
        m.zombies.add(new Zombie(ZombieKind.SPITTER, 100.0, 9.0, 1.0));
        return m;
    }

    // Toilet mode: the front is north, the player faces 50 deg. The right edge of the arc (80 deg) is on
    // the compass strip, both edges on the radar; a zombie close on the left raises a threat arrow.
    private function _buildToiletScene() as GameModel {
        var m = new GameModel(Config.MODE_TOILET, 3);
        m.state = Config.STATE_PLAYING;
        m.zombies = [] as Array<Zombie>;
        m.arcCenter = 0.0;
        m.heading = 50.0;
        m.time = 6.0;
        m.score = 380;
        m.hp = 5;
        var a = new Zombie(ZombieKind.WALKER, 40.0, 6.0, 1.0);
        a.animPhase = 0.8;
        m.zombies.add(a);
        var b = new Zombie(ZombieKind.RUNNER, 70.0, 11.0, 1.0);
        b.animPhase = 2.2;
        m.zombies.add(b);
        m.zombies.add(new Zombie(ZombieKind.WALKER, 300.0, 14.0, 1.0));
        m.zombies.add(new Zombie(ZombieKind.WALKER, 345.0, 5.0, 1.0));
        m.reload = 0.0;
        return m;
    }

    // Level intro overlay, manual mode hint.
    private function _buildIntroScene() as GameModel {
        var m = new GameModel(Config.MODE_CAMPAIGN, 3);
        m.state = Config.STATE_WAVE_INTRO;
        m.heading = 200.0;
        m.time = 1.0;
        return m;
    }
}
