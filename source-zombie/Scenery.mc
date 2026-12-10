import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

// Zombie Shooter FPS scenery: the four worlds of the adventure, seen all around the player.
//   0 the graveyard: night sky, stars, moon, dead trees, graves, an abandoned house.
//   1 the ruined town: red dusk, embers, ruined buildings, street lamps, burnt cars, cracked asphalt.
//   2 the swamp: green fog, fireflies, willows, reeds, mossy dead trees, puddles.
//   3 the lab: toxic glow, fence, barrels, floodlights, the lab with its alarm beacon.
// Every world uses the same positions (bearings) for its props, stars and ground details; only their
// look changes. Drawn with Dc primitives only, so it adapts to every screen size.
class Scenery extends RenderBase {
    const COL_FOG = 0x555555;
    const COL_GRASS = 0x005500;
    const COL_MOON = 0xFFFFAA;
    const COL_STAR = 0xAAAAAA;
    const COL_PROP = 0x555555;
    const COL_EMBER = 0xFFAA00;
    const COL_FIREFLY = 0xFFFF55;
    const COL_TOXIC = 0x00AA00;
    const COL_TOXIC_LIGHT = 0x55FF55;

    const MOON_BEARING = 120.0;

    // Per world: sky band near the horizon, its height (per mille of the screen height), and the
    // colour of the horizon line.
    const SKY_BAND = [0x000055, 0x550000, 0x005555, 0x005500];
    const SKY_BAND_H = [220, 220, 180, 120];
    const HORIZON = [0x555555, 0xAA5500, 0x555555, 0x55FF55];
    const GROUND_LINE = [0x005500, 0x555555, 0x005555, 0x555555];

    // [bearing, type]: type 0, 1 or 2, drawn by each world in its own way (_drawProp).
    private var _props as Array<Array<Number>>;
    // [bearing, y in per mille of the height]: stars, embers or fireflies.
    private var _stars as Array<Array<Number>>;
    // [bearing, depth x 10]: grass tufts, cracks, puddles.
    private var _tufts as Array<Array<Number>>;

    function initialize() {
        RenderBase.initialize();
        _props = [
            [15, 0], [48, 1], [62, 0], [95, 2], [140, 0], [175, 1], [190, 1], [228, 0],
            [262, 2], [290, 0], [318, 1], [335, 0]
        ] as Array<Array<Number>>;
        _stars = [
            [5, 120], [33, 210], [58, 90], [80, 260], [104, 150], [131, 80], [157, 230], [183, 130],
            [209, 200], [236, 100], [251, 270], [277, 160], [303, 70], [326, 240], [348, 180]
        ] as Array<Array<Number>>;
        _tufts = [
            [10, 40], [37, 90], [70, 55], [99, 130], [124, 35], [151, 75], [168, 110], [197, 45],
            [222, 95], [245, 60], [271, 120], [296, 40], [312, 85], [341, 55], [355, 140], [83, 30]
        ] as Array<Array<Number>>;
    }

    function drawBackground(dc as Dc, heading as Float, world as Number) as Void {
        setup(dc);
        var w = world < 0 || world > 3 ? 0 : world;
        _world = w;
        var hz = _horizon;
        var blink = (System.getTimer() / 250) % 8;

        // Sky
        dc.setColor(COL_BLACK, COL_BLACK);
        dc.clear();
        var bandH = _h * (SKY_BAND_H[w] as Number) / 1000.0;
        dc.setColor(SKY_BAND[w] as Number, SKY_BAND[w] as Number);
        dc.fillRectangle(0, hz - bandH, _w, bandH);
        if (w == 1) {
            // A glow of fires just above the horizon
            dc.setColor(0xAA5500, 0xAA5500);
            dc.fillRectangle(0, hz - _h * 0.025, _w, _h * 0.025);
        } else if (w == 2) {
            // Fog lying on the water
            dc.setColor(COL_FOG, COL_FOG);
            dc.fillRectangle(0, hz - _h * 0.02, _w, _h * 0.02);
        }

        // Stars (graveyard), embers (town), fireflies (swamp)
        var dot = _u * 1.5 < 1.0 ? 1.0 : _u * 1.5;
        for (var i = 0; i < _stars.size(); i++) {
            var rel = MathUtil.wrapDeg(_stars[i][0] - heading);
            if (MathUtil.absF(rel) >= Config.HALF_FOV_DEG + 2.0) {
                continue;
            }
            var sy = _h * _stars[i][1] / 1000.0;
            if (w == 0) {
                dc.setColor(COL_STAR, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(projectX(rel), sy, dot, dot);
            } else if (w == 1) {
                if ((i + blink) % 3 != 0) {
                    dc.setColor(COL_EMBER, Graphics.COLOR_TRANSPARENT);
                    dc.fillRectangle(projectX(rel), hz - bandH + sy * 0.6, dot, dot);
                }
            } else if (w == 2) {
                if ((i + blink) % 4 != 0) {
                    dc.setColor(COL_FIREFLY, Graphics.COLOR_TRANSPARENT);
                    dc.fillCircle(projectX(rel), hz - _h * 0.03 - sy * 0.45, dot * 0.8);
                }
            }
        }

        // Moon: white over the graveyard, red behind the smoke of the town, pale green in the swamp
        if (w <= 2) {
            var mRel = MathUtil.wrapDeg(MOON_BEARING + 60.0 * w - heading);
            if (MathUtil.absF(mRel) < Config.HALF_FOV_DEG + 10.0) {
                var mx = projectX(mRel);
                var my = _h * (w == 1 ? 0.33 : 0.27);
                var mr = _s * (w == 1 ? 0.06 : 0.045);
                dc.setColor(w == 0 ? COL_MOON : (w == 1 ? 0xAA5555 : 0xAAFFAA), Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(mx, my, mr);
                dc.setColor(w == 0 ? 0xAAAA55 : (w == 1 ? 0xAA0000 : 0x55AA55), Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(mx - mr * 0.3, my - mr * 0.2, mr * 0.25);
                dc.fillCircle(mx + mr * 0.35, my + mr * 0.3, mr * 0.18);
            }
        }

        // The lab's fence runs all around, a post every 12 degrees
        if (w == 3) {
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawLine(0, hz - _h * 0.022, _w, hz - _h * 0.022);
            dc.drawLine(0, hz - _h * 0.04, _w, hz - _h * 0.04);
            dc.setPenWidth(_pen(1.5));
            var k0 = Math.floor((heading - Config.HALF_FOV_DEG) / 12.0).toNumber();
            for (var k = k0; k <= k0 + 7; k++) {
                var rel = MathUtil.wrapDeg(k * 12.0 - heading);
                var fx = projectX(rel);
                dc.drawLine(fx, hz, fx, hz - _h * 0.05);
            }
        }

        // Far props on the horizon
        for (var p = 0; p < _props.size(); p++) {
            var rel = MathUtil.wrapDeg(_props[p][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 8.0) {
                _drawProp(dc, projectX(rel), hz, _props[p][1], w, blink);
            }
        }

        // Ground
        dc.setColor(COL_BLACK, COL_BLACK);
        dc.fillRectangle(0, hz, _w, _h - hz);
        dc.setPenWidth(1);
        dc.setColor(HORIZON[w] as Number, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, hz, _w, hz);
        dc.setColor(GROUND_LINE[w] as Number, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, groundY(9.0), _w, groundY(9.0));
        dc.drawLine(0, groundY(4.5), _w, groundY(4.5));
        if (w == 3) {
            dc.drawLine(0, groundY(2.8), _w, groundY(2.8));
        }

        // Ground details: they slide when the player turns
        dc.setPenWidth(_pen(1.5));
        for (var t = 0; t < _tufts.size(); t++) {
            var rel = MathUtil.wrapDeg(_tufts[t][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 3.0) {
                var depth = _tufts[t][1] / 10.0;
                _drawGroundDetail(dc, projectX(rel), groundY(depth), 10.0 * _u * depthK(depth), w);
            }
        }
    }

    // ------------------------------------------------------------------
    // Props
    // ------------------------------------------------------------------

    private function _drawProp(dc as Dc, x as Float, hz as Float, type as Number, world as Number, blink as Number) as Void {
        if (world == 1) {
            _drawTownProp(dc, x, hz, type, blink);
        } else if (world == 2) {
            _drawSwampProp(dc, x, hz, type);
        } else if (world == 3) {
            _drawLabProp(dc, x, hz, type, blink);
        } else {
            _drawGraveyardProp(dc, x, hz, type);
        }
    }

    private function _deadTree(dc as Dc, x as Float, hz as Float, th as Float) as Void {
        dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_pen(2.0));
        dc.drawLine(x, hz, x, hz - th);
        dc.setPenWidth(_pen(1.0));
        dc.drawLine(x, hz - th * 0.6, x - th * 0.32, hz - th * 0.88);
        dc.drawLine(x, hz - th * 0.45, x + th * 0.36, hz - th * 0.72);
        dc.drawLine(x, hz - th * 0.8, x + th * 0.18, hz - th * 1.02);
    }

    private function _drawGraveyardProp(dc as Dc, x as Float, hz as Float, type as Number) as Void {
        if (type == 0) {
            _deadTree(dc, x, hz, _h * 0.085);
        } else if (type == 1) {
            // Grave cross
            var g = _h * 0.03;
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.5));
            dc.drawLine(x, hz, x, hz - g);
            dc.drawLine(x - g * 0.35, hz - g * 0.7, x + g * 0.35, hz - g * 0.7);
        } else {
            // Abandoned house with a lit window
            var hw = _h * 0.04;
            var hh = _h * 0.045;
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - hw, hz - hh, hw * 2.0, hh);
            dc.fillPolygon([[x - hw * 1.2, hz - hh], [x, hz - hh * 1.8], [x + hw * 1.2, hz - hh]] as Array<Point2D>);
            dc.setColor(COL_ORANGE, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - hw * 0.55, hz - hh * 0.7, hw * 0.4, hh * 0.35);
        }
    }

    private function _drawTownProp(dc as Dc, x as Float, hz as Float, type as Number, blink as Number) as Void {
        if (type == 0) {
            // Ruined building: broken top, a few lit windows
            var bw = _h * 0.045;
            var bh = _h * 0.13;
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - bw, hz], [x - bw, hz - bh], [x - bw * 0.4, hz - bh * 0.88], [x - bw * 0.1, hz - bh * 1.04],
                [x + bw * 0.35, hz - bh * 0.8], [x + bw, hz - bh * 0.86], [x + bw, hz]] as Array<Point2D>);
            var win = bw * 0.28;
            for (var r = 0; r < 3; r++) {
                for (var c = 0; c < 2; c++) {
                    var lit = (r * 2 + c + x.toNumber() / 7) % 3 == 0;
                    dc.setColor(lit ? COL_ORANGE : COL_BLACK, Graphics.COLOR_TRANSPARENT);
                    dc.fillRectangle(x - bw * 0.6 + c * bw * 0.75, hz - bh * 0.72 + r * bh * 0.22, win, win * 1.2);
                }
            }
        } else if (type == 1) {
            // Street lamp, still flickering
            var lh = _h * 0.08;
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.5));
            dc.drawLine(x, hz, x, hz - lh);
            dc.drawLine(x, hz - lh, x + lh * 0.25, hz - lh);
            if (blink != 3) {
                dc.setColor(COL_FIREFLY, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x + lh * 0.25, hz - lh * 0.95, lh * 0.07 + 0.5);
            }
        } else {
            // Burnt car with a small fire
            var cw = _h * 0.05;
            var ch = _h * 0.018;
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - cw, hz - ch * 1.6, cw * 2.0, ch);
            dc.fillPolygon([[x - cw * 0.55, hz - ch * 1.6], [x - cw * 0.3, hz - ch * 2.6], [x + cw * 0.4, hz - ch * 2.6],
                [x + cw * 0.65, hz - ch * 1.6]] as Array<Point2D>);
            dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - cw * 0.6, hz - ch * 0.5, ch * 0.55);
            dc.fillCircle(x + cw * 0.6, hz - ch * 0.5, ch * 0.55);
            dc.setColor(blink % 2 == 0 ? COL_ORANGE : COL_RED, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - cw * 0.2, hz - ch * 2.5], [x, hz - ch * (3.6 + (blink % 2) * 0.5)],
                [x + cw * 0.2, hz - ch * 2.5]] as Array<Point2D>);
        }
    }

    private function _drawSwampProp(dc as Dc, x as Float, hz as Float, type as Number) as Void {
        if (type == 0) {
            // Weeping willow
            var th = _h * 0.095;
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(2.5));
            dc.drawLine(x, hz, x, hz - th * 0.7);
            dc.setColor(COL_GRASS, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(x, hz - th * 0.8, th * 0.45, th * 0.25);
            dc.setPenWidth(_pen(1.0));
            for (var k = -2; k <= 2; k++) {
                var lx = x + k * th * 0.18;
                dc.drawLine(lx, hz - th * 0.7, lx + k * th * 0.04, hz - th * (0.25 + 0.05 * (k < 0 ? -k : k)));
            }
        } else if (type == 1) {
            // Reeds with cattails
            var g = _h * 0.04;
            dc.setPenWidth(_pen(1.0));
            for (var k = -1; k <= 1; k++) {
                var tx = x + k * g * 0.3;
                var top = hz - g * (1.0 - 0.15 * (k < 0 ? -k : k));
                dc.setColor(COL_GRASS, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(x, hz, tx, top);
                dc.setColor(0xAA5500, Graphics.COLOR_TRANSPARENT);
                dc.fillEllipse(tx, top + g * 0.12, g * 0.06 + 0.5, g * 0.14 + 0.5);
            }
        } else {
            // Dead tree hung with moss
            var th = _h * 0.09;
            _deadTree(dc, x, hz, th);
            dc.setColor(COL_GRASS, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.0));
            dc.drawLine(x - th * 0.25, hz - th * 0.82, x - th * 0.25, hz - th * 0.55);
            dc.drawLine(x + th * 0.28, hz - th * 0.66, x + th * 0.28, hz - th * 0.4);
            dc.drawLine(x + th * 0.12, hz - th * 0.92, x + th * 0.12, hz - th * 0.7);
        }
    }

    private function _drawLabProp(dc as Dc, x as Float, hz as Float, type as Number, blink as Number) as Void {
        if (type == 0) {
            // Toxic barrels
            var bw = _h * 0.016;
            var bh = _h * 0.03;
            for (var k = -1; k <= 1; k += 2) {
                var bx = x + k * bw * 1.15;
                dc.setColor(COL_TOXIC, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(bx - bw, hz - bh, bw * 2.0, bh);
                dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(bx - bw, hz - bh * 0.62, bw * 2.0, bh * 0.2 + 0.5);
            }
        } else if (type == 1) {
            // Floodlight
            var lh = _h * 0.09;
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.5));
            dc.drawLine(x, hz, x, hz - lh);
            dc.setColor(COL_MOON, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - lh * 0.12, hz - lh * 1.05, lh * 0.24, lh * 0.12);
        } else {
            // The lab: green windows and an alarm beacon on the roof
            var hw = _h * 0.07;
            var hh = _h * 0.06;
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - hw, hz - hh, hw * 2.0, hh);
            dc.fillRectangle(x - hw * 0.35, hz - hh * 1.4, hw * 0.7, hh * 0.4);
            dc.setColor(COL_TOXIC_LIGHT, Graphics.COLOR_TRANSPARENT);
            for (var c = 0; c < 4; c++) {
                dc.fillRectangle(x - hw * 0.82 + c * hw * 0.45, hz - hh * 0.75, hw * 0.25, hh * 0.25);
            }
            var on = blink % 2 == 0;
            dc.setColor(on ? COL_RED : 0x550000, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, hz - hh * 1.5, hh * 0.13 + 0.5);
            if (on) {
                dc.setPenWidth(1);
                dc.drawLine(x - hh * 0.25, hz - hh * 1.5, x - hh * 0.55, hz - hh * 1.6);
                dc.drawLine(x + hh * 0.25, hz - hh * 1.5, x + hh * 0.55, hz - hh * 1.6);
            }
        }
    }

    // ------------------------------------------------------------------
    // Ground details
    // ------------------------------------------------------------------

    private function _drawGroundDetail(dc as Dc, gx as Float, gy as Float, gs as Float, world as Number) as Void {
        if (world == 1) {
            // Crack in the asphalt
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(gx - gs, gy, gx - gs * 0.3, gy - gs * 0.25);
            dc.drawLine(gx - gs * 0.3, gy - gs * 0.25, gx + gs * 0.2, gy + gs * 0.1);
            dc.drawLine(gx + gs * 0.2, gy + gs * 0.1, gx + gs, gy - gs * 0.15);
        } else if (world == 2) {
            // Puddle
            dc.setColor(0x000055, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(gx, gy, gs * 1.4, gs * 0.3 + 0.5);
            dc.setColor(0x0055AA, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(gx - gs * 0.5, gy - gs * 0.05, gx + gs * 0.2, gy - gs * 0.05);
        } else if (world == 3) {
            // Toxic spill
            dc.setColor(COL_TOXIC, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(gx, gy, gs * 0.9, gs * 0.22 + 0.5);
        } else {
            // Grass tuft
            dc.setColor(COL_GRASS, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(gx, gy, gx - gs * 0.5, gy - gs);
            dc.drawLine(gx, gy, gx, gy - gs * 1.2);
            dc.drawLine(gx, gy, gx + gs * 0.5, gy - gs);
        }
    }
}
