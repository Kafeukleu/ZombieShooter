import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// Screen navigation and menus.
module Nav {
    var _later as Timer.Timer or Null = null;
    var _icons as Array<MenuIcon> = [] as Array<MenuIcon>;     // the last main menu's icons (releaseMenu)

    function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    // Calls `callback` a moment later, once the current screen (a confirmation) has closed.
    function later(callback as Method() as Void) as Void {
        var t = new Timer.Timer();
        t.start(callback, 150, false);
        _later = t;
    }

    function startGame(mode as Number, wave as Number) as Void {
        releaseMenu();
        var view = new GameView(mode, wave);
        WatchUi.switchToView(view, new GameDelegate(view), WatchUi.SLIDE_LEFT);
    }

    function startSurvival() as Void {
        startGame(Config.MODE_SURVIVAL, 1);
    }

    // Survival for a seated player: the zombies only come from the front.
    function startToilet() as Void {
        startGame(Config.MODE_TOILET, 1);
    }

    // Continues the adventure from the saved level (level 1 after a victory), through the workshop and
    // the story when there is something to buy or to tell.
    function startCampaign() as Void {
        new AdventureFlow(FlowMode.START, Prefs.campaignLevel(), null).start();
    }

    function pushMainMenu() as Void {
        var menu = buildMainMenu();
        WatchUi.pushView(menu, new MainMenuDelegate(menu), WatchUi.SLIDE_UP);
    }

    function switchToMainMenu() as Void {
        var menu = buildMainMenu();
        WatchUi.switchToView(menu, new MainMenuDelegate(menu), WatchUi.SLIDE_DOWN);
    }

    // The main menu's icons drop their glyphs (MenuIcon): a game is about to be built while the menu is
    // still there, and the 128 KB watches cannot hold both.
    function releaseMenu() as Void {
        for (var i = 0; i < _icons.size(); i++) {
            _icons[i].release();
        }
        _icons = [] as Array<MenuIcon>;
    }

    // Each item with its icon (MenuIcon): the modes in their own colour, the others muted.
    function buildMainMenu() as WatchUi.Menu2 {
        _icons = [] as Array<MenuIcon>;
        var menu = new WatchUi.Menu2({:title => new MenuTitle()});

        // Survival and Toilet mode, with their best score and wave
        menu.addItem(iconItem(Rez.Strings.Survival, recordText(Config.MODE_SURVIVAL), :survival,
            Rez.JsonData.MenuSurvival, 0.0));
        var toiletSub = recordText(Config.MODE_TOILET);
        menu.addItem(iconItem(Rez.Strings.Toilet, toiletSub != null ? toiletSub : str(Rez.Strings.ToiletSub),
            :toilet, Rez.JsonData.MenuToilet, 0.0));

        // Adventure, with the progress, its workshop and a fresh start
        menu.addItem(iconItem(Rez.Strings.Campaign, Prefs.campaignProgressText(), :campaign,
            Rez.JsonData.MenuAdventure, campaignShare()));
        if (Prefs.hasCampaignProgress()) {
            menu.addItem(iconItem(Rez.Strings.Workshop, Workshop.title(), :workshop, Rez.JsonData.MenuShop, 0.0));
            menu.addItem(iconItem(Rez.Strings.NewCampaign, null, :newCampaign, Rez.JsonData.MenuNew, 0.0));
        }

        menu.addItem(iconItem(Rez.Strings.Options, null, :options, Rez.JsonData.MenuOptions, 0.0));
        return menu;
    }

    function iconItem(label as ResourceId, sub as String or Null, id as Symbol, glyph as ResourceId,
            progress as Float) as WatchUi.MenuItem {
        var icon = new MenuIcon(glyph, progress);
        _icons.add(icon);
        return new WatchUi.IconMenuItem(str(label), sub, id, icon, null);
    }

    // The share of the adventure's levels cleared, for the ring round its icon: 1.0 once it has been won
    // and not restarted ("Completed", as in Prefs.campaignProgressText).
    function campaignShare() as Float {
        var level = Prefs.campaignLevel();
        if (Prefs.campaignDone() && level == 1) {
            return 1.0;
        }
        return (level - 1).toFloat() / Config.CAMPAIGN_LEVELS;
    }

    // "Best: 1240 - Wave 7" for Survival or Toilet mode, null before the first score.
    function recordText(mode as Number) as String or Null {
        var best = Prefs.bestScore(mode);
        if (best <= 0) {
            return null;
        }
        return str(Rez.Strings.BestPrefix) + " " + best.toString() + " - "
            + str(Rez.Strings.WavePrefix) + " " + Prefs.bestWave(mode).toString();
    }

    function buildOptionsMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => str(Rez.Strings.Options)});
        menu.addItem(new WatchUi.ToggleMenuItem(str(Rez.Strings.ManualControl),
            {:enabled => str(Rez.Strings.ManualOn), :disabled => str(Rez.Strings.ManualOff)},
            :manual, Prefs.manualControl(), null));
        menu.addItem(new WatchUi.ToggleMenuItem(str(Rez.Strings.Vibration), null, :vibration, Prefs.vibration(), null));
        menu.addItem(new WatchUi.ToggleMenuItem(str(Rez.Strings.Sound), null, :sound, Prefs.sound(), null));
        // Store review from the watch, on systems that have it (Review.mc)
        if (Review.supported()) {
            menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.RateGame), null, :rate, null));
        }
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
    private var _menu as WatchUi.Menu2;

    function initialize(menu as WatchUi.Menu2) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    // Back from the workshop: the scrap under "Workshop" changes with what was bought.
    function onShopClosed() as Void {
        var index = _menu.findItemById(:workshop);
        var item = index >= 0 ? _menu.getItem(index) : null;
        if (item != null) {
            item.setSubLabel(Workshop.title());
            _menu.updateItem(item, index);
        }
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :survival) {
            Nav.startSurvival();
        } else if (id == :toilet) {
            Nav.startToilet();
        } else if (id == :campaign) {
            Nav.startCampaign();
        } else if (id == :workshop) {
            var flow = new AdventureFlow(FlowMode.SHOP, Prefs.campaignLevel(), null);
            flow.onShopClosed = method(:onShopClosed);
            flow.start();
        } else if (id == :newCampaign) {
            // Scrap and upgrades are lost: ask first.
            WatchUi.pushView(new WatchUi.Confirmation(Nav.str(Rez.Strings.ConfirmNewCampaign)),
                new NewCampaignConfirmDelegate(), WatchUi.SLIDE_IMMEDIATE);
        } else if (id == :options) {
            WatchUi.pushView(Nav.buildOptionsMenu(), new OptionsDelegate(), WatchUi.SLIDE_LEFT);
        }
    }
}

class NewCampaignConfirmDelegate extends WatchUi.ConfirmationDelegate {
    function initialize() {
        ConfirmationDelegate.initialize();
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            Prefs.resetCampaign();
            // The confirmation closes after this call: start once it is gone.
            Nav.later(method(:begin));
        }
        return true;
    }

    function begin() as Void {
        Nav.startCampaign();
    }
}

class OptionsDelegate extends WatchUi.Menu2InputDelegate {
    private var _review as ReviewRequest or Null;   // kept until the store answers

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :rate) {
            // The review screen opens when the store answers (a toast if it refuses). One request at a
            // time: taps while waiting are ignored.
            var pending = _review;
            if (pending == null || !pending.waiting()) {
                _review = new ReviewRequest(true);
            }
            return;
        }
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
