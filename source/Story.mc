import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// The adventure's story: which texts are told before each level, the radio lines shown in game, and the
// story screen. The texts live in resources/strings/story.xml (one per game and language, with the same
// ids), so this code is shared by both games.

// One page of a story screen.
class StoryPage {
    var label as String;        // small line on top: "CHAPTER 2", "LEVEL 5", "PROLOGUE"
    var title as String;        // the world's name, or the prologue's / epilogue's title
    var text as ResourceId;

    function initialize(label_ as String, title_ as String, text_ as ResourceId) {
        label = label_;
        title = title_;
        text = text_;
    }
}

module Story {
    function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function worldName(world as Number) as String {
        var ids = [Rez.Strings.World1, Rez.Strings.World2, Rez.Strings.World3, Rez.Strings.World4] as Array<ResourceId>;
        return str(ids[MathUtil.minN(MathUtil.maxN(world, 0), ids.size() - 1)]);
    }

    // Pages told before a level: the prologue before level 1, then the level's page, labelled with the
    // chapter on the first level of a world.
    function pagesForLevel(level as Number) as Array<StoryPage> {
        var texts = [Rez.Strings.StoryL1, Rez.Strings.StoryL2, Rez.Strings.StoryL3, Rez.Strings.StoryL4,
            Rez.Strings.StoryL5, Rez.Strings.StoryL6, Rez.Strings.StoryL7, Rez.Strings.StoryL8, Rez.Strings.StoryL9,
            Rez.Strings.StoryL10, Rez.Strings.StoryL11, Rez.Strings.StoryL12] as Array<ResourceId>;
        var pages = [] as Array<StoryPage>;
        if (level == 1) {
            var prologue = str(Rez.Strings.PrologueLabel);
            var title = str(Rez.Strings.PrologueTitle);
            pages.add(new StoryPage(prologue, title, Rez.Strings.StoryPrologue1));
            pages.add(new StoryPage(prologue, title, Rez.Strings.StoryPrologue2));
        }
        var world = Adventure.worldOf(level);
        var label = Adventure.isWorldStart(level)
            ? str(Rez.Strings.ChapterLabel) + " " + (world + 1).toString()
            : str(Rez.Strings.LevelUpper) + " " + level.toString();
        var i = MathUtil.minN(MathUtil.maxN(level, 1), texts.size()) - 1;
        pages.add(new StoryPage(label, worldName(world), texts[i]));
        return pages;
    }

    function epilogue() as Array<StoryPage> {
        var label = str(Rez.Strings.EpilogueLabel);
        var title = str(Rez.Strings.EpilogueTitle);
        return [new StoryPage(label, title, Rez.Strings.StoryEpilogue1),
            new StoryPage(label, title, Rez.Strings.StoryEpilogue2)] as Array<StoryPage>;
    }

    // Text of a radio line (Adventure.RADIO_*), or null. The power hint names the buttons of this watch:
    // UP / DOWN in compass mode, a long press on touch screens, else MENU (hold UP).
    function radioText(id as Number, manual as Boolean) as String or Null {
        if (id > Adventure.RADIO_LEVEL && id <= Adventure.RADIO_LEVEL + Config.CAMPAIGN_LEVELS) {
            var lines = [Rez.Strings.RadioL1, Rez.Strings.RadioL2, Rez.Strings.RadioL3, Rez.Strings.RadioL4,
                Rez.Strings.RadioL5, Rez.Strings.RadioL6, Rez.Strings.RadioL7, Rez.Strings.RadioL8,
                Rez.Strings.RadioL9, Rez.Strings.RadioL10, Rez.Strings.RadioL11, Rez.Strings.RadioL12] as Array<ResourceId>;
            return str(lines[id - Adventure.RADIO_LEVEL - 1]);
        } else if (id == Adventure.RADIO_CRATE) {
            return str(Rez.Strings.RadioCrate);
        } else if (id == Adventure.RADIO_POWER) {
            var ds = System.getDeviceSettings();
            var upDown = !ds.isTouchScreen;
            if (ds has :inputButtons) {
                upDown = (ds.inputButtons & (System.BUTTON_INPUT_UP | System.BUTTON_INPUT_DOWN)) != 0;
            }
            if (!manual && upDown) {
                return str(Rez.Strings.RadioPowerButtons);
            }
            return str(ds.isTouchScreen ? Rez.Strings.RadioPowerTouch : Rez.Strings.RadioPowerMenu);
        } else if (id == Adventure.RADIO_KIND + ZombieKind.CRAWLER) {
            return str(Rez.Strings.RadioCrawler);
        } else if (id == Adventure.RADIO_KIND + ZombieKind.SPITTER) {
            return str(Rez.Strings.RadioSpitter);
        } else if (id == Adventure.RADIO_KIND + ZombieKind.BLOATER) {
            return str(Rez.Strings.RadioBloater);
        } else if (id >= Adventure.RADIO_BOSS && id < Adventure.RADIO_BOSS + Config.WORLDS) {
            var bosses = [Rez.Strings.RadioBoss1, Rez.Strings.RadioBoss2, Rez.Strings.RadioBoss3,
                Rez.Strings.RadioBoss4] as Array<ResourceId>;
            return str(bosses[id - Adventure.RADIO_BOSS]);
        }
        return null;
    }
}

// Story screen: the world turning slowly behind a dark panel, the page typed out letter by letter.
// START / tap: show the whole page, then the next one. BACK: skip the story. Calls `done` at the end.
class StoryView extends WatchUi.View {
    const TICK_MS = 50;
    const CHARS_PER_S = 38.0;

    private var _pages as Array<StoryPage>;
    private var _world as Number;
    private var _done as Method() as Void;
    private var _art as WorldArt;
    private var _timer as Timer.Timer;
    private var _page as Number = 0;
    private var _chars as Float = 0.0;
    private var _total as Number = 0;          // characters of the page
    private var _lines as Array<String> or Null = null;
    private var _heading as Float = 0.0;
    private var _finished as Boolean = false;

    function initialize(pages as Array<StoryPage>, world as Number, done as Method() as Void) {
        View.initialize();
        _pages = pages;
        _world = world;
        _done = done;
        _art = new WorldArt();
        _timer = new Timer.Timer();
        _heading = 40.0 + 90.0 * world;
    }

    function onShow() as Void {
        _timer.start(method(:onTick), TICK_MS, true);
    }

    function onHide() as Void {
        _timer.stop();
    }

    function onTick() as Void {
        _heading = MathUtil.norm360(_heading + 4.0 * TICK_MS / 1000.0);
        if (_chars < _total) {
            _chars += CHARS_PER_S * TICK_MS / 1000.0;
        }
        WatchUi.requestUpdate();
    }

    // START: the whole page at once, then the next page.
    function advance() as Void {
        if (_lines != null && _chars < _total) {
            _chars = _total.toFloat();
        } else if (_page + 1 < _pages.size()) {
            _page += 1;
            _lines = null;
            _chars = 0.0;
        } else {
            finish();
        }
        WatchUi.requestUpdate();
    }

    function finish() as Void {
        if (!_finished) {
            _finished = true;
            _timer.stop();
            _done.invoke();
        }
    }

    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2.0;
        var page = _pages[_page];
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        _art.drawBackground(dc, _heading, _world);

        // Dark panel
        var px = w * 0.08;
        var py = h * 0.13;
        dc.setColor(Theme.STORY_PANEL, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(px, py, w - 2 * px, h - 2 * py, w * 0.08);
        dc.setColor(Theme.STORY_BORDER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(w >= 360 ? 3 : 2);
        dc.drawRoundedRectangle(px, py, w - 2 * px, h - 2 * py, w * 0.08);

        // Label and title
        dc.setColor(Theme.STORY_LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.205, Graphics.FONT_XTINY, page.label, just);
        var titleFont = TextFit.font(dc, page.title, Graphics.FONT_SMALL, w * 0.74);
        dc.setColor(Theme.STORY_TITLE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.29, titleFont, page.title, just);

        // Text, typed out: every line is placed where the whole page puts it, so nothing moves.
        var font = Graphics.FONT_XTINY;
        var lineH = dc.getFontHeight(font);
        var top = h * 0.36;
        var bottom = h * 0.80;
        if (_lines == null) {
            _lines = _wrap(Story.str(page.text), font, w * 0.76, bottom - top);
            _total = 0;
            for (var i = 0; i < (_lines as Array<String>).size(); i++) {
                _total += (_lines as Array<String>)[i].length();
            }
        }
        var lines = _lines as Array<String>;
        var y = (top + bottom) / 2.0 - lines.size() * lineH / 2.0;
        var left = _chars.toNumber();
        dc.setColor(Theme.STORY_TEXT, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < lines.size() && left > 0; i++) {
            var line = lines[i];
            var x0 = cx - dc.getTextWidthInPixels(line, font) / 2.0;
            var part = left >= line.length() ? line : line.substring(0, left) as String;
            dc.drawText(x0, y, font, part, Graphics.TEXT_JUSTIFY_LEFT);
            left -= line.length();
            y += lineH;
        }

        // Page dots, and a blinking arrow once the page is complete
        var n = _pages.size();
        var dotY = h * 0.835;
        var r = w * 0.012 < 2.0 ? 2.0 : w * 0.012;
        var gap = r * 3.5;
        for (var d = 0; d < n; d++) {
            dc.setColor(d == _page ? Theme.STORY_TITLE : 0x555555, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cx + (d - (n - 1) / 2.0) * gap, dotY, r);
        }
        if (_chars >= _total && (System.getTimer() / 400) % 2 == 0) {
            var ax = cx + ((n - 1) / 2.0 + 1.0) * gap + r;
            dc.setColor(Theme.STORY_TITLE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[ax, dotY - r * 1.6], [ax + r * 2.2, dotY], [ax, dotY + r * 1.6]] as Array<Point2D>);
        }
    }

    // Splits the text in lines of at most maxW pixels (Graphics.fitTextToArea does the wrapping).
    private function _wrap(text as String, font as Graphics.FontType, maxW as Float, maxH as Float) as Array<String> {
        var fitted = Graphics.fitTextToArea(text, font, maxW.toNumber(), maxH.toNumber(), false);
        var rest = fitted != null ? fitted : text;
        var out = [] as Array<String>;
        var idx = rest.find("\n");
        while (idx != null) {
            out.add(rest.substring(0, idx) as String);
            rest = rest.substring(idx + 1, rest.length()) as String;
            idx = rest.find("\n");
        }
        out.add(rest);
        return out;
    }
}

class StoryDelegate extends WatchUi.BehaviorDelegate {
    private var _view as StoryView;

    function initialize(view as StoryView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    // START also as a key: on some touch watches the button does not raise onSelect.
    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_ENTER) {
            _view.advance();
            return true;
        }
        return BehaviorDelegate.onKey(keyEvent);
    }

    function onSelect() as Boolean {
        _view.advance();
        return true;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        _view.advance();
        return true;
    }

    function onNextPage() as Boolean {
        _view.advance();
        return true;
    }

    function onBack() as Boolean {
        _view.finish();
        return true;
    }
}
