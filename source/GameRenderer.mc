import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Draws the game screen: the flavor's world, enemies and weapon (WorldArt), then the HUD and the
// overlays, shared by every flavor. The colours that differ between flavors come from Theme.
class GameRenderer extends WorldArt {
    const COL_RADAR_FOV = 0x005500;
    const STRIP_HALF_DEG = 50.0;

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
        WorldArt.initialize();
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
    // Main entry point
    // ------------------------------------------------------------------

    function draw(dc as Dc, model as GameModel, compass as HeadingProvider) as Void {
        setup(dc);
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var heading = model.heading;
        drawBackground(dc, heading, model.world);
        _drawEnemies(dc, model, heading);
        drawShots(dc, model, heading);
        _drawCrosshair(dc, model);
        drawWeapon(dc, model);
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
    // Enemies
    // ------------------------------------------------------------------

    private function _drawEnemies(dc as Dc, model as GameModel, heading as Float) as Void {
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
    // HUD
    // ------------------------------------------------------------------

    private function _drawCrosshair(dc as Dc, model as GameModel) as Void {
        if (model.state != Config.STATE_PLAYING) {
            return;   // keeps the wave / level messages readable
        }
        var ay = _horizon - _h * 0.03;
        var onTarget = model.findTarget(model.heading) != null;
        var col = onTarget ? Theme.CROSSHAIR_ON_TARGET : Theme.CROSSHAIR;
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

    // Text of the compass strip: plain, or outlined on the bright skies (Theme.STRIP_OUTLINED).
    private function _stripText(dc as Dc, x as Float, y as Float, text as String, color as Number) as Void {
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        if (Theme.STRIP_OUTLINED) {
            drawOutlined(dc, x, y, Graphics.FONT_XTINY, text, color, just);
        } else {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, Graphics.FONT_XTINY, text, just);
        }
    }

    private function _drawCompassStrip(dc as Dc, model as GameModel, heading as Float) as Void {
        var y = _h * 0.115;
        // Narrower on round screens, where the top of the circle leaves less room.
        var halfW = _w * (_round ? 0.27 : 0.36);
        var pxPerDeg = halfW / STRIP_HALF_DEG;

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
                _stripText(dc, x, y, dirLabel, idx == 0 ? COL_RED : COL_WHITE);
            } else {
                dc.setColor(COL_DIM, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(_pen(1.0));
                dc.drawLine(x, y - 3.0 * _u, x, y + 3.0 * _u);
            }
        }

        // Enemies on the strip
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
        _stripText(dc, _cx, _h * 0.205, waveLabel, Theme.WAVE_LABEL);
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
                col = model.hp <= 1 ? Theme.HP_LOW : Theme.HP;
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
            dc.setColor(frac >= 1.0 ? Theme.RELOAD_READY : Theme.RELOAD, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(_cx, _cy, r, Graphics.ARC_COUNTER_CLOCKWISE, 320, end);
        }
    }

    // Mini radar: forward is up, every enemy around the player is a dot.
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
        dc.setColor(COL_RADAR_FOV, Graphics.COLOR_TRANSPARENT);
        var fs = MathUtil.sinDeg(Config.HALF_FOV_DEG) * r;
        var fc = MathUtil.cosDeg(Config.HALF_FOV_DEG) * r;
        dc.drawLine(rx, ry, rx - fs, ry - fc);
        dc.drawLine(rx, ry, rx + fs, ry - fc);
        // Enemies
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

    // Red arrows on the sides for dangerous enemies outside the field of view.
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
        // Blink faster when the enemy is close.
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
        dc.setColor(Theme.DAMAGE, Graphics.COLOR_TRANSPARENT);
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
            drawOutlined(dc, _cx, titleY, titleFont, title, Theme.INTRO_TITLE, just);
            var sub = null as String or Null;
            var subCol = COL_WHITE;
            if (compass.compassLost) {
                sub = _txtNoCompass;
                subCol = COL_ORANGE;
            } else if (model.director.hasBoss()) {
                sub = _txtBoss;
                subCol = Theme.BOSS_WARNING;
            } else if (model.wave == model.startWave) {
                sub = compass.manual ? _txtManualHint : _txtTurnToAim;
            }
            if (sub != null) {
                drawOutlined(dc, _cx, subY, subFont, sub, subCol, just);
            }
        } else if (state == Config.STATE_WAVE_CLEAR) {
            var title = model.isCampaign() ? _txtLevelCleared : _txtWaveCleared;
            drawOutlined(dc, _cx, titleY, Graphics.FONT_SMALL, title, Theme.CLEAR_TITLE, just);
            drawOutlined(dc, _cx, subY, Graphics.FONT_SMALL, "+" + model.lastBonus.toString(), COL_YELLOW, just);
        } else if (state == Config.STATE_GAME_OVER) {
            drawOutlined(dc, _cx, _h * 0.38, TextFit.font(dc, _txtGameOver, Graphics.FONT_LARGE, _w * 0.9),
                _txtGameOver, Theme.GAME_OVER, just);
        } else if (state == Config.STATE_VICTORY) {
            drawOutlined(dc, _cx, _h * 0.38, TextFit.font(dc, _txtVictory, Graphics.FONT_LARGE, _w * 0.9),
                _txtVictory, Theme.VICTORY, just);
        }
    }
}
