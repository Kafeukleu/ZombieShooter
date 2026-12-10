import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

// Lick Attack! scenery: the four worlds of the adventure, seen all around the player.
//   0 the sunny meadow: rainbow, smiling sun, round trees, tulips, a cottage, flowers in the grass.
//   1 the beach: the sea on the horizon, palm trees, parasols, sandcastles, shells and starfish.
//   2 the snowy peak: mountains, falling snow, snowy pines, snowmen, a chalet.
//   3 candy land: pink sky, rainbow, lollipops, candy canes, the cupcake castle, sprinkles on the ground.
// Every world uses the same positions (bearings) for its props, clouds and ground details; only their
// look changes. Same methods as the zombie Scenery (../../source-zombie/Scenery.mc).
class Scenery extends RenderBase {
    const COL_SUN = 0xFFFF55;
    const COL_SUN_RAY = 0xFFAA00;
    const COL_LEAF = 0x00AA00;
    const COL_PINK = 0xFF55AA;
    const COL_HOT_PINK = 0xFF0055;
    const COL_PALE_PINK = 0xFFAAFF;      // hit flash
    const COL_BLUSH = 0xFFAAAA;
    const COL_OUTLINE = 0x550000;
    const COL_BROWN = 0xAA5500;
    const COL_CREAM = 0xFFFFAA;
    const COL_TAN = 0xFFAA55;
    const COL_SEA = 0x0055AA;
    const COL_ICE = 0xAAFFFF;

    const SUN_BEARING = 120.0;
    const RAINBOW_BEARING = 40.0;

    // Per world: sky, sky near the horizon, ground, ground lines, shadows under the animals.
    const SKY = [0x55AAFF, 0x55AAFF, 0x55AAFF, 0xFFAAFF];
    const SKY_LOW = [0xAAFFFF, 0xAAFFFF, 0xAAFFFF, 0xFFFFFF];
    const GROUND = [0x55AA00, 0xFFFFAA, 0xAAFFFF, 0xAAFFAA];      // icy snow: white text stays readable on it
    const GROUND_LINE = [0x00AA00, 0xFFAA55, 0x55AAFF, 0x55AA55];
    const SHADOW = [0x00AA00, 0xFFAA55, 0x55AAFF, 0x55AA55];
    // Mountains of the snowy peak: [bearing, height in per mille of the screen height]
    const PEAKS = [[25, 150], [95, 190], [160, 140], [215, 200], [290, 160], [335, 130]];

    // [bearing, type]: type 0, 1 or 2, drawn by each world in its own way (_drawProp).
    private var _props as Array<Array<Number>>;
    // [bearing, y in per mille of the height, size in per mille of the height]
    private var _clouds as Array<Array<Number>>;
    // [bearing, depth x 10]: flowers, shells, sparkles, sprinkles; snowflakes in the sky.
    private var _flowers as Array<Array<Number>>;

    function initialize() {
        RenderBase.initialize();
        _props = [
            [15, 0], [48, 1], [62, 0], [95, 2], [140, 0], [175, 1], [190, 1], [228, 0],
            [262, 2], [290, 0], [318, 1], [335, 0]
        ] as Array<Array<Number>>;
        _clouds = [
            [8, 300, 34], [52, 250, 26], [84, 330, 30], [132, 280, 38], [176, 240, 26], [212, 320, 34],
            [256, 260, 30], [298, 310, 38], [338, 250, 26]
        ] as Array<Array<Number>>;
        _flowers = [
            [10, 40], [37, 90], [70, 55], [99, 130], [124, 35], [151, 75], [168, 110], [197, 45],
            [222, 95], [245, 60], [271, 120], [296, 40], [312, 85], [341, 55], [355, 140], [83, 30]
        ] as Array<Array<Number>>;
    }

    function drawBackground(dc as Dc, heading as Float, world as Number) as Void {
        setup(dc);
        var w = world < 0 || world > 3 ? 0 : world;
        _world = w;
        var hz = _horizon;
        var t = System.getTimer();

        // Sky, paler near the horizon
        dc.setColor(SKY[w] as Number, SKY[w] as Number);
        dc.clear();
        dc.setColor(SKY_LOW[w] as Number, SKY_LOW[w] as Number);
        dc.fillRectangle(0, hz - _h * 0.16, _w, _h * 0.16);

        // Rainbow over the meadow and candy land
        if (w == 0 || w == 3) {
            var rRel = MathUtil.wrapDeg(RAINBOW_BEARING - heading);
            var rr = _h * 0.17;
            if (MathUtil.absF(rRel) < Config.HALF_FOV_DEG + rr / _pxPerDeg) {
                _drawRainbow(dc, projectX(rRel), hz, rr);
            }
        }

        // Sun
        var sRel = MathUtil.wrapDeg(SUN_BEARING - heading);
        if (MathUtil.absF(sRel) < Config.HALF_FOV_DEG + 12.0) {
            _drawSun(dc, projectX(sRel), _h * 0.27, _s * 0.05);
        }

        // Clouds
        dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < _clouds.size(); i++) {
            var rel = MathUtil.wrapDeg(_clouds[i][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 8.0) {
                var cs = _h * _clouds[i][2] / 1000.0;
                var cx = projectX(rel);
                var cy = _h * _clouds[i][1] / 1000.0;
                dc.fillCircle(cx - cs * 0.9, cy, cs * 0.55);
                dc.fillCircle(cx, cy - cs * 0.3, cs * 0.75);
                dc.fillCircle(cx + cs * 0.9, cy, cs * 0.55);
                dc.fillRectangle(cx - cs * 0.9, cy, cs * 1.8, cs * 0.55);
            }
        }

        if (w == 1) {
            // The sea, with little waves
            var sea = _h * 0.045;
            dc.setColor(COL_SEA, COL_SEA);
            dc.fillRectangle(0, hz - sea, _w, sea);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.0));
            var shift = (t / 600) % 2 == 0 ? 0.0 : 6.0;
            var k0 = Math.floor((heading - Config.HALF_FOV_DEG) / 12.0).toNumber();
            for (var k = k0; k <= k0 + 7; k++) {
                var wx = projectX(MathUtil.wrapDeg(k * 12.0 + shift - heading));
                var wy = hz - sea * ((k % 2) == 0 ? 0.65 : 0.35);
                dc.drawLine(wx - 4.0 * _u, wy, wx + 4.0 * _u, wy);
            }
        } else if (w == 2) {
            _drawPeaks(dc, heading, hz);
        }

        // Far props on the horizon
        for (var p = 0; p < _props.size(); p++) {
            var rel = MathUtil.wrapDeg(_props[p][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 8.0) {
                _drawProp(dc, projectX(rel), hz, _props[p][1], w);
            }
        }

        // Ground
        dc.setColor(GROUND[w] as Number, GROUND[w] as Number);
        dc.fillRectangle(0, hz, _w, _h - hz);
        dc.setPenWidth(1);
        dc.setColor(GROUND_LINE[w] as Number, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, hz, _w, hz);
        dc.drawLine(0, groundY(9.0), _w, groundY(9.0));
        dc.drawLine(0, groundY(4.5), _w, groundY(4.5));

        // Ground details: they slide when the player turns
        for (var i = 0; i < _flowers.size(); i++) {
            var rel = MathUtil.wrapDeg(_flowers[i][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 3.0) {
                var depth = _flowers[i][1] / 10.0;
                _drawGroundDetail(dc, projectX(rel), groundY(depth), 8.0 * _u * depthK(depth), i);
            }
        }

        // Snow falling on the peak
        if (w == 2) {
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            var f = _u * 1.6 < 1.0 ? 1.0 : _u * 1.6;
            for (var i = 0; i < _flowers.size(); i++) {
                var rel = MathUtil.wrapDeg(_flowers[i][0] * 3 - heading);
                if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 2.0) {
                    var fall = (_flowers[i][1] * 37 + t / (18 + (i % 3) * 8)) % _h;
                    dc.fillCircle(projectX(rel) + MathUtil.sinDeg(fall * 3.0) * 3.0 * _u, fall, f);
                }
            }
        }
    }

    private function _drawRainbow(dc as Dc, x as Float, hz as Float, r as Float) as Void {
        var bands = [0xFF0000, 0xFFAA00, 0xFFFF00, 0x55FF00, 0x00AAFF, 0xAA55FF] as Array<Number>;
        var b = r * 0.09;
        dc.setPenWidth(_penPx(b + 1.0));
        for (var i = 0; i < bands.size(); i++) {
            dc.setColor(bands[i], Graphics.COLOR_TRANSPARENT);
            dc.drawArc(x, hz, r - b * (i + 0.5), Graphics.ARC_COUNTER_CLOCKWISE, 0, 180);
        }
    }

    // A smiling sun.
    private function _drawSun(dc as Dc, x as Float, y as Float, r as Float) as Void {
        dc.setColor(COL_SUN_RAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_pen(2.0));
        for (var a = 0; a < 360; a += 45) {
            var c = MathUtil.cosDeg(a.toFloat());
            var s = MathUtil.sinDeg(a.toFloat());
            dc.drawLine(x + c * r * 1.3, y + s * r * 1.3, x + c * r * 1.7, y + s * r * 1.7);
        }
        dc.setColor(COL_SUN, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r);
        dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
        var e = r * 0.1 < 1.0 ? 1.0 : r * 0.1;
        dc.fillCircle(x - r * 0.32, y - r * 0.12, e);
        dc.fillCircle(x + r * 0.32, y - r * 0.12, e);
        dc.setPenWidth(_pen(1.0));
        dc.drawArc(x, y + r * 0.05, r * 0.4, Graphics.ARC_COUNTER_CLOCKWISE, 200, 340);
    }

    // Snowy mountains behind the horizon.
    private function _drawPeaks(dc as Dc, heading as Float, hz as Float) as Void {
        for (var i = 0; i < PEAKS.size(); i++) {
            var peak = PEAKS[i] as Array<Number>;
            var rel = MathUtil.wrapDeg(peak[0] - heading);
            var half = 28.0;
            if (MathUtil.absF(rel) >= Config.HALF_FOV_DEG + half) {
                continue;
            }
            var x = projectX(rel);
            var hw = half * _pxPerDeg;
            var ph = _h * peak[1] / 1000.0;
            dc.setColor(0xAAAAFF, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - hw, hz], [x, hz - ph], [x + hw, hz]] as Array<Point2D>);
            dc.setColor(0x5555AA, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x, hz - ph], [x + hw, hz], [x + hw * 0.35, hz]] as Array<Point2D>);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - hw * 0.36, hz - ph * 0.64], [x, hz - ph], [x + hw * 0.36, hz - ph * 0.64],
                [x + hw * 0.12, hz - ph * 0.7], [x - hw * 0.1, hz - ph * 0.6]] as Array<Point2D>);
        }
    }

    // ------------------------------------------------------------------
    // Props
    // ------------------------------------------------------------------

    private function _drawProp(dc as Dc, x as Float, hz as Float, type as Number, world as Number) as Void {
        if (world == 1) {
            _drawBeachProp(dc, x, hz, type);
        } else if (world == 2) {
            _drawSnowProp(dc, x, hz, type);
        } else if (world == 3) {
            _drawCandyProp(dc, x, hz, type);
        } else {
            _drawMeadowProp(dc, x, hz, type);
        }
    }

    private function _drawMeadowProp(dc as Dc, x as Float, hz as Float, type as Number) as Void {
        if (type == 0) {
            // Round tree
            var th = _h * 0.085;
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - th * 0.07, hz - th * 0.5, th * 0.14, th * 0.5);
            dc.setColor(COL_LEAF, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, hz - th * 0.72, th * 0.32);
            dc.fillCircle(x - th * 0.22, hz - th * 0.52, th * 0.22);
            dc.fillCircle(x + th * 0.22, hz - th * 0.52, th * 0.22);
            dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            var f = th * 0.05 < 1.0 ? 1.0 : th * 0.05;
            dc.fillCircle(x - th * 0.12, hz - th * 0.8, f);
            dc.fillCircle(x + th * 0.18, hz - th * 0.62, f);
        } else if (type == 1) {
            // Tulip
            var g = _h * 0.035;
            dc.setColor(COL_LEAF, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.5));
            dc.drawLine(x, hz, x, hz - g);
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - g * 0.32, hz - g], [x - g * 0.36, hz - g * 1.55], [x - g * 0.12, hz - g * 1.3],
                [x, hz - g * 1.6], [x + g * 0.12, hz - g * 1.3], [x + g * 0.36, hz - g * 1.55], [x + g * 0.32, hz - g],
                [x, hz - g * 0.85]] as Array<Point2D>);
        } else {
            // Cottage with a pink roof and a heart on the wall
            var hw = _h * 0.04;
            var hh = _h * 0.045;
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - hw, hz - hh, hw * 2.0, hh);
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - hw * 1.25, hz - hh], [x, hz - hh * 1.85], [x + hw * 1.25, hz - hh]] as Array<Point2D>);
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x + hw * 0.2, hz - hh * 0.6, hw * 0.45, hh * 0.6);
            dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            _fillHeart(dc, x - hw * 0.45, hz - hh * 0.55, hw * 0.65);
        }
    }

    private function _drawBeachProp(dc as Dc, x as Float, hz as Float, type as Number) as Void {
        if (type == 0) {
            // Palm tree with coconuts
            var th = _h * 0.1;
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(th * 0.09));
            dc.drawLine(x, hz, x + th * 0.08, hz - th * 0.5);
            dc.drawLine(x + th * 0.08, hz - th * 0.5, x + th * 0.2, hz - th * 0.92);
            var tx = x + th * 0.2;
            var ty = hz - th * 0.92;
            dc.setColor(COL_LEAF, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(th * 0.07));
            dc.drawLine(tx, ty, tx - th * 0.45, ty + th * 0.2);
            dc.drawLine(tx, ty, tx + th * 0.45, ty + th * 0.18);
            dc.drawLine(tx, ty, tx - th * 0.3, ty - th * 0.18);
            dc.drawLine(tx, ty, tx + th * 0.32, ty - th * 0.15);
            dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(tx - th * 0.05, ty + th * 0.07, th * 0.05 + 0.5);
            dc.fillCircle(tx + th * 0.06, ty + th * 0.08, th * 0.05 + 0.5);
        } else if (type == 1) {
            // Striped parasol
            var r = _h * 0.04;
            var py = hz - r * 1.2;
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.0));
            dc.drawLine(x, hz, x, py - r * 0.6);
            dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - r, py], [x - r * 0.7, py - r * 0.5], [x, py - r * 0.72], [x + r * 0.7, py - r * 0.5],
                [x + r, py]] as Array<Point2D>);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - r * 0.3, py], [x, py - r * 0.72], [x + r * 0.3, py]] as Array<Point2D>);
        } else {
            // Sandcastle with a little flag
            var cw = _h * 0.045;
            var ch = _h * 0.025;
            dc.setColor(COL_TAN, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - cw, hz - ch, cw * 2.0, ch);
            dc.fillRectangle(x - cw, hz - ch * 1.8, cw * 0.55, ch * 0.8);
            dc.fillRectangle(x + cw * 0.45, hz - ch * 1.8, cw * 0.55, ch * 0.8);
            dc.fillRectangle(x - cw * 0.3, hz - ch * 2.2, cw * 0.6, ch * 1.2);
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - cw * 0.15, hz - ch * 0.6, cw * 0.3, ch * 0.6);
            dc.setPenWidth(1);
            dc.drawLine(x, hz - ch * 2.2, x, hz - ch * 3.3);
            dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x, hz - ch * 3.3], [x + cw * 0.45, hz - ch * 3.0], [x, hz - ch * 2.7]] as Array<Point2D>);
        }
    }

    private function _drawSnowProp(dc as Dc, x as Float, hz as Float, type as Number) as Void {
        if (type == 0) {
            // Snowy pine
            var th = _h * 0.095;
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - th * 0.05, hz - th * 0.15, th * 0.1, th * 0.15);
            for (var k = 0; k < 3; k++) {
                var by = hz - th * (0.12 + 0.26 * k);
                var hw = th * (0.34 - 0.08 * k);
                dc.setColor(0x005500, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[x - hw, by], [x, by - th * 0.36], [x + hw, by]] as Array<Point2D>);
                dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[x - hw * 0.45, by - th * 0.2], [x, by - th * 0.36], [x + hw * 0.45, by - th * 0.2]] as Array<Point2D>);
            }
        } else if (type == 1) {
            // Snowman with a scarf and a carrot nose
            var r = _h * 0.016;
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, hz - r, r * 1.2);
            dc.fillCircle(x, hz - r * 2.9, r * 0.9);
            dc.fillCircle(x, hz - r * 4.3, r * 0.65);
            dc.setColor(0xFF0000, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - r * 0.7, hz - r * 3.75, r * 1.4, r * 0.35 + 0.5);
            dc.setColor(COL_ORANGE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x, hz - r * 4.4], [x + r * 0.8, hz - r * 4.25], [x, hz - r * 4.1]] as Array<Point2D>);
            dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - r * 0.25, hz - r * 4.5, r * 0.1 + 0.5);
            dc.fillCircle(x + r * 0.25, hz - r * 4.5, r * 0.1 + 0.5);
        } else {
            // Chalet with a snowy roof and a warm window
            var hw = _h * 0.04;
            var hh = _h * 0.04;
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - hw, hz - hh, hw * 2.0, hh);
            dc.fillRectangle(x + hw * 0.4, hz - hh * 1.9, hw * 0.3, hh * 0.6);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - hw * 1.3, hz - hh * 0.9], [x, hz - hh * 1.8], [x + hw * 1.3, hz - hh * 0.9]] as Array<Point2D>);
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - hw * 0.5, hz - hh * 0.65, hw * 0.4, hh * 0.35);
            dc.fillRectangle(x + hw * 0.15, hz - hh * 0.65, hw * 0.4, hh * 0.35);
        }
    }

    private function _drawCandyProp(dc as Dc, x as Float, hz as Float, type as Number) as Void {
        if (type == 0) {
            // Lollipop
            var th = _h * 0.09;
            var r = th * 0.3;
            var cy = hz - th + r;
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(th * 0.06));
            dc.drawLine(x, hz, x, cy);
            dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, cy, r);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, cy, r * 0.68);
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, cy, r * 0.48);
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, cy, r * 0.2);
        } else if (type == 1) {
            // Candy cane
            var g = _h * 0.05;
            var pen = _penPx(g * 0.16);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(pen);
            dc.drawLine(x, hz, x, hz - g);
            dc.drawArc(x + g * 0.22, hz - g, g * 0.22, Graphics.ARC_COUNTER_CLOCKWISE, 0, 180);
            dc.setColor(0xFF0000, Graphics.COLOR_TRANSPARENT);
            for (var k = 0; k < 4; k++) {
                var sy = hz - g * (0.15 + 0.24 * k);
                dc.fillRectangle(x - pen / 2.0, sy, pen, g * 0.09 + 0.5);
            }
        } else {
            // The cupcake castle
            var cw = _h * 0.05;
            var ch = _h * 0.035;
            dc.setColor(COL_TAN, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - cw, hz - ch], [x + cw, hz - ch], [x + cw * 0.75, hz], [x - cw * 0.75, hz]] as Array<Point2D>);
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            for (var k = -1; k <= 1; k++) {
                dc.drawLine(x + k * cw * 0.4, hz - ch, x + k * cw * 0.32, hz);
            }
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - cw * 0.55, hz - ch * 1.25, cw * 0.45);
            dc.fillCircle(x + cw * 0.55, hz - ch * 1.25, cw * 0.45);
            dc.fillCircle(x, hz - ch * 1.6, cw * 0.55);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, hz - ch * 2.3, cw * 0.32);
            dc.setColor(0xFF0000, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, hz - ch * 2.75, cw * 0.18 + 0.5);
            dc.setPenWidth(1);
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(x - cw * 0.7, hz - ch * 1.5, x - cw * 0.7, hz - ch * 2.6);
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - cw * 0.7, hz - ch * 2.6], [x - cw * 0.25, hz - ch * 2.4], [x - cw * 0.7, hz - ch * 2.2]] as Array<Point2D>);
        }
    }

    // ------------------------------------------------------------------
    // Ground details
    // ------------------------------------------------------------------

    private function _drawGroundDetail(dc as Dc, x as Float, y as Float, s as Float, i as Number) as Void {
        if (_world == 1) {
            if (i % 2 == 0) {
                // Shell
                dc.setColor(i % 4 == 0 ? COL_BLUSH : COL_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[x - s * 0.5, y - s * 0.5], [x, y], [x + s * 0.5, y - s * 0.5], [x, y - s * 0.8]] as Array<Point2D>);
            } else {
                // Starfish
                dc.setColor(COL_ORANGE, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(_penPx(s * 0.2));
                var cy = y - s * 0.45;
                for (var a = 0; a < 5; a++) {
                    var deg = a * 72.0 - 90.0;
                    dc.drawLine(x, cy, x + MathUtil.cosDeg(deg) * s * 0.5, cy + MathUtil.sinDeg(deg) * s * 0.45);
                }
            }
        } else if (_world == 2) {
            // Ice sparkle
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            var cy = y - s * 0.4;
            dc.drawLine(x - s * 0.4, cy, x + s * 0.4, cy);
            dc.drawLine(x, cy - s * 0.4, x, cy + s * 0.4);
        } else if (_world == 3) {
            // Sprinkles
            var cols = [COL_HOT_PINK, COL_YELLOW, 0x55AAFF, COL_WHITE] as Array<Number>;
            dc.setPenWidth(_penPx(s * 0.18));
            for (var k = 0; k < 3; k++) {
                dc.setColor(cols[(i + k) % 4], Graphics.COLOR_TRANSPARENT);
                var sx = x + (k - 1) * s * 0.5;
                var sy = y - s * (0.2 + 0.15 * (k % 2));
                dc.drawLine(sx - s * 0.15, sy + s * 0.1 * (k - 1), sx + s * 0.15, sy - s * 0.1 * (k - 1));
            }
        } else {
            var petal = i % 3 == 0 ? COL_WHITE : (i % 3 == 1 ? COL_PINK : COL_YELLOW);
            _drawFlower(dc, x, y, s, petal);
        }
    }

    private function _drawFlower(dc as Dc, x as Float, y as Float, s as Float, petal as Number) as Void {
        dc.setColor(petal, Graphics.COLOR_TRANSPARENT);
        var cy = y - s;
        if (s < 2.5) {
            dc.fillCircle(x, cy, 1.0);
            return;
        }
        var pr = s * 0.42;
        dc.fillCircle(x - s * 0.55, cy, pr);
        dc.fillCircle(x + s * 0.55, cy, pr);
        dc.fillCircle(x, cy - s * 0.55, pr);
        dc.fillCircle(x, cy + s * 0.55, pr);
        dc.setColor(COL_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, cy, s * 0.32);
    }

    // A filled heart centred on (x, y), s pixels wide, in the current colour.
    protected function _fillHeart(dc as Dc, x as Float, y as Float, s as Float) as Void {
        if (s < 4.0) {
            dc.fillCircle(x, y, s * 0.5 < 1.0 ? 1.0 : s * 0.5);
            return;
        }
        var r = s * 0.27;
        dc.fillCircle(x - s * 0.23, y - s * 0.12, r);
        dc.fillCircle(x + s * 0.23, y - s * 0.12, r);
        dc.fillPolygon([[x - s * 0.49, y - s * 0.04], [x + s * 0.49, y - s * 0.04], [x, y + s * 0.45]] as Array<Point2D>);
    }
}
