import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

module TextFit {
    // The largest font, from `font` down to FONT_XTINY, in which `text` is at most maxW pixels wide:
    // some titles are long in French ("TOUS CÂLINÉS !") on the smallest screens.
    function font(dc as Dc, text as String, font as Graphics.FontDefinition, maxW as Numeric) as Graphics.FontDefinition {
        var f = font;
        while (f > Graphics.FONT_XTINY && dc.getTextWidthInPixels(text, f) > maxW) {
            f = (f - 1) as Graphics.FontDefinition;
        }
        return f;
    }

    // `text` broken into lines at most maxW pixels wide (Graphics.fitTextToArea: words are not cut;
    // what does not fit in maxH is cut short with an ellipsis).
    function lines(text as String, font as Graphics.FontType, maxW as Numeric, maxH as Numeric) as Array<String> {
        var fitted = Graphics.fitTextToArea(text, font, maxW.toNumber(), maxH.toNumber(), true);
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

// Layout, projection and text helpers shared by every flavor of the game. The flavor's WorldArt
// (source-zombie/, cute/source/) extends it with the world, the enemies and the weapon, and
// GameRenderer extends WorldArt with the HUD.
// Colours are taken from the 64-colour MIP palette so they look the same on MIP and AMOLED screens.
class RenderBase {
    const COL_BLACK = 0x000000;
    const COL_WHITE = 0xFFFFFF;
    const COL_DIM = 0x555555;
    const COL_LIGHT = 0xAAAAAA;
    const COL_RED = 0xFF0000;
    const COL_ORANGE = 0xFFAA00;
    const COL_YELLOW = 0xFFFF00;
    const COL_GREEN = 0x00FF00;

    protected var _w as Number = 0;
    protected var _h as Number = 0;
    protected var _cx as Float = 0.0;
    protected var _cy as Float = 0.0;
    protected var _s as Number = 0;          // min(width, height)
    protected var _u as Float = 1.0;        // layout unit: 1 px on a 240 px screen
    protected var _horizon as Float = 0.0;
    protected var _pxPerDeg as Float = 1.0;
    protected var _round as Boolean = true;
    protected var _world as Number = 0;      // adventure world being drawn (set by drawBackground)
    protected var _frozen as Boolean = false; // enemies frozen by the FREEZE power

    function initialize() {
    }

    // ------------------------------------------------------------------
    // Layout and projection
    // ------------------------------------------------------------------

    function setup(dc as Dc) as Void {
        if (dc.getWidth() == _w && dc.getHeight() == _h) {
            return;
        }
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2.0;
        _cy = _h / 2.0;
        _s = _w < _h ? _w : _h;
        _u = _s / 240.0;
        _horizon = _h * 0.50;
        _pxPerDeg = _w / Config.FOV_DEG;
        _round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;
    }

    function projectX(relDeg as Float) as Float {
        return _cx + relDeg * _pxPerDeg;
    }

    // 1.0 at attack distance, smaller further away.
    function depthK(dist as Float) as Float {
        var d = dist < 0.5 ? 0.5 : dist;
        return Config.ATTACK_DIST / d;
    }

    function groundY(dist as Float) as Float {
        return _horizon + _h * 0.40 * depthK(dist);
    }

    function bodyHeight(dist as Float, scale as Float) as Float {
        return _h * 0.72 * depthK(dist) * scale;
    }

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------

    function drawOutlined(dc as Dc, x as Numeric, y as Numeric, font as FontType, text as String,
            color as Number, just as Number) as Void {
        dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - 1, y, font, text, just);
        dc.drawText(x + 1, y, font, text, just);
        dc.drawText(x, y - 1, font, text, just);
        dc.drawText(x, y + 1, font, text, just);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, just);
    }

    // Pen width in layout units, at least 1 px.
    protected function _pen(units as Float) as Number {
        return _penPx(units * _u);
    }

    protected function _penPx(px as Float) as Number {
        var p = px.toNumber();
        return p < 1 ? 1 : p;
    }

    // False on touch watches without UP / DOWN buttons (Venu, vivoactive): they turn by dragging.
    protected function _hasUpDownButtons() as Boolean {
        var ds = System.getDeviceSettings();
        if (ds has :inputButtons) {
            return (ds.inputButtons & (System.BUTTON_INPUT_UP | System.BUTTON_INPUT_DOWN)) != 0;
        }
        return !ds.isTouchScreen;
    }

    protected function _str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    // Splits a string on single spaces.
    protected function _split(s as String) as Array<String> {
        var out = [] as Array<String>;
        var rest = s;
        var idx = rest.find(" ");
        while (idx != null) {
            var part = rest.substring(0, idx);
            if (part != null && part.length() > 0) {
                out.add(part);
            }
            var next = rest.substring(idx + 1, rest.length());
            rest = next != null ? next : "";
            idx = rest.find(" ");
        }
        if (rest.length() > 0) {
            out.add(rest);
        }
        return out;
    }
}
