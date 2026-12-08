import Toybox.Lang;
import Toybox.WatchUi;

// Screen navigation and menus.
module Nav {
    function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function startGame(mode as Number, wave as Number) as Void {
        var view = new GameView(mode, wave);
        WatchUi.switchToView(view, new GameDelegate(view), WatchUi.SLIDE_LEFT);
    }

    function startSurvival() as Void {
        startGame(Config.MODE_SURVIVAL, 1);
    }

    // Continues the campaign from the saved level (level 1 after a victory).
    function startCampaign() as Void {
        startGame(Config.MODE_CAMPAIGN, Prefs.campaignLevel());
    }

    function pushMainMenu() as Void {
        WatchUi.pushView(buildMainMenu(), new MainMenuDelegate(), WatchUi.SLIDE_UP);
    }

    function switchToMainMenu() as Void {
        WatchUi.switchToView(buildMainMenu(), new MainMenuDelegate(), WatchUi.SLIDE_DOWN);
    }

    function buildMainMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => str(Rez.Strings.AppName)});

        // Survival, with the best score and wave
        var survivalSub = null as String or Null;
        var best = Prefs.bestScore(Config.MODE_SURVIVAL);
        if (best > 0) {
            survivalSub = str(Rez.Strings.BestPrefix) + " " + best.toString() + " - "
                + str(Rez.Strings.WavePrefix) + " " + Prefs.bestWave().toString();
        }
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Survival), survivalSub, :survival, null));

        // Campaign, with the progress
        var level = Prefs.campaignLevel();
        var campaignSub = str(Rez.Strings.LevelPrefix) + " " + level.toString() + "/" + Config.CAMPAIGN_LEVELS.toString();
        if (Prefs.campaignDone() && level == 1) {
            campaignSub = str(Rez.Strings.Completed);
        }
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Campaign), campaignSub, :campaign, null));
        if (level > 1) {
            menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.NewCampaign), null, :newCampaign, null));
        }

        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Options), null, :options, null));
        return menu;
    }

    function buildOptionsMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => str(Rez.Strings.Options)});
        menu.addItem(new WatchUi.ToggleMenuItem(str(Rez.Strings.ManualControl),
            {:enabled => str(Rez.Strings.ManualOn), :disabled => str(Rez.Strings.ManualOff)},
            :manual, Prefs.manualControl(), null));
        menu.addItem(new WatchUi.ToggleMenuItem(str(Rez.Strings.Vibration), null, :vibration, Prefs.vibration(), null));
        menu.addItem(new WatchUi.ToggleMenuItem(str(Rez.Strings.Sound), null, :sound, Prefs.sound(), null));
        return menu;
    }

    function buildPauseMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => str(Rez.Strings.Paused)});
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Resume), null, :resume, null));
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Quit), null, :quit, null));
        return menu;
    }
}

class MainMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :survival) {
            Nav.startSurvival();
        } else if (id == :campaign) {
            Nav.startCampaign();
        } else if (id == :newCampaign) {
            Prefs.resetCampaign();
            Nav.startCampaign();
        } else if (id == :options) {
            WatchUi.pushView(Nav.buildOptionsMenu(), new OptionsDelegate(), WatchUi.SLIDE_LEFT);
        }
    }
}

class OptionsDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (!(item instanceof WatchUi.ToggleMenuItem)) {
            return;
        }
        var enabled = (item as WatchUi.ToggleMenuItem).isEnabled();
        var id = item.getId();
        if (id == :manual) {
            Prefs.setBool(Prefs.KEY_MANUAL, enabled);
        } else if (id == :vibration) {
            Prefs.setBool(Prefs.KEY_VIBRATION, enabled);
        } else if (id == :sound) {
            Prefs.setBool(Prefs.KEY_SOUND, enabled);
        }
    }
}

class PauseDelegate extends WatchUi.Menu2InputDelegate {
    private var _game as GameView;

    function initialize(game as GameView) {
        Menu2InputDelegate.initialize();
        _game = game;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :quit) {
            _game.recordIfNeeded();
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            Nav.switchToMainMenu();
        } else {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
