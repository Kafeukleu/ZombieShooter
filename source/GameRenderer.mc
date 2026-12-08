import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Draws the game with Dc primitives only (no bitmaps), so it adapts to every screen size.
// Colours are taken from the 64-colour MIP palette so they look the same on MIP and AMOLED screens.
class GameRenderer {
    const COL_BLACK = 0x000000;
    const COL_SKY_LOW = 0x000055;
    const COL_FOG = 0x555555;
    const COL_GRASS = 0x005500;
    const COL_MOON = 0xFFFFAA;
    const COL_STAR = 0xAAAAAA;
    const COL_PROP = 0x555555;
    const COL_WHITE = 0xFFFFFF;
    const COL_DIM = 0x555555;
    const COL_LIGHT = 0xAAAAAA;
    const COL_RED = 0xFF0000;
    const COL_ORANGE = 0xFFAA00;
    const COL_YELLOW = 0xFFFF00;
    const COL_GREEN = 0x00FF00;
    const COL_WOOD = 0xAA5500;
    const COL_METAL = 0x555555;

    const MOON_BEARING = 120.0;
    const STRIP_HALF_DEG = 50.0;

    private var _w as Number = 0;
    private var _h as Number = 0;
    private var _cx as Float = 0.0;
    private var _cy as Float = 0.0;
    private var _s as Number = 0;          // min(width, height)
    private var _u as Float = 1.0;        // layout unit: 1 px on a 240 px screen
    private var _horizon as Float = 0.0;
    private var _pxPerDeg as Float = 1.0;
    private var _round as Boolean = true;

    // [bearing, type] type: 0 dead tree, 1 grave, 2 house
    private var _props as Array<Array<Number>>;
    // [bearing, y in per mille of the height]
    private var _stars as Array<Array<Number>>;
    // [bearing, depth x 10]
    private var _tufts as Array<Array<Number>>;

    private var _dirs as Array<String>;
    private var _txtWave as String;
    private var _txtLevel as String;
    private var _txtWaveCleared as String;
    private var _txtLevelCleared as String;
    private var _txtBoss as String;
    private var _txtNoCompass as String;
    private var _txtManualHint as String;
    private var _txtTurnToAim as String;
    private var _txtGameOver as String;
    private var _txtVictory as String;

    function initialize() {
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

        _dirs = _split(_str(Rez.Strings.Directions));
        _txtWave = _str(Rez.Strings.WaveUpper);
        _txtLevel = _str(Rez.Strings.LevelUpper);
        _txtWaveCleared = _str(Rez.Strings.WaveCleared);
        _txtLevelCleared = _str(Rez.Strings.LevelCleared);
        _txtBoss = _str(Rez.Strings.BossIncoming);
        _txtNoCompass = _str(Rez.Strings.NoCompass);
        _txtManualHint = _str(_hasUpDownButtons() ? Rez.Strings.ManualHint : Rez.Strings.ManualHintTouch);
        _txtTurnToAim = _str(Rez.Strings.TurnToAim);
        _txtGameOver = _str(Rez.Strings.GameOver);
        _txtVictory = _str(Rez.Strings.Victory);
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
    // Main entry point
    // ------------------------------------------------------------------

    function draw(dc as Dc, model as GameModel, compass as HeadingProvider) as Void {
        setup(dc);
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var heading = model.heading;
        drawBackground(dc, heading);
        _drawZombies(dc, model, heading);
        _drawBolts(dc, model, heading);
        _drawCrosshair(dc, model);
        _drawCrossbow(dc, model);
        _drawCompassStrip(dc, model, heading);
        _drawHpArc(dc, model);
        _drawReloadArc(dc, model);
        _drawRadar(dc, model, heading);
        _drawScore(dc, model);
        _drawThreatArrows(dc, model, heading);
        _drawDamage(dc, model);
        _drawOverlay(dc, model, compass);
    }

    // ------------------------------------------------------------------
    // World
    // ------------------------------------------------------------------

    function drawBackground(dc as Dc, heading as Float) as Void {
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

    private function _drawZombies(dc as Dc, model as GameModel, heading as Float) as Void {
        var list = _sortedFarToNear(model.zombies);
        for (var i = 0; i < list.size(); i++) {
            var z = list[i];
            if (z.state == ZState.DEAD) {
                continue;
            }
            var rel = MathUtil.wrapDeg(z.bearing - heading);
            var h = bodyHeight(z.dist, ZombieKind.scale(z.kind));
            var x = projectX(rel);
            var halfW = h * 0.4;
            if (x + halfW < 0.0 || x - halfW > _w) {
                continue;
            }
            drawZombieFigure(dc, x, groundY(z.dist), h, z);
        }
    }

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

    private function _sortedFarToNear(src as Array<Zombie>) as Array<Zombie> {
        var out = [] as Array<Zombie>;
        for (var i = 0; i < src.size(); i++) {
            var z = src[i];
            var j = out.size();
            out.add(z);
            while (j > 0 && out[j - 1].dist < z.dist) {
                out[j] = out[j - 1];
                j -= 1;
            }
            out[j] = z;
        }
        return out;
    }

    // ------------------------------------------------------------------
    // Weapon
    // ------------------------------------------------------------------

    private function _boltTipY() as Float {
        return _h * 0.86 - 36.0 * _u;
    }

    private function _drawBolts(dc as Dc, model as GameModel, heading as Float) as Void {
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

    private function _drawCrosshair(dc as Dc, model as GameModel) as Void {
        if (model.state != Config.STATE_PLAYING) {
            return;   // keeps the wave / level messages readable
        }
        var ay = _horizon - _h * 0.03;
        var onTarget = model.findTarget(model.heading) != null;
        var col = onTarget ? COL_RED : COL_WHITE;
        var g = 4.0 * _u;
        var l = 7.0 * _u;
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_pen(2.0));
        dc.drawLine(_cx - g - l, ay, _cx - g, ay);
        dc.drawLine(_cx + g, ay, _cx + g + l, ay);
        dc.drawLine(_cx, ay - g - l, _cx, ay - g);
        dc.drawLine(_cx, ay + g, _cx, ay + g + l);
        dc.fillCircle(_cx, ay, _u < 1.0 ? 1.0 : _u);
    }

    private function _drawCrossbow(dc as Dc, model as GameModel) as Void {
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

    // ------------------------------------------------------------------
    // HUD
    // ------------------------------------------------------------------

    private function _drawCompassStrip(dc as Dc, model as GameModel, heading as Float) as Void {
        var y = _h * 0.115;
        // Narrower on round screens, where the top of the circle leaves less room.
        var halfW = _w * (_round ? 0.27 : 0.36);
        var pxPerDeg = halfW / STRIP_HALF_DEG;
        var font = Graphics.FONT_XTINY;
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        var k0 = Math.floor((heading - STRIP_HALF_DEG) / 15.0).toNumber();
        for (var k = k0; k <= k0 + 8; k++) {
            var deg = k * 15;
            var rel = deg - heading;
            if (rel < -STRIP_HALF_DEG || rel > STRIP_HALF_DEG) {
                continue;
            }
            var x = _cx + rel * pxPerDeg;
            if (((k % 3) + 3) % 3 == 0) {
                var idx = (MathUtil.norm360(deg).toNumber() / 45) % 8;
                var dirLabel = idx < _dirs.size() ? _dirs[idx] : "";
                dc.setColor(idx == 0 ? COL_RED : COL_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawText(x, y, font, dirLabel, just);
            } else {
                dc.setColor(COL_DIM, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(_pen(1.0));
                dc.drawLine(x, y - 3.0 * _u, x, y + 3.0 * _u);
            }
        }

        // Zombies on the strip
        var zy = y + 9.0 * _u;
        var zombies = model.zombies;
        for (var i = 0; i < zombies.size(); i++) {
            var z = zombies[i];
            if (!z.isActive()) {
                continue;
            }
            var rel = MathUtil.wrapDeg(z.bearing - heading);
            if (MathUtil.absF(rel) <= STRIP_HALF_DEG) {
                dc.setColor(z.dist < Config.DANGER_DIST ? COL_RED : COL_ORANGE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(_cx + rel * pxPerDeg, zy, 1.5 * _u);
            }
        }

        // Center pointer
        dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
        var py = y - 9.0 * _u;
        dc.fillPolygon([[_cx, py + 4.0 * _u], [_cx - 3.5 * _u, py - 2.0 * _u], [_cx + 3.5 * _u, py - 2.0 * _u]] as Array<Point2D>);

        // Wave / level label
        var waveLabel = (model.isCampaign() ? _txtLevel : _txtWave) + " " + model.wave.toString();
        dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _h * 0.205, font, waveLabel, just);
    }

    private function _arcRadius() as Float {
        return _s / 2.0 - _arcPen() / 2.0 - 2.0 * _u;
    }

    private function _arcPen() as Number {
        var p = (_s * 0.03).toNumber();
        return p < 3 ? 3 : p;
    }

    // Health: segments on the left edge, filling from the bottom.
    private function _drawHpArc(dc as Dc, model as GameModel) as Void {
        var r = _arcRadius();
        var n = model.maxHp;
        var span = 80.0;
        var seg = span / n;
        dc.setPenWidth(_arcPen());
        for (var i = 0; i < n; i++) {
            var start = 220.0 - i * seg - 1.5;
            var end = 220.0 - (i + 1) * seg + 1.5;
            var col = COL_DIM;
            if (i < model.hp) {
                col = model.hp <= 1 ? COL_ORANGE : COL_RED;
            }
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(_cx, _cy, r, Graphics.ARC_CLOCKWISE, start, end);
        }
    }

    // Reload gauge on the right edge.
    private function _drawReloadArc(dc as Dc, model as GameModel) as Void {
        var r = _arcRadius();
        var frac = model.reloadFraction();
        dc.setPenWidth(_arcPen());
        dc.setColor(COL_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(_cx, _cy, r, Graphics.ARC_COUNTER_CLOCKWISE, 320, 40);
        if (frac > 0.02) {
            var end = MathUtil.norm360(320.0 + 80.0 * frac);
            dc.setColor(frac >= 1.0 ? COL_GREEN : COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(_cx, _cy, r, Graphics.ARC_COUNTER_CLOCKWISE, 320, end);
        }
    }

    // Mini radar: forward is up, every zombie around the player is a dot.
    private function _drawRadar(dc as Dc, model as GameModel, heading as Float) as Void {
        var rx = _w * 0.29;
        var ry = _h * 0.775;
        var r = _s * 0.10;
        dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(rx, ry, r);
        dc.setPenWidth(1);
        dc.setColor(COL_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(rx, ry, r);
        dc.drawCircle(rx, ry, r * Config.DANGER_DIST / (Config.SPAWN_DIST + Config.SPAWN_DIST_JITTER));
        // Field of view
        dc.setColor(COL_GRASS, Graphics.COLOR_TRANSPARENT);
        var fs = MathUtil.sinDeg(Config.HALF_FOV_DEG) * r;
        var fc = MathUtil.cosDeg(Config.HALF_FOV_DEG) * r;
        dc.drawLine(rx, ry, rx - fs, ry - fc);
        dc.drawLine(rx, ry, rx + fs, ry - fc);
        // Zombies
        var maxDist = Config.SPAWN_DIST + Config.SPAWN_DIST_JITTER;
        var zombies = model.zombies;
        for (var i = 0; i < zombies.size(); i++) {
            var z = zombies[i];
            if (!z.isActive()) {
                continue;
            }
            var rel = MathUtil.wrapDeg(z.bearing - heading);
            var rr = r * MathUtil.clampF(z.dist / maxDist, 0.0, 1.0);
            var dot = (z.kind == ZombieKind.BOSS || z.kind == ZombieKind.BRUTE) ? 2.5 * _u : 1.8 * _u;
            dc.setColor(z.dist < Config.DANGER_DIST ? COL_RED : COL_ORANGE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(rx + MathUtil.sinDeg(rel) * rr, ry - MathUtil.cosDeg(rel) * rr, dot < 1.5 ? 1.5 : dot);
        }
        // Player
        dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(rx, ry, 1.5 * _u < 1.0 ? 1.0 : 1.5 * _u);
    }

    private function _drawScore(dc as Dc, model as GameModel) as Void {
        var x = _w * 0.71;
        var y = _h * 0.765;
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        drawOutlined(dc, x, y, Graphics.FONT_TINY, model.score.toString(), COL_WHITE, just);
        var mul = model.comboMultiplier();
        if (mul > 1) {
            drawOutlined(dc, x, y + dc.getFontHeight(Graphics.FONT_TINY) * 0.8, Graphics.FONT_XTINY,
                "x" + mul.toString(), COL_YELLOW, just);
        }
    }

    // Red arrows on the sides for dangerous zombies outside the field of view.
    private function _drawThreatArrows(dc as Dc, model as GameModel, heading as Float) as Void {
        var leftDist = 1000.0;
        var rightDist = 1000.0;
        var zombies = model.zombies;
        for (var i = 0; i < zombies.size(); i++) {
            var z = zombies[i];
            if (!z.isActive() || z.dist > Config.DANGER_DIST) {
                continue;
            }
            var rel = MathUtil.wrapDeg(z.bearing - heading);
            if (MathUtil.absF(rel) <= Config.HALF_FOV_DEG) {
                continue;
            }
            if (rel < 0.0) {
                leftDist = z.dist < leftDist ? z.dist : leftDist;
            } else {
                rightDist = z.dist < rightDist ? z.dist : rightDist;
            }
        }
        var y = _horizon - _h * 0.03;
        if (leftDist < 1000.0) {
            _drawArrow(dc, _w * 0.13, y, -1.0, leftDist, model.time);
        }
        if (rightDist < 1000.0) {
            _drawArrow(dc, _w * 0.87, y, 1.0, rightDist, model.time);
        }
    }

    private function _drawArrow(dc as Dc, x as Float, y as Float, dir as Float, dist as Float, time as Float) as Void {
        // Blink faster when the zombie is close.
        var rate = dist <= Config.ATTACK_DIST + 0.1 ? 8.0 : 4.0;
        if (((time * rate).toNumber() % 2) == 1) {
            return;
        }
        var size = (dist <= Config.ATTACK_DIST + 0.1 ? 13.0 : 9.0) * _u;
        dc.setColor(COL_RED, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x + dir * size, y], [x - dir * size * 0.3, y - size], [x - dir * size * 0.3, y + size]] as Array<Point2D>);
    }

    private function _drawDamage(dc as Dc, model as GameModel) as Void {
        if (model.damageFlash <= 0.0) {
            return;
        }
        var k = model.damageFlash / Config.DAMAGE_FLASH_TIME;
        var pen = _pen(4.0 + 12.0 * k);
        dc.setColor(COL_RED, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(pen);
        if (_round) {
            dc.drawCircle(_cx, _cy, _s / 2.0 - pen / 2.0);
        } else {
            dc.drawRectangle(pen / 2, pen / 2, _w - pen, _h - pen);
        }
    }

    // ------------------------------------------------------------------
    // Overlays (wave intro, wave cleared, game over, victory)
    // ------------------------------------------------------------------

    private function _drawOverlay(dc as Dc, model as GameModel, compass as HeadingProvider) as Void {
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var titleY = _h * 0.34;
        var titleFont = Graphics.FONT_MEDIUM;
        var subFont = Graphics.FONT_XTINY;
        var subY = titleY + dc.getFontHeight(titleFont) * 0.5 + dc.getFontHeight(subFont) * 0.6;
        var state = model.state;

        if (state == Config.STATE_WAVE_INTRO) {
            var title = (model.isCampaign() ? _txtLevel : _txtWave) + " " + model.wave.toString();
            drawOutlined(dc, _cx, titleY, titleFont, title, COL_YELLOW, just);
            var sub = null as String or Null;
            var subCol = COL_WHITE;
            if (compass.compassLost) {
                sub = _txtNoCompass;
                subCol = COL_ORANGE;
            } else if (model.director.hasBoss()) {
                sub = _txtBoss;
                subCol = COL_RED;
            } else if (model.wave == model.startWave) {
                sub = compass.manual ? _txtManualHint : _txtTurnToAim;
            }
            if (sub != null) {
                drawOutlined(dc, _cx, subY, subFont, sub, subCol, just);
            }
        } else if (state == Config.STATE_WAVE_CLEAR) {
            var title = model.isCampaign() ? _txtLevelCleared : _txtWaveCleared;
            drawOutlined(dc, _cx, titleY, Graphics.FONT_SMALL, title, COL_GREEN, just);
            drawOutlined(dc, _cx, subY, Graphics.FONT_SMALL, "+" + model.lastBonus.toString(), COL_YELLOW, just);
        } else if (state == Config.STATE_GAME_OVER) {
            drawOutlined(dc, _cx, _h * 0.38, Graphics.FONT_LARGE, _txtGameOver, COL_RED, just);
        } else if (state == Config.STATE_VICTORY) {
            drawOutlined(dc, _cx, _h * 0.38, Graphics.FONT_LARGE, _txtVictory, COL_GREEN, just);
        }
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
    private function _pen(units as Float) as Number {
        return _penPx(units * _u);
    }

    private function _penPx(px as Float) as Number {
        var p = px.toNumber();
        return p < 1 ? 1 : p;
    }

    // False on touch watches without UP / DOWN buttons (Venu, vivoactive): they turn by dragging.
    private function _hasUpDownButtons() as Boolean {
        var ds = System.getDeviceSettings();
        if (ds has :inputButtons) {
            return (ds.inputButtons & (System.BUTTON_INPUT_UP | System.BUTTON_INPUT_DOWN)) != 0;
        }
        return !ds.isTouchScreen;
    }

    private function _str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    // Splits a string on single spaces.
    private function _split(s as String) as Array<String> {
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
