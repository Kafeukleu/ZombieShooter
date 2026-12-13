import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// The icon of a main menu item: a round badge in the item's colour with a glyph, drawn with Dc primitives to
// fill the icon area each watch gives it. The colours and shapes are data, one jsonData per item in each
// game's resources/drawables/menu.xml (the format is there), rather than code, which the 128 KB watches
// would hold through the whole game. The data is loaded at the first draw, so a menu built under a running
// game (pause, Quit) holds none yet, and dropped before a game starts (Nav.startGame): the game is built
// while the menu is still there.
class MenuIcon extends WatchUi.Drawable {
    private var _id as ResourceId;
    private var _glyph as Array or Null = null; // [badge colour, command...]; null until drawn, empty once released
    private var _progress as Float;             // the adventure's ring: the share of the levels cleared, 0 to 1

    function initialize(glyph as ResourceId, progress as Float) {
        Drawable.initialize({});
        _id = glyph;
        _progress = progress;
    }

    // Drops the glyph for good: the menu makes way for a game.
    function release() as Void {
        _glyph = [];
    }

    function draw(dc as Dc) as Void {
        var glyph = _glyph;
        if (glyph == null) {
            glyph = WatchUi.loadResource(_id) as Array;
            _glyph = glyph;
        }
        if (glyph.size() == 0) {
            return;
        }
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var x = w / 2.0;
        var y = h / 2.0;
        var r = (w < h ? w : h) / 2.0 - 1.0;
        var u = r * 0.0062;     // the glyph's unit: a hundredth of the glyph, which is 62 % of the badge
        var badge = glyph[0] as Number;
        dc.setColor(badge, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r);
        for (var i = 1; i < glyph.size(); i++) {
            var c = glyph[i] as Array<Number>;
            var op = c[0];
            dc.setColor(c[1] < 0 ? badge : c[1], Graphics.COLOR_TRANSPARENT);
            if (op == 0) {
                var points = [] as Array<Point2D>;
                for (var k = 2; k < c.size(); k += 2) {
                    points.add([x + c[k] * u, y + c[k + 1] * u] as Point2D);
                }
                dc.fillPolygon(points);
            } else if (op == 1) {
                dc.fillCircle(x + c[2] * u, y + c[3] * u, c[4] * u + 0.5);
            } else if (op == 2) {
                dc.fillEllipse(x + c[2] * u, y + c[3] * u, c[4] * u, c[5] * u);
            } else if (op == 3) {
                dc.fillRectangle(x + c[2] * u, y + c[3] * u, c[4] * u, c[5] * u);
            } else if (op == 6) {
                _ring(dc, x, y, r, c[2]);
            } else {
                dc.setPenWidth(MathUtil.maxN((c[2] * u).toNumber(), 1));
                if (op == 4) {
                    dc.drawLine(x + c[3] * u, y + c[4] * u, x + c[5] * u, y + c[6] * u);
                } else {
                    dc.drawArc(x + c[3] * u, y + c[4] * u, c[5] * u, Graphics.ARC_COUNTER_CLOCKWISE, c[6], c[7]);
                }
            }
        }
    }

    // The adventure's progress round the badge: the track (its colour is set), then the levels cleared in
    // `color`, clockwise from the top.
    private function _ring(dc as Dc, x as Float, y as Float, r as Float, color as Number) as Void {
        var pen = MathUtil.maxN((r * 0.16).toNumber(), 2);
        var rr = r - pen / 2.0;
        dc.setPenWidth(pen);
        dc.drawCircle(x, y, rr);
        var p = _progress;
        if (p <= 0.0) {
            return;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (p >= 1.0) {
            dc.drawCircle(x, y, rr);
        } else {
            var end = 90.0 - 360.0 * p;
            dc.drawArc(x, y, rr, Graphics.ARC_CLOCKWISE, 90, end < 0.0 ? end + 360.0 : end);
        }
    }
}

// The main menu's title, like the title screen: "ZOMBIE" in green and "SHOOTER FPS" in white ("LICK" in
// pink and "ATTACK!" in white). The dc is the title area, which differs from watch to watch: 137 x 57 px on
// a Forerunner 255 (already narrowed to what the round screen shows), 454 x 151 on a Venu 3 (the full width:
// the circle cuts the ends), 320 x 53 on a Venu Sq 2 (too short for two lines of its large fonts).
class MenuTitle extends WatchUi.Drawable {
    private var _top as String;
    private var _bottom as String;
    private var _radius as Float = 0.0;    // half the screen width on round screens, 0 on the others

    function initialize() {
        Drawable.initialize({});
        _top = Nav.str(Rez.Strings.TitleTop);
        _bottom = Nav.str(Rez.Strings.TitleBottom);
        var ds = System.getDeviceSettings();
        if (ds.screenShape == System.SCREEN_SHAPE_ROUND) {
            _radius = ds.screenWidth / 2.0;
        }
    }

    // One line in a readable font, else two lines, else one line in the smallest font.
    function draw(dc as Dc) as Void {
        for (var f = Graphics.FONT_SMALL; f >= Graphics.FONT_TINY; f--) {
            if (_oneLine(dc, f as Graphics.FontDefinition)) {
                return;
            }
        }
        for (var f = Graphics.FONT_SMALL; f >= Graphics.FONT_XTINY; f--) {
            if (_twoLines(dc, f as Graphics.FontDefinition, false)) {
                return;
            }
        }
        if (!_oneLine(dc, Graphics.FONT_XTINY)) {
            _twoLines(dc, Graphics.FONT_XTINY, true);
        }
    }

    // Draws the title on one line in `font` if it fits there; true when drawn.
    private function _oneLine(dc as Dc, font as Graphics.FontDefinition) as Boolean {
        var w = dc.getWidth();
        var y = dc.getHeight() / 2;
        var top = _top + " ";
        var tw = dc.getTextWidthInPixels(top + _bottom, font);
        if (tw > _room(w, y, dc.getFontHeight(font))) {
            return false;
        }
        var x = (w - tw) / 2;
        var left = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        _part(dc, x, y, font, top, Theme.TITLE_TOP, left);
        _part(dc, x + dc.getTextWidthInPixels(top, font), y, font, _bottom, Theme.TITLE_BOTTOM, left);
        return true;
    }

    // Draws the title on two lines in `font` if they fit there, or anyway when forced; true when drawn.
    private function _twoLines(dc as Dc, font as Graphics.FontDefinition, force as Boolean) as Boolean {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var fh = dc.getFontHeight(font);
        var y0 = h / 2 - fh / 2;
        var y1 = y0 + fh;
        if (!force && (fh * 2 > h || dc.getTextWidthInPixels(_top, font) > _room(w, y0, fh)
                || dc.getTextWidthInPixels(_bottom, font) > _room(w, y1, fh))) {
            return false;
        }
        var centre = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        _part(dc, w / 2, y0, font, _top, Theme.TITLE_TOP, centre);
        _part(dc, w / 2, y1, font, _bottom, Theme.TITLE_BOTTOM, centre);
        return true;
    }

    // The width a line of text fh pixels high, centred at y, can take: the dc's width and, when the dc is
    // as wide as a round screen (Venu 3), the circle's width at the top of the line, the dc starting at the
    // top of the screen. Narrower title areas (Forerunner 255, fēnix, D2 Air) already fit the circle.
    private function _room(w as Number, y as Numeric, fh as Number) as Float {
        var room = w.toFloat();
        var r = _radius;
        if (r > 0.0 && w >= r * 2.0 - 1.0) {
            var d = r - (y - fh * 0.4);
            var chord = d >= r ? 0.0 : 1.84 * Math.sqrt(r * r - d * d).toFloat();
            if (chord < room) {
                room = chord;
            }
        }
        return room;
    }

    private function _part(dc as Dc, x as Numeric, y as Numeric, font as Graphics.FontDefinition, text as String,
            color as Number, just as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, just);
    }
}
