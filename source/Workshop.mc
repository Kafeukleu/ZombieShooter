import Toybox.Attention;
import Toybox.Lang;
import Toybox.WatchUi;

// How an AdventureFlow starts and ends.
module FlowMode {
    const START = 0;     // from the main menu or the result screen, ends by starting a new game
    const RESUME = 1;    // between two levels, on top of the paused game, ends by handing back to it
    const SHOP = 2;      // the workshop alone, from the main menu, ends back on the menu
}

// The adventure's screens around a level, in this order: the workshop (when the player can buy
// something), the story (when this level's story has not been told yet), then the level itself.
class AdventureFlow {
    var mode as Number;
    var level as Number;                // the level about to be played
    var onShopClosed as Method() as Void or Null = null;   // SHOP: called back on the menu (new scrap count)
    private var _game as GameView or Null;
    private var _step as Number = 0;    // 0: workshop next, 1: story next, 2: the level
    private var _onTop as Boolean = false;

    function initialize(mode_ as Number, level_ as Number, game as GameView or Null) {
        mode = mode_;
        level = level_;
        _game = game;
    }

    // Shows the first screen, or goes straight to the level when there is nothing to show.
    function start() as Void {
        if (mode == FlowMode.SHOP) {
            _step = 2;
            var menu = Workshop.build(self);
            WatchUi.pushView(menu, new WorkshopDelegate(self, menu), WatchUi.SLIDE_LEFT);
            _onTop = true;
            return;
        }
        next();
    }

    // Called by each screen when it is done.
    function next() as Void {
        if (_step == 0) {
            _step = 1;
            var cheapest = Adventure.cheapest(Prefs.upgrades());
            if (cheapest > 0 && Prefs.scrap() >= cheapest) {
                var menu = Workshop.build(self);
                _show(menu, new WorkshopDelegate(self, menu));
                return;
            }
        }
        if (_step == 1) {
            _step = 2;
            if (level > Prefs.storyTold()) {
                Prefs.setStoryTold(level);
                var view = new StoryView(Story.pagesForLevel(level), Adventure.worldOf(level), method(:next));
                _show(view, new StoryDelegate(view));
                return;
            }
        }
        _finish();
    }

    // BACK in the workshop. Before a level started from the menu or the result screen: back to the menu,
    // nothing is played. Between two levels (the game waits underneath) and in the workshop alone: done.
    function back() as Void {
        if (mode == FlowMode.START) {
            Nav.switchToMainMenu();
        } else {
            next();
        }
    }

    private function _show(view as WatchUi.Views, delegate as WatchUi.InputDelegates) as Void {
        if (_game != null && !_onTop) {
            WatchUi.pushView(view, delegate, WatchUi.SLIDE_UP);
            _onTop = true;
        } else {
            WatchUi.switchToView(view, delegate, WatchUi.SLIDE_LEFT);
        }
    }

    private function _finish() as Void {
        if (mode == FlowMode.SHOP) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            var callback = onShopClosed;
            if (callback != null) {
                callback.invoke();
            }
        } else if (_game != null) {
            (_game as GameView).onFlowDone();
            if (_onTop) {
                WatchUi.popView(WatchUi.SLIDE_DOWN);
            }
        } else {
            Nav.startGame(Config.MODE_CAMPAIGN, level);
        }
    }
}

// The workshop menu: scrap in the title, "Continue", then one item per upgrade with its level and price.
module Workshop {
    function upgradeName(id as Number) as String {
        var ids = [Rez.Strings.UpgReload, Rez.Strings.UpgHeavy, Rez.Strings.UpgPierce, Rez.Strings.UpgSpread,
            Rez.Strings.UpgArmor] as Array<ResourceId>;
        return Nav.str(ids[id]);
    }

    function title() as String {
        return Nav.str(Rez.Strings.ScrapPrefix) + " " + Prefs.scrap().toString();
    }

    // "2/3 - 45", or "3/3 - MAX".
    function subLabel(id as Number, levels as Array<Number>) as String {
        var lv = levels[id];
        var cost = Adventure.cost(id, lv);
        var price = cost > 0 ? cost.toString() : Nav.str(Rez.Strings.MaxLevel);
        return lv.toString() + "/" + Adventure.maxLevel(id).toString() + " - " + price;
    }

    function build(flow as AdventureFlow) as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => title()});
        if (flow.mode == FlowMode.SHOP) {
            menu.addItem(new WatchUi.MenuItem(Nav.str(Rez.Strings.Done), null, :go, null));
        } else {
            menu.addItem(new WatchUi.MenuItem(Nav.str(Rez.Strings.ContinueLabel),
                Nav.str(Rez.Strings.LevelPrefix) + " " + flow.level.toString(), :go, null));
        }
        var levels = Prefs.upgrades();
        for (var i = 0; i < Adventure.UPGRADES; i++) {
            menu.addItem(new WatchUi.MenuItem(upgradeName(i), subLabel(i, levels), i, null));
        }
        return menu;
    }
}

class WorkshopDelegate extends WatchUi.Menu2InputDelegate {
    private var _flow as AdventureFlow;
    private var _menu as WatchUi.Menu2;

    function initialize(flow as AdventureFlow, menu as WatchUi.Menu2) {
        Menu2InputDelegate.initialize();
        _flow = flow;
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :go) {
            _flow.next();
        } else if (id instanceof Number) {
            _buy(item, id as Number);
        }
    }

    function onBack() as Void {
        _flow.back();
    }

    private function _buy(item as WatchUi.MenuItem, id as Number) as Void {
        var levels = Prefs.upgrades();
        var cost = Adventure.cost(id, levels[id]);
        var scrap = Prefs.scrap();
        if (cost <= 0 || scrap < cost) {
            _feedback(false);
            return;
        }
        Prefs.setScrap(scrap - cost);
        levels[id] += 1;
        Prefs.setUpgrades(levels);
        item.setSubLabel(Workshop.subLabel(id, levels));
        _menu.updateItem(item, id + 1);
        if (_menu has :setTitle) {
            _menu.setTitle(Workshop.title());
        }
        _feedback(true);
        WatchUi.requestUpdate();
    }

    private function _feedback(ok as Boolean) as Void {
        if (Prefs.vibration() && (Attention has :vibrate)) {
            Attention.vibrate([new Attention.VibeProfile(ok ? 50 : 100, ok ? 120 : 300)] as Array<Attention.VibeProfile>);
        }
        if (Prefs.sound() && (Attention has :playTone)) {
            Attention.playTone(ok ? Attention.TONE_SUCCESS : Attention.TONE_ERROR);
        }
    }
}
