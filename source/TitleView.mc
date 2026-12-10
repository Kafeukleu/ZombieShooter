import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Title screen: START (or a tap) opens the main menu, BACK leaves the app.
class TitleView extends WatchUi.View {
    private var _renderer as GameRenderer;
    private var _top as String;
    private var _bottom as String;
    private var _press as String;
    private var _zombie as Zombie;

    function initialize() {
        View.initialize();
        _renderer = new GameRenderer();
        _top = Nav.str(Rez.Strings.TitleTop);
        _bottom = Nav.str(Rez.Strings.TitleBottom);
        _press = Nav.str(Rez.Strings.PressStart);
        _zombie = new Zombie(Theme.TITLE_KIND, 0.0, Config.ATTACK_DIST, 1.0);
        _zombie.state = ZState.ATTACK;
        _zombie.animPhase = 1.2;
    }

    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        // Zombies: facing 70°, a grave, a tree and a house around the zombie, and the moon (120°) out of
        // view, where it would sit behind "SHOOTER FPS". Each flavor picks its own heading (Theme).
        _renderer.drawBackground(dc, Theme.TITLE_HEADING, 0);
        _renderer.drawZombieFigure(dc, w * 0.5, h * 0.84, h * 0.42, _zombie);

        _renderer.drawOutlined(dc, w / 2, h * 0.17, Graphics.FONT_LARGE, _top, Theme.TITLE_TOP, just);
        _renderer.drawOutlined(dc, w / 2, h * 0.29, Graphics.FONT_SMALL, _bottom, Theme.TITLE_BOTTOM, just);
        _renderer.drawOutlined(dc, w / 2, h * 0.87, Graphics.FONT_XTINY, _press, Theme.TITLE_PRESS, just);
    }
}

class TitleDelegate extends WatchUi.BehaviorDelegate {
    function initialize() {
        BehaviorDelegate.initialize();
    }

    // START also as a key: on some touch watches the button does not raise onSelect.
    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_ENTER) {
            Nav.pushMainMenu();
            return true;
        }
        return BehaviorDelegate.onKey(keyEvent);
    }

    function onSelect() as Boolean {
        Nav.pushMainMenu();
        return true;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        Nav.pushMainMenu();
        return true;
    }
}
