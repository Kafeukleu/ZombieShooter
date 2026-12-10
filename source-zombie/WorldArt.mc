import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Zombie Shooter FPS art: the night graveyard, the zombies, the crossbow and its bolts.
// Drawn with Dc primitives only (no bitmaps), so it adapts to every screen size.
class WorldArt extends RenderBase {
    const COL_SKY_LOW = 0x000055;
    const COL_FOG = 0x555555;
    const COL_GRASS = 0x005500;
    const COL_MOON = 0xFFFFAA;
    const COL_STAR = 0xAAAAAA;
    const COL_PROP = 0x555555;
    const COL_WOOD = 0xAA5500;
    const COL_METAL = 0x555555;

    const MOON_BEARING = 120.0;

    // [bearing, type] type: 0 dead tree, 1 grave, 2 house
    private var _props as Array<Array<Number>>;
    // [bearing, y in per mille of the height]
    private var _stars as Array<Array<Number>>;
    // [bearing, depth x 10]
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

    // ------------------------------------------------------------------
    // World
    // ------------------------------------------------------------------

    function drawBackground(dc as Dc, heading as Float, world as Number) as Void {
        setup(dc);
        var hz = _horizon;

        // Night sky
        dc.setColor(COL_BLACK, COL_BLACK);
        dc.clear();
        dc.setColor(COL_SKY_LOW, COL_SKY_LOW);
        dc.fillRectangle(0, hz - _h * 0.22, _w, _h * 0.22);

        // Stars
        dc.setColor(COL_STAR, Graphics.COLOR_TRANSPARENT);
        var starSize = _u * 1.5 < 1.0 ? 1.0 : _u * 1.5;
        for (var i = 0; i < _stars.size(); i++) {
            var rel = MathUtil.wrapDeg(_stars[i][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 2.0) {
                dc.fillRectangle(projectX(rel), _h * _stars[i][1] / 1000.0, starSize, starSize);
            }
        }

        // Moon
        var mRel = MathUtil.wrapDeg(MOON_BEARING - heading);
        if (MathUtil.absF(mRel) < Config.HALF_FOV_DEG + 10.0) {
            var mx = projectX(mRel);
            var my = _h * 0.27;
            var mr = _s * 0.045;
            dc.setColor(COL_MOON, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(mx, my, mr);
            dc.setColor(0xAAAA55, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(mx - mr * 0.3, my - mr * 0.2, mr * 0.25);
            dc.fillCircle(mx + mr * 0.35, my + mr * 0.3, mr * 0.18);
        }

        // Far props on the horizon
        for (var p = 0; p < _props.size(); p++) {
            var rel = MathUtil.wrapDeg(_props[p][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 6.0) {
                _drawProp(dc, projectX(rel), hz, _props[p][1]);
            }
        }

        // Ground
        dc.setColor(COL_BLACK, COL_BLACK);
        dc.fillRectangle(0, hz, _w, _h - hz);
        dc.setPenWidth(1);
        dc.setColor(COL_FOG, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, hz, _w, hz);
        dc.setColor(COL_GRASS, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, groundY(9.0), _w, groundY(9.0));
        dc.drawLine(0, groundY(4.5), _w, groundY(4.5));

        // Grass tufts: they slide when the player turns
        dc.setPenWidth(_pen(1.5));
        for (var t = 0; t < _tufts.size(); t++) {
            var rel = MathUtil.wrapDeg(_tufts[t][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 3.0) {
                var depth = _tufts[t][1] / 10.0;
                var gx = projectX(rel);
                var gy = groundY(depth);
                var gs = 10.0 * _u * depthK(depth);
                dc.drawLine(gx, gy, gx - gs * 0.5, gy - gs);
                dc.drawLine(gx, gy, gx, gy - gs * 1.2);
                dc.drawLine(gx, gy, gx + gs * 0.5, gy - gs);
            }
        }
    }

    private function _drawProp(dc as Dc, x as Float, hz as Float, type as Number) as Void {
        if (type == 0) {
            // Dead tree
            var th = _h * 0.085;
            dc.setColor(COL_PROP, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(2.0));
            dc.drawLine(x, hz, x, hz - th);
            dc.setPenWidth(_pen(1.0));
            dc.drawLine(x, hz - th * 0.6, x - th * 0.32, hz - th * 0.88);
            dc.drawLine(x, hz - th * 0.45, x + th * 0.36, hz - th * 0.72);
            dc.drawLine(x, hz - th * 0.8, x + th * 0.18, hz - th * 1.02);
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

    // ------------------------------------------------------------------
    // Zombies
    // ------------------------------------------------------------------

    // Draws one zombie standing on (x, feetY), facing the player, h pixels tall.
    // (Older watches accept at most 9 arguments per method, hence the Zombie parameter.)
    function drawZombieFigure(dc as Dc, x as Float, feetY as Float, h as Float, z as Zombie) as Void {
        var kind = z.kind;
        var phase = z.animPhase;
        var flash = z.hitFlash > 0.0;
        var attacking = z.state == ZState.ATTACK;
        var hp = z.hp;
        var maxHp = z.maxHp;
        var dyingP = 0.0;
        if (z.state == ZState.DYING) {
            dyingP = MathUtil.clampF(z.stateTime / Config.DEATH_TIME, 0.0, 1.0);
        }
        var skin = 0x55AA55;
        var cloth = 0x0055AA;
        var widthMul = 0.42;
        if (kind == ZombieKind.RUNNER) {
            skin = 0xAAFF55;
            cloth = 0xAA5500;
            widthMul = 0.36;
        } else if (kind == ZombieKind.BRUTE) {
            skin = 0x55AA55;
            cloth = 0x5500AA;
            widthMul = 0.55;
        } else if (kind == ZombieKind.BOSS) {
            skin = 0xAA5555;
            cloth = 0xAA0000;
            widthMul = 0.58;
        }
        if (flash) {
            skin = COL_WHITE;
            cloth = COL_WHITE;
        }
        var w = h * widthMul;

        // Dying zombies sink into the ground: clip everything below the feet.
        var clipped = false;
        var fy = feetY;
        if (dyingP > 0.0) {
            dc.setClip(0, 0, _w, feetY.toNumber());
            clipped = true;
            fy = feetY + h * dyingP;
            if (!flash) {
                skin = 0x550000;
                cloth = 0x550000;
            }
        }

        var top = fy - h;
        if (attacking) {
            x = x + MathUtil.sinDeg(phase * 57.0) * w * 0.08;
        }

        if (h < 14.0) {
            // Far away: simple silhouette
            dc.setColor(cloth, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - w * 0.35, top + h * 0.22, w * 0.7, h * 0.78);
            dc.setColor(skin, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, top + h * 0.12, h * 0.12 < 1.0 ? 1.0 : h * 0.12);
        } else {
            var headR = h * 0.10;
            var headCy = top + headR;
            var neckY = top + headR * 2.0;
            var hipY = fy - h * 0.42;
            var swing = MathUtil.sinDeg(phase * 57.0) * w * 0.18;

            // Legs
            dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);
            if (flash) {
                dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            }
            dc.setPenWidth(_penPx(w * 0.2));
            dc.drawLine(x - w * 0.18, hipY, x - w * 0.18 + swing, fy);
            dc.drawLine(x + w * 0.18, hipY, x + w * 0.18 - swing, fy);

            // Torso
            dc.setColor(cloth, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - w * 0.36, neckY, w * 0.72, hipY - neckY + h * 0.03);

            // Arms reaching towards the player
            var armLift = attacking ? -h * 0.06 + MathUtil.sinDeg(phase * 90.0) * h * 0.05 : 0.0;
            var shoulderY = neckY + h * 0.04;
            var handY = shoulderY + h * 0.10 + armLift + swing * 0.2;
            dc.setColor(skin, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(w * 0.16));
            dc.drawLine(x - w * 0.34, shoulderY, x - w * 0.56, handY);
            dc.drawLine(x + w * 0.34, shoulderY, x + w * 0.56, handY - swing * 0.3);
            dc.fillCircle(x - w * 0.56, handY, w * 0.1);
            dc.fillCircle(x + w * 0.56, handY - swing * 0.3, w * 0.1);

            // Head
            var tilt = MathUtil.sinDeg(phase * 30.0) * headR * 0.25;
            dc.fillCircle(x + tilt, headCy, headR);
            if (kind == ZombieKind.BOSS) {
                dc.fillPolygon([[x + tilt - headR * 0.8, headCy - headR * 0.5], [x + tilt - headR * 1.1, headCy - headR * 1.6],
                    [x + tilt - headR * 0.3, headCy - headR * 0.9]] as Array<Point2D>);
                dc.fillPolygon([[x + tilt + headR * 0.8, headCy - headR * 0.5], [x + tilt + headR * 1.1, headCy - headR * 1.6],
                    [x + tilt + headR * 0.3, headCy - headR * 0.9]] as Array<Point2D>);
            }

            // Eyes and mouth
            if (!flash) {
                var eyeR = headR * 0.2 < 1.0 ? 1.0 : headR * 0.2;
                dc.setColor(COL_RED, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x + tilt - headR * 0.4, headCy - headR * 0.1, eyeR);
                dc.fillCircle(x + tilt + headR * 0.4, headCy - headR * 0.1, eyeR);
                dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
                var mouthH = attacking ? headR * 0.35 : headR * 0.15;
                dc.fillRectangle(x + tilt - headR * 0.4, headCy + headR * 0.4, headR * 0.8, mouthH < 1.0 ? 1.0 : mouthH);
            }

            // Health pips for tough zombies
            if (maxHp > 1 && dyingP == 0.0) {
                // Bar above the head, kept small and below the compass strip for close zombies.
                var barW = MathUtil.clampF(w * 0.9, 6.0 * _u, 36.0 * _u);
                var pipW = barW / maxHp;
                var pipH = MathUtil.clampF(h * 0.025, 2.0, 4.0 * _u);
                var px = x - barW / 2.0;
                var py = top - pipH * 2.5;
                if (py < _h * 0.25) {
                    py = _h * 0.25;
                }
                for (var i = 0; i < maxHp; i++) {
                    dc.setColor(i < hp ? COL_RED : COL_DIM, Graphics.COLOR_TRANSPARENT);
                    dc.fillRectangle(px + i * pipW, py, pipW * 0.8, pipH);
                }
            }
        }

        if (clipped) {
            dc.clearClip();
        }
    }

    // ------------------------------------------------------------------
    // Weapon
    // ------------------------------------------------------------------

    private function _boltTipY() as Float {
        return _h * 0.86 - 36.0 * _u;
    }

    // Crossbow bolts in flight.
    function drawShots(dc as Dc, model as GameModel, heading as Float) as Void {
        var bolts = model.bolts;
        if (bolts.size() == 0) {
            return;
        }
        var sx = _cx;
        var sy = _boltTipY();
        dc.setColor(COL_MOON, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < bolts.size(); i++) {
            var b = bolts[i];
            var rel = MathUtil.wrapDeg(b.bearing - heading);
            var tx = projectX(rel);
            var ty = groundY(b.targetDist) - bodyHeight(b.targetDist, 1.0) * 0.55;
            var p = b.progress();
            var px = MathUtil.lerp(sx, tx, p);
            var py = MathUtil.lerp(sy, ty, p);
            var dx = tx - sx;
            var dy = ty - sy;
            var len = Math.sqrt(dx * dx + dy * dy).toFloat();
            if (len < 1.0) {
                continue;
            }
            var l = MathUtil.lerp(26.0, 4.0, p) * _u;
            dc.setPenWidth(_pen(2.0 - p));
            dc.drawLine(px, py, px - dx / len * l, py - dy / len * l);
        }
    }

    // The crossbow at the bottom of the screen.
    function drawWeapon(dc as Dc, model as GameModel) as Void {
        var u = _u;
        var y0 = _h * 0.86;
        if (model.time - model.lastShotTime < 0.12) {
            y0 += 4.0 * u;   // recoil
        }
        var frac = model.reloadFraction();

        // Stock
        dc.setColor(COL_WOOD, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[_cx - 11.0 * u, _h + 2.0], [_cx + 11.0 * u, _h + 2.0], [_cx + 6.0 * u, y0 - 20.0 * u],
            [_cx - 6.0 * u, y0 - 20.0 * u]] as Array<Point2D>);
        dc.setColor(0x550000, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(_cx - 1.5 * u, y0 - 20.0 * u, 3.0 * u, 22.0 * u);

        // Limbs (the bow), a shallow V at the front of the stock
        var tipX = 40.0 * u;
        var tipY = y0 - 6.0 * u;
        var midY = y0 - 18.0 * u;
        dc.setColor(COL_METAL, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_pen(4.0));
        dc.drawLine(_cx - tipX, tipY, _cx, midY);
        dc.drawLine(_cx, midY, _cx + tipX, tipY);

        // String: pulled back when loaded, straight just after a shot
        var nockY = MathUtil.lerp(tipY, y0 + 6.0 * u, frac);
        dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_pen(1.0));
        dc.drawLine(_cx - tipX, tipY, _cx, nockY);
        dc.drawLine(_cx, nockY, _cx + tipX, tipY);

        // Loaded bolt slides in during the end of the reload
        if (frac > 0.5) {
            var slide = (1.0 - (frac - 0.5) * 2.0) * 18.0 * u;
            var bTop = y0 - 30.0 * u + slide;
            var bBottom = nockY + slide;
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(2.0));
            dc.drawLine(_cx, bBottom, _cx, bTop);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[_cx, bTop - 6.0 * u], [_cx - 3.0 * u, bTop + 1.0], [_cx + 3.0 * u, bTop + 1.0]] as Array<Point2D>);
            dc.setColor(COL_RED, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.0));
            dc.drawLine(_cx, bBottom - 2.0 * u, _cx - 3.0 * u, bBottom + 2.0 * u);
            dc.drawLine(_cx, bBottom - 2.0 * u, _cx + 3.0 * u, bBottom + 2.0 * u);
        }
    }
}
