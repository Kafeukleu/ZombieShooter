import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Lick Attack! art: the animals, the gift boxes and powers, the heart wand and its hearts. The worlds
// behind them are drawn by Scenery. Same methods as the zombie WorldArt
// (../../source-zombie/WorldArt.mc), drawn with Dc primitives only.
// The enemy kinds (ZombieKind) are: WALKER the kitten, RUNNER the puppy, BRUTE the bear cub, CRAWLER the
// crab, SPITTER the penguin (it throws snowballs), BLOATER the fluffy sheep, and BOSS the big cat of each
// world: the Big Tomcat, the King Crab, the Yeti Cat and the Cat King.
class WorldArt extends Scenery {
    const COL_NAVY = 0x000055;
    const COL_CRAB = 0xFF5500;
    const COL_SNOW_SHADE = 0x55AAFF;

    private var _fur as Number = 0;
    private var _light as Number = 0;

    function initialize() {
        Scenery.initialize();
    }

    // ------------------------------------------------------------------
    // Animals
    // ------------------------------------------------------------------

    // Draws one animal standing on (x, feetY), facing the player, h pixels tall. Kept under the name of
    // the zombie art, which the shared code calls.
    // (Older watches accept at most 9 arguments per method, hence the Zombie parameter.)
    function drawZombieFigure(dc as Dc, x as Float, feetY as Float, h as Float, z as Zombie) as Void {
        var kind = z.kind;
        var dyingP = 0.0;
        if (z.state == ZState.DYING) {
            dyingP = MathUtil.clampF(z.stateTime / Config.DEATH_TIME, 0.0, 1.0);
        }
        if (z.burst && dyingP > 0.0) {
            _drawPoof(dc, x, feetY, h, dyingP);
            return;
        }
        var fullH = h;
        if (dyingP > 0.0) {
            h = h * (1.0 - 0.6 * dyingP);     // won over: shrinks away under a rising heart
        }
        var crab = kind == ZombieKind.CRAWLER || (kind == ZombieKind.BOSS && _world == 1);
        _setColours(kind, z.hitFlash > 0.0);

        var step = _frozen ? 0.0 : MathUtil.sinDeg(z.animPhase * 57.0);
        var bw = h * _bodyMul(kind, crab);
        var bh = h * 0.23;
        var hr = h * 0.24;

        // Shadow on the ground; the puppy hops above it, the others bob.
        dc.setColor(SHADOW[_world] as Number, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, feetY, bw * 1.15 + 1.0, h * 0.035 + 1.0);
        var fy = feetY - MathUtil.absF(step) * h * (kind == ZombieKind.RUNNER ? 0.08 : 0.02);
        var top = fy - h;

        if (h < 14.0) {
            // Far away: simple silhouette
            dc.setColor(_fur, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(x, fy - bh, bw + 1.0, bh + 1.0);
            if (!crab) {
                dc.fillCircle(x, top + h * 0.32, hr < 1.0 ? 1.0 : hr);
                dc.fillCircle(x - hr * 0.7, top + h * 0.32 - hr * 0.75, hr * 0.35 < 1.0 ? 1.0 : hr * 0.35);
                dc.fillCircle(x + hr * 0.7, top + h * 0.32 - hr * 0.75, hr * 0.35 < 1.0 ? 1.0 : hr * 0.35);
            }
        } else if (crab) {
            _drawCrab(dc, x, fy, h, z);
        } else if (kind == ZombieKind.SPITTER) {
            _drawPenguin(dc, x, fy, h, z);
        } else if (kind == ZombieKind.BLOATER) {
            _drawSheep(dc, x, fy, h, z);
        } else {
            _drawAnimal(dc, x, fy, h, z, dyingP);
        }

        // Love meter for tough animals: a heart fills for each heart they took. Above the head, or on the
        // chest when the animal is so close that its head reaches the compass strip.
        if (z.maxHp > 1 && dyingP == 0.0 && h >= 14.0) {
            var n = z.maxHp;
            var barW = MathUtil.clampF(bw * 2.0, 10.0 * _u, 48.0 * _u);
            var pip = barW / n;
            var py = top - pip * 0.7;
            if (py < _h * 0.25) {
                py = top + h * 0.62;
            }
            var loved = n - z.hp;
            for (var i = 0; i < n; i++) {
                dc.setColor(i < loved ? COL_HOT_PINK : COL_LIGHT, Graphics.COLOR_TRANSPARENT);
                _fillHeart(dc, x - barW / 2.0 + pip * (i + 0.5), py, pip * 0.9);
            }
        }

        // Won over: a big heart rises
        if (dyingP > 0.0) {
            var hs = fullH * (0.22 + 0.12 * dyingP);
            var hy = feetY - fullH * (0.95 + 0.3 * dyingP);
            dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            _fillHeart(dc, x, hy, hs);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - hs * 0.24, hy - hs * 0.16, hs * 0.07 + 0.5);
        }
    }

    // Fur and lighter parts (belly, muzzle, inner ears) of a kind in the current world.
    private function _setColours(kind as Number, flash as Boolean) as Void {
        _fur = COL_TAN;
        _light = COL_CREAM;
        if (kind == ZombieKind.RUNNER) {
            _fur = COL_CREAM;
            _light = COL_WHITE;
        } else if (kind == ZombieKind.BRUTE) {
            _fur = COL_BROWN;
            _light = COL_TAN;
        } else if (kind == ZombieKind.CRAWLER) {
            _fur = COL_CRAB;
            _light = COL_TAN;
        } else if (kind == ZombieKind.SPITTER) {
            _fur = COL_NAVY;
            _light = COL_WHITE;
        } else if (kind == ZombieKind.BLOATER) {
            _fur = COL_WHITE;
            _light = COL_LIGHT;
        } else if (kind == ZombieKind.BOSS) {
            if (_world == 0) {
                _fur = COL_ORANGE;          // the Big Tomcat
                _light = COL_CREAM;
            } else if (_world == 1) {
                _fur = 0xFF0000;            // the King Crab
                _light = COL_TAN;
            } else {
                _fur = COL_WHITE;           // the Yeti Cat, the Cat King
                _light = _world == 2 ? COL_ICE : COL_WHITE;
            }
        }
        if (flash) {
            _fur = COL_PALE_PINK;
            _light = COL_PALE_PINK;
        } else if (_frozen) {
            _fur = COL_ICE;
            _light = COL_WHITE;
        }
    }

    // The animal in full, standing on (x, fy), h pixels tall: kitten, puppy, bear cub, big cats.
    private function _drawAnimal(dc as Dc, x as Float, fy as Float, h as Float, z as Zombie, dyingP as Float) as Void {
        var kind = z.kind;
        var phase = _frozen ? 0.0 : z.animPhase;
        var flash = z.hitFlash > 0.0;
        var attacking = z.state == ZState.ATTACK;
        var step = MathUtil.sinDeg(phase * 57.0);
        var bw = h * _bodyMul(kind, false);
        var bh = h * 0.23;
        var hr = h * 0.24;
        var top = fy - h;
        var outline = _penPx(h * 0.012 + 0.5);
        var boss = kind == ZombieKind.BOSS;
        var fur = _fur;
        var light = _light;

        // Tail behind the body: cats curl it up, the puppy wags it.
        if (kind == ZombieKind.WALKER || boss || kind == ZombieKind.RUNNER) {
            var wag = (kind == ZombieKind.RUNNER ? MathUtil.sinDeg(phase * 171.0) : step) * h * 0.05;
            var tx = x + bw * 1.15 + wag;
            var ty = fy - h * (kind == ZombieKind.RUNNER ? 0.3 : 0.42);
            dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(h * 0.07) + outline * 2);
            dc.drawLine(x + bw * 0.6, fy - h * 0.12, tx, ty);
            dc.setColor(fur, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(h * 0.07));
            dc.drawLine(x + bw * 0.6, fy - h * 0.12, tx, ty);
            dc.fillCircle(tx, ty, h * 0.035);
        }

        // Body and belly
        var bcy = fy - bh;
        dc.setColor(fur, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, bcy, bw, bh);
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(outline);
        dc.drawEllipse(x, bcy, bw, bh);
        dc.setColor(light, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, bcy + bh * 0.15, bw * 0.55, bh * 0.65);
        if (boss && _world == 3 && !flash && !_frozen) {
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(x - bw * 0.55, bcy - bh * 0.1, bw * 0.3, bh * 0.4);
        }

        // Front paws, stepping
        var pr = h * 0.065;
        var lpY = fy - pr - (step > 0.0 ? step : 0.0) * h * 0.04;
        var rpY = fy - pr - (step < 0.0 ? -step : 0.0) * h * 0.04;
        dc.setColor(light, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - bw * 0.5, lpY, pr);
        dc.fillCircle(x + bw * 0.5, rpY, pr);
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(x - bw * 0.5, lpY, pr);
        dc.drawCircle(x + bw * 0.5, rpY, pr);

        // Head: sways, and lunges forward while licking
        var hx = x + MathUtil.sinDeg(phase * 30.0) * hr * 0.15;
        var hcy = top + h * 0.08 + hr;
        if (attacking && !_frozen) {
            hcy += hr * 0.1 * (1.0 + MathUtil.sinDeg(phase * 90.0));
        }
        var cat = kind == ZombieKind.WALKER || boss;
        if (cat) {
            _catEar(dc, hx, hcy, hr, -1.0, flash);
            _catEar(dc, hx, hcy, hr, 1.0, flash);
        } else if (kind == ZombieKind.BRUTE) {
            for (var s = -1; s <= 1; s += 2) {
                dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(hx + s * hr * 0.75, hcy - hr * 0.72, hr * 0.34 + outline);
                dc.setColor(fur, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(hx + s * hr * 0.75, hcy - hr * 0.72, hr * 0.34);
                dc.setColor(light, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(hx + s * hr * 0.75, hcy - hr * 0.72, hr * 0.17);
            }
        }
        dc.setColor(fur, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(hx, hcy, hr);
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(outline);
        dc.drawCircle(hx, hcy, hr);

        if (boss && _world == 3 && !flash && !_frozen) {
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(hx - hr * 0.48, hcy - hr * 0.38, hr * 0.36, hr * 0.28);
        }
        if (kind == ZombieKind.RUNNER || kind == ZombieKind.BRUTE) {
            // Muzzle
            dc.setColor(kind == ZombieKind.RUNNER && !flash ? COL_WHITE : light, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(hx, hcy + hr * 0.38, hr * 0.42, hr * 0.3);
        }
        if (kind == ZombieKind.RUNNER) {
            // Floppy ears
            var flop = step * hr * 0.08;
            dc.setColor(flash ? COL_PALE_PINK : COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(hx - hr * 0.92, hcy + hr * 0.05 + flop, hr * 0.28, hr * 0.55);
            dc.fillEllipse(hx + hr * 0.92, hcy + hr * 0.05 - flop, hr * 0.28, hr * 0.55);
        }
        if ((kind == ZombieKind.WALKER || (boss && _world == 0)) && !flash && !_frozen) {
            // Tabby stripes
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(hr * 0.08));
            dc.drawLine(hx, hcy - hr * 0.95, hx, hcy - hr * 0.68);
            dc.drawLine(hx - hr * 0.28, hcy - hr * 0.9, hx - hr * 0.22, hcy - hr * 0.66);
            dc.drawLine(hx + hr * 0.28, hcy - hr * 0.9, hx + hr * 0.22, hcy - hr * 0.66);
        }

        _drawFace(dc, hx, hcy, hr, kind, attacking, dyingP > 0.0, phase);

        if (boss) {
            _drawBossDress(dc, hx, hcy, hr, bw);
        } else {
            _drawAccessory(dc, hx, hcy, hr, bw);
        }
    }

    // Body half-width, in animal heights.
    private function _bodyMul(kind as Number, crab as Boolean) as Float {
        if (crab) {
            return 0.36;
        } else if (kind == ZombieKind.RUNNER) {
            return 0.21;
        } else if (kind == ZombieKind.BRUTE || kind == ZombieKind.BLOATER) {
            return 0.29;
        } else if (kind == ZombieKind.BOSS) {
            return 0.27;
        } else if (kind == ZombieKind.SPITTER) {
            return 0.2;
        }
        return 0.22;
    }

    // A pointed cat ear on side -1 (left) or 1 (right) of the head, with a pink inside.
    private function _catEar(dc as Dc, hx as Float, hcy as Float, hr as Float, side as Float, flash as Boolean) as Void {
        var o = hr * 0.1;
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[hx + side * (hr * 0.95 + o), hcy - hr * 0.22], [hx + side * hr * 0.8, hcy - hr * 1.32 - o],
            [hx + side * (hr * 0.15 - o), hcy - hr * 0.88]] as Array<Point2D>);
        dc.setColor(_fur, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[hx + side * hr * 0.92, hcy - hr * 0.25], [hx + side * hr * 0.8, hcy - hr * 1.28],
            [hx + side * hr * 0.18, hcy - hr * 0.88]] as Array<Point2D>);
        if (!flash) {
            dc.setColor(COL_BLUSH, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[hx + side * hr * 0.78, hcy - hr * 0.45], [hx + side * hr * 0.74, hcy - hr * 1.05],
                [hx + side * hr * 0.4, hcy - hr * 0.8]] as Array<Point2D>);
        }
    }

    // Eyes, cheeks, nose, mouth, tongue and whiskers.
    private function _drawFace(dc as Dc, hx as Float, hcy as Float, hr as Float, kind as Number, attacking as Boolean,
            happy as Boolean, phase as Float) as Void {
        var cat = kind == ZombieKind.WALKER || kind == ZombieKind.BOSS;
        var ey = hcy - hr * 0.02;
        var ex = hr * 0.4;
        var er = hr * 0.17 < 1.0 ? 1.0 : hr * 0.17;

        // Cheeks
        dc.setColor(happy ? COL_PINK : COL_BLUSH, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(hx - hr * 0.62, hcy + hr * 0.3, hr * 0.17, hr * 0.1 + 0.5);
        dc.fillEllipse(hx + hr * 0.62, hcy + hr * 0.3, hr * 0.17, hr * 0.1 + 0.5);

        // Eyes: big and shiny, or closed and happy once won over
        dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
        if (happy) {
            dc.setPenWidth(_penPx(hr * 0.08));
            dc.drawArc(hx - ex, ey + er * 0.4, er, Graphics.ARC_COUNTER_CLOCKWISE, 20, 160);
            dc.drawArc(hx + ex, ey + er * 0.4, er, Graphics.ARC_COUNTER_CLOCKWISE, 20, 160);
        } else {
            dc.fillCircle(hx - ex, ey, er);
            dc.fillCircle(hx + ex, ey, er);
            if (er >= 2.0) {
                dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(hx - ex - er * 0.3, ey - er * 0.35, er * 0.38);
                dc.fillCircle(hx + ex - er * 0.3, ey - er * 0.35, er * 0.38);
            }
        }

        // Nose: pink for the cats, black for the puppy and the bear
        var ny = hcy + hr * 0.24;
        if (cat) {
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[hx - hr * 0.11, ny - hr * 0.06], [hx + hr * 0.11, ny - hr * 0.06], [hx, ny + hr * 0.07]] as Array<Point2D>);
        } else {
            dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(hx, ny, hr * 0.13 + 0.5, hr * 0.09 + 0.5);
        }

        // Tongue: the puppy always pants, and it and the bear wag it while licking. The cats keep
        // theirs in.
        if (!cat && (attacking || kind == ZombieKind.RUNNER)) {
            var tl = attacking ? hr * (0.42 + 0.18 * MathUtil.sinDeg(phase * 90.0)) : hr * 0.24;
            var tw = attacking ? MathUtil.sinDeg(phase * 57.0) * hr * 0.06 : 0.0;
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(hx + tw, ny + hr * 0.18 + tl * 0.5, hr * 0.15 + 0.5, tl * 0.5 + 0.5);
            if (hr > 10.0) {
                dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(1);
                dc.drawLine(hx + tw, ny + hr * 0.22, hx + tw, ny + hr * 0.12 + tl * 0.8);
            }
        }

        // Mouth: a little "w"
        if (hr > 6.0) {
            var mr = hr * 0.1;
            dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(hr * 0.05));
            dc.drawArc(hx - mr, ny + hr * 0.07, mr, Graphics.ARC_COUNTER_CLOCKWISE, 180, 0);
            dc.drawArc(hx + mr, ny + hr * 0.07, mr, Graphics.ARC_COUNTER_CLOCKWISE, 180, 0);
        }

        // Whiskers
        if (cat && hr > 9.0) {
            dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            for (var s = -1; s <= 1; s += 2) {
                dc.drawLine(hx + s * hr * 0.38, ny + hr * 0.06, hx + s * hr * 1.08, ny - hr * 0.08);
                dc.drawLine(hx + s * hr * 0.38, ny + hr * 0.12, hx + s * hr * 1.06, ny + hr * 0.2);
            }
        }
    }

    // What the animals wear in each world: sunglasses on the beach, a scarf on the snowy peak, a bow in
    // candy land.
    private function _drawAccessory(dc as Dc, hx as Float, hcy as Float, hr as Float, bw as Float) as Void {
        if (_world == 1) {
            var ey = hcy - hr * 0.02;
            dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(hx - hr * 0.4, ey, hr * 0.27, hr * 0.2);
            dc.fillEllipse(hx + hr * 0.4, ey, hr * 0.27, hr * 0.2);
            dc.setPenWidth(_penPx(hr * 0.06));
            dc.drawLine(hx - hr * 0.4, ey - hr * 0.1, hx + hr * 0.4, ey - hr * 0.1);
            if (hr > 8.0) {
                dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(hx - hr * 0.5, ey - hr * 0.06, hr * 0.05 + 0.5);
                dc.fillCircle(hx + hr * 0.3, ey - hr * 0.06, hr * 0.05 + 0.5);
            }
        } else if (_world == 2) {
            _scarf(dc, hx, hcy + hr * 0.98, bw * 0.75, hr, 0xFF0000);
        } else if (_world == 3) {
            _bow(dc, hx + hr * 0.45, hcy - hr * 0.85, hr * 0.32, COL_HOT_PINK);
        }
    }

    // A scarf under the head, its end hanging on the side.
    private function _scarf(dc as Dc, x as Float, y as Float, hw as Float, hr as Float, col as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, y, hw, hr * 0.14 + 0.5);
        dc.fillRectangle(x + hw * 0.35, y, hr * 0.2, hr * 0.5);
        dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x + hw * 0.35, y + hr * 0.3, hr * 0.2, hr * 0.08 + 0.5);
    }

    // A bow of ribbon, centred on (x, y), r pixels wide on each side.
    private function _bow(dc as Dc, x as Float, y as Float, r as Float, col as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x, y], [x - r, y - r * 0.6], [x - r, y + r * 0.6]] as Array<Point2D>);
        dc.fillPolygon([[x, y], [x + r, y - r * 0.6], [x + r, y + r * 0.6]] as Array<Point2D>);
        dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r * 0.3 + 0.5);
    }

    // The big cats: the Big Tomcat's red collar, the Yeti Cat's earmuffs and scarf, the Cat King's crown
    // and pink collar with a bell.
    private function _drawBossDress(dc as Dc, hx as Float, hcy as Float, hr as Float, bw as Float) as Void {
        if (_world == 2) {
            _scarf(dc, hx, hcy + hr * 1.0, bw * 0.7, hr, 0x0055FF);
            dc.setColor(0x0055FF, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(hx - hr * 0.95, hcy - hr * 0.1, hr * 0.28);
            dc.fillCircle(hx + hr * 0.95, hcy - hr * 0.1, hr * 0.28);
            dc.setPenWidth(_penPx(hr * 0.1));
            dc.drawArc(hx, hcy - hr * 0.1, hr * 0.97, Graphics.ARC_COUNTER_CLOCKWISE, 10, 170);
            return;
        }
        dc.setColor(_world == 0 ? 0xFF0000 : COL_PINK, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(hx, hcy + hr * 1.0, bw * 0.62, hr * 0.13 + 0.5);
        dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(hx, hcy + hr * 1.12, hr * 0.12 + 0.5);
        if (_world == 3) {
            dc.fillPolygon([[hx - hr * 0.42, hcy - hr * 0.8], [hx - hr * 0.5, hcy - hr * 1.38], [hx - hr * 0.22, hcy - hr * 1.1],
                [hx, hcy - hr * 1.5], [hx + hr * 0.22, hcy - hr * 1.1], [hx + hr * 0.5, hcy - hr * 1.38],
                [hx + hr * 0.42, hcy - hr * 0.8]] as Array<Point2D>);
            dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(hx, hcy - hr * 0.98, hr * 0.08 + 0.5);
        }
    }

    // The crab (and the King Crab, with a crown): eyes on stalks, claws snapping, little legs.
    private function _drawCrab(dc as Dc, x as Float, fy as Float, h as Float, z as Zombie) as Void {
        var phase = _frozen ? 0.0 : z.animPhase;
        var flash = z.hitFlash > 0.0;
        var attacking = z.state == ZState.ATTACK;
        var bw = h * 0.36;
        var bh = h * 0.2;
        var bcy = fy - h * 0.3;
        var outline = _penPx(h * 0.015 + 0.5);
        var snap = MathUtil.sinDeg(phase * (attacking ? 140.0 : 60.0));

        // Legs
        dc.setColor(_fur, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_penPx(h * 0.035));
        for (var k = 0; k < 3; k++) {
            var lx = bw * (0.55 + 0.18 * k);
            var ly = bcy + bh * (0.1 + 0.25 * k);
            var lift = (k % 2 == 0 ? snap : -snap) * h * 0.03;
            dc.drawLine(x - lx * 0.8, ly, x - lx - h * 0.08, fy - lift);
            dc.drawLine(x + lx * 0.8, ly, x + lx + h * 0.08, fy + lift);
        }

        // Body
        dc.fillEllipse(x, bcy, bw, bh);
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(outline);
        dc.drawEllipse(x, bcy, bw, bh);
        dc.setColor(_light, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, bcy + bh * 0.35, bw * 0.6, bh * 0.4);

        // Claws, raised, opening and closing
        for (var s = -1; s <= 1; s += 2) {
            var cx = x + s * bw * 1.15;
            var cy = bcy - bh * 1.3;
            dc.setColor(_fur, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(h * 0.05));
            dc.drawLine(x + s * bw * 0.75, bcy - bh * 0.2, cx, cy + bh * 0.5);
            var open = (0.25 + 0.2 * snap) * bh;
            dc.fillEllipse(cx, cy - open, bw * 0.32, bh * 0.38);
            dc.fillEllipse(cx, cy + open, bw * 0.3, bh * 0.3);
            dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(outline);
            dc.drawEllipse(cx, cy - open, bw * 0.32, bh * 0.38);
            dc.drawEllipse(cx, cy + open, bw * 0.3, bh * 0.3);
        }

        // Eyes on stalks
        var er = h * 0.07;
        var ey = bcy - bh * 1.55;
        for (var s = -1; s <= 1; s += 2) {
            var ex = x + s * bw * 0.32;
            dc.setColor(_fur, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(h * 0.03));
            dc.drawLine(ex, bcy - bh * 0.6, ex, ey);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(ex, ey, er);
            dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(outline);
            dc.drawCircle(ex, ey, er);
            if (!flash) {
                dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(ex, ey + er * 0.15, er * 0.55);
                if (er >= 3.0) {
                    dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
                    dc.fillCircle(ex - er * 0.2, ey - er * 0.1, er * 0.2);
                }
            }
        }

        // Smile, cheeks and a tongue while licking
        dc.setColor(COL_BLUSH, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - bw * 0.55, bcy - bh * 0.1, bw * 0.12, bh * 0.12 + 0.5);
        dc.fillEllipse(x + bw * 0.55, bcy - bh * 0.1, bw * 0.12, bh * 0.12 + 0.5);
        if (attacking) {
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(x, bcy + bh * 0.1, bw * 0.12, bh * (0.35 + 0.15 * snap) + 0.5);
        }
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(outline);
        dc.drawArc(x, bcy - bh * 0.35, bw * 0.25, Graphics.ARC_COUNTER_CLOCKWISE, 200, 340);

        if (z.kind == ZombieKind.BOSS) {
            var cr = bw * 0.35;
            var cy = ey - er * 1.2;
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - cr, cy], [x - cr * 1.1, cy - cr * 0.9], [x - cr * 0.45, cy - cr * 0.5], [x, cy - cr * 1.1],
                [x + cr * 0.45, cy - cr * 0.5], [x + cr * 1.1, cy - cr * 0.9], [x + cr, cy]] as Array<Point2D>);
        } else if (_world == 3) {
            _bow(dc, x, bcy - bh * 0.95, bw * 0.2, COL_HOT_PINK);
        }
    }

    // The penguin: it gathers a snowball and throws it (the flying snowball is drawn by drawSpit).
    private function _drawPenguin(dc as Dc, x as Float, fy as Float, h as Float, z as Zombie) as Void {
        var phase = _frozen ? 0.0 : z.animPhase;
        var flash = z.hitFlash > 0.0;
        var windup = z.windup();
        var thrown = windup > 1.0 - Config.SPIT_FLIGHT / Config.SPIT_WINDUP;
        var bw = h * 0.2;
        var waddle = MathUtil.sinDeg(phase * 57.0) * h * 0.02;
        var bcy = fy - h * 0.42;
        var bh = h * 0.4;
        var outline = _penPx(h * 0.012 + 0.5);
        x = x + waddle;

        // Feet
        dc.setColor(COL_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - bw * 0.45, fy - h * 0.015, bw * 0.35, h * 0.03 + 0.5);
        dc.fillEllipse(x + bw * 0.45, fy - h * 0.015, bw * 0.35, h * 0.03 + 0.5);

        // Flippers: the right one raised with the snowball during the wind-up
        dc.setColor(_fur, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - bw * 1.0, bcy + bh * 0.1, bw * 0.25, bh * 0.45);
        if (windup > 0.0 && !thrown) {
            dc.fillEllipse(x + bw * 1.05, bcy - bh * 0.55, bw * 0.25, bh * 0.45);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + bw * 1.1, bcy - bh * 1.0, h * (0.04 + 0.05 * windup));
            dc.setColor(COL_SNOW_SHADE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawCircle(x + bw * 1.1, bcy - bh * 1.0, h * (0.04 + 0.05 * windup));
        } else {
            dc.fillEllipse(x + bw * 1.0, bcy + bh * 0.1, bw * 0.25, bh * 0.45);
        }

        // Body, white belly
        dc.setColor(_fur, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, bcy, bw, bh);
        dc.setColor(_light, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, bcy + bh * 0.15, bw * 0.68, bh * 0.75);
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(outline);
        dc.drawEllipse(x, bcy, bw, bh);

        // Face
        var hcy = bcy - bh * 0.55;
        var er = h * 0.035 < 1.0 ? 1.0 : h * 0.035;
        dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - bw * 0.38, hcy, er * 1.6);
        dc.fillCircle(x + bw * 0.38, hcy, er * 1.6);
        if (!flash) {
            dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - bw * 0.36, hcy + er * 0.2, er);
            dc.fillCircle(x + bw * 0.36, hcy + er * 0.2, er);
        }
        dc.setColor(COL_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x - bw * 0.22, hcy + bh * 0.12], [x + bw * 0.22, hcy + bh * 0.12], [x, hcy + bh * 0.28]] as Array<Point2D>);
        dc.setColor(COL_BLUSH, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - bw * 0.62, hcy + bh * 0.16, bw * 0.14, bh * 0.05 + 0.5);
        dc.fillEllipse(x + bw * 0.62, hcy + bh * 0.16, bw * 0.14, bh * 0.05 + 0.5);

        if (_world == 2) {
            _scarf(dc, x, hcy + bh * 0.42, bw * 0.85, h * 0.2, 0xFF0000);
        } else if (_world == 3) {
            _bow(dc, x + bw * 0.4, bcy - bh * 0.95, bw * 0.35, COL_HOT_PINK);
        }
    }

    // The fluffy sheep: a cloud of wool with a dark face.
    private function _drawSheep(dc as Dc, x as Float, fy as Float, h as Float, z as Zombie) as Void {
        var phase = _frozen ? 0.0 : z.animPhase;
        var flash = z.hitFlash > 0.0;
        var step = MathUtil.sinDeg(phase * 57.0);
        var bw = h * 0.3;
        var bcy = fy - h * 0.36;
        var outline = _penPx(h * 0.012 + 0.5);

        // Legs
        dc.setColor(COL_DIM, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_penPx(h * 0.05));
        dc.drawLine(x - bw * 0.45, bcy, x - bw * 0.45, fy - (step > 0.0 ? step : 0.0) * h * 0.04);
        dc.drawLine(x + bw * 0.45, bcy, x + bw * 0.45, fy - (step < 0.0 ? -step : 0.0) * h * 0.04);

        // Wool: overlapping puffs, outlined
        var puffs = [[-0.6, 0.0, 0.5], [0.6, 0.0, 0.5], [-0.3, -0.45, 0.5], [0.3, -0.45, 0.5], [0.0, 0.2, 0.6],
            [0.0, -0.75, 0.45]] as Array<Array<Float>>;
        dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < puffs.size(); i++) {
            dc.fillCircle(x + puffs[i][0] * bw, bcy + puffs[i][1] * bw, puffs[i][2] * bw + outline);
        }
        dc.setColor(_fur, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < puffs.size(); i++) {
            dc.fillCircle(x + puffs[i][0] * bw, bcy + puffs[i][1] * bw, puffs[i][2] * bw);
        }

        // Face
        var fcy = bcy - bw * 0.25;
        var fr = bw * 0.42;
        dc.setColor(flash ? COL_PALE_PINK : COL_DIM, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - fr * 1.05, fcy - fr * 0.3, fr * 0.4, fr * 0.2);
        dc.fillEllipse(x + fr * 1.05, fcy - fr * 0.3, fr * 0.4, fr * 0.2);
        dc.fillEllipse(x, fcy, fr * 0.75, fr);
        var er = fr * 0.2 < 1.0 ? 1.0 : fr * 0.2;
        dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - fr * 0.32, fcy - fr * 0.15, er);
        dc.fillCircle(x + fr * 0.32, fcy - fr * 0.15, er);
        dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - fr * 0.32, fcy - fr * 0.1, er * 0.5);
        dc.fillCircle(x + fr * 0.32, fcy - fr * 0.1, er * 0.5);
        dc.setColor(COL_BLUSH, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - fr * 0.45, fcy + fr * 0.35, fr * 0.15, fr * 0.1 + 0.5);
        dc.fillEllipse(x + fr * 0.45, fcy + fr * 0.35, fr * 0.15, fr * 0.1 + 0.5);
        if (z.state == ZState.ATTACK) {
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(x, fcy + fr * 0.75, fr * 0.18, fr * 0.3);
        }
        // Wool tuft on the head
        dc.setColor(_fur, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, fcy - fr * 0.95, fr * 0.35);
        if (_world == 3) {
            _bow(dc, x + fr * 0.6, fcy - fr * 0.9, fr * 0.35, COL_HOT_PINK);
        }
    }

    // The sheep bursting into a big cloud of wool and hearts.
    private function _drawPoof(dc as Dc, x as Float, feetY as Float, h as Float, p as Float) as Void {
        var cy = feetY - h * 0.4;
        var r = h * (0.15 + 0.45 * p);
        var puff = h * 0.12 * (1.0 - p * 0.7) + 1.0;
        dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
        for (var k = 0; k < 6; k++) {
            var a = k * 60.0 + 30.0;
            dc.fillCircle(x + MathUtil.cosDeg(a) * r, cy + MathUtil.sinDeg(a) * r * 0.8, puff);
        }
        if (p < 0.5) {
            dc.fillCircle(x, cy, h * 0.25 * (1.0 - p * 2.0) + 1.0);
        }
        dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
        for (var k = 0; k < 3; k++) {
            var a = k * 120.0 - 90.0;
            _fillHeart(dc, x + MathUtil.cosDeg(a) * r * 1.2, cy + MathUtil.sinDeg(a) * r * 1.2 - p * h * 0.2, h * 0.12);
        }
    }

    // ------------------------------------------------------------------
    // Gift boxes, powers, snowballs
    // ------------------------------------------------------------------

    // A gift box floating under a heart balloon above (x, groundY), with the icon of what is inside; h
    // is the height of an animal at that distance. Collected: the icon jumps out and grows.
    function drawPickup(dc as Dc, x as Float, groundY as Float, h as Float, p as Pickup, time as Float) as Void {
        var s = h * 0.28;
        var cy = groundY - h * 0.3 + MathUtil.sinDeg(p.phase * 57.0) * s * 0.12;
        if (p.isCollected()) {
            var k = p.collectTime / Config.PICKUP_COLLECT_TIME;
            drawPowerIcon(dc, x, cy - k * h * 0.4, s * (0.45 + 0.4 * k) + 2.0, p.kind);
            return;
        }
        if (p.life < Config.PICKUP_BLINK && ((p.life * 8.0).toNumber() % 2) == 0) {
            return;
        }
        var top = cy - s / 2.0;
        // Balloon on its string
        var by = top - s * 0.85;
        dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(x, top, x + s * 0.08, by + s * 0.2);
        dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
        _fillHeart(dc, x + s * 0.08, by, s * 0.75);
        if (s >= 10.0) {
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - s * 0.1, by - s * 0.12, s * 0.06 + 0.5);
        }
        // Box and ribbon
        dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - s / 2.0, top, s, s);
        dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - s * 0.08, top, s * 0.16 + 0.5, s);
        dc.fillRectangle(x - s / 2.0, top + s * 0.42, s, s * 0.16 + 0.5);
        dc.fillCircle(x - s * 0.14, top, s * 0.12 + 0.5);
        dc.fillCircle(x + s * 0.14, top, s * 0.12 + 0.5);
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_penPx(s * 0.04));
        dc.drawRectangle(x - s / 2.0, top, s, s);
        if (s >= 12.0) {
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, cy, s * 0.3);
            drawPowerIcon(dc, x, cy, s * 0.24, p.kind);
        }
        // Twinkle
        if (((time * 3.0).toNumber() % 3) == 0) {
            var l = s * 0.15 + 1.0;
            var tx = x + s * 0.55;
            var ty = top - s * 0.1;
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(tx - l, ty, tx + l, ty);
            dc.drawLine(tx, ty - l, tx, ty + l);
        }
    }

    // The icon of a gift's content (PickupKind), r pixels around (x, y): heart, candy, heart burst, ice
    // lolly, lightning, bubble.
    function drawPowerIcon(dc as Dc, x as Float, y as Float, r as Float, kind as Number) as Void {
        if (r < 2.0) {
            r = 2.0;
        }
        if (kind == PickupKind.HEAL) {
            dc.setColor(0xFF0055, Graphics.COLOR_TRANSPARENT);
            _fillHeart(dc, x, y + r * 0.05, r * 1.9);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - r * 0.45, y - r * 0.25, r * 0.14 + 0.5);
        } else if (kind == PickupKind.SCRAP) {
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - r * 0.45, y], [x - r * 0.95, y - r * 0.45], [x - r * 0.95, y + r * 0.45]] as Array<Point2D>);
            dc.fillPolygon([[x + r * 0.45, y], [x + r * 0.95, y - r * 0.45], [x + r * 0.95, y + r * 0.45]] as Array<Point2D>);
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, r * 0.55);
            dc.setColor(COL_ORANGE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(r * 0.12));
            dc.drawArc(x, y, r * 0.3, Graphics.ARC_COUNTER_CLOCKWISE, 0, 240);
        } else if (kind == PickupKind.BOMB) {
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(r * 0.14));
            for (var a = 0; a < 360; a += 45) {
                var c = MathUtil.cosDeg(a.toFloat());
                var s = MathUtil.sinDeg(a.toFloat());
                dc.drawLine(x + c * r * 0.7, y + s * r * 0.7, x + c * r, y + s * r);
            }
            dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            _fillHeart(dc, x, y + r * 0.05, r * 1.25);
        } else if (kind == PickupKind.FREEZE) {
            dc.setColor(COL_TAN, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - r * 0.1, y + r * 0.3, r * 0.2 + 0.5, r * 0.65);
            dc.setColor(0x55FFFF, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x - r * 0.45, y - r * 0.9, r * 0.9, r * 1.3, r * 0.4);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - r * 0.25, y - r * 0.6, r * 0.12 + 0.5, r * 0.7);
        } else if (kind == PickupKind.RAPID) {
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x + r * 0.25, y - r * 0.95], [x - r * 0.5, y + r * 0.12], [x - r * 0.02, y + r * 0.12],
                [x - r * 0.25, y + r * 0.95], [x + r * 0.5, y - r * 0.12], [x + r * 0.02, y - r * 0.12]] as Array<Point2D>);
        } else if (kind == PickupKind.SHIELD) {
            dc.setColor(COL_ICE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, r * 0.85);
            dc.setColor(0x55AAFF, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(r * 0.15));
            dc.drawCircle(x, y, r * 0.85);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - r * 0.35, y - r * 0.35, r * 0.2);
        }
    }

    // A penguin's snowball flying at the player, size pixels wide.
    function drawSpit(dc as Dc, x as Float, y as Float, size as Float) as Void {
        dc.setColor(COL_SNOW_SHADE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x + size * 0.08, y + size * 0.08, size);
        dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - size * 0.05, y - size * 0.05, size * 0.88);
        dc.setColor(COL_ICE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x + size * 0.3, y + size * 0.25, size * 0.22 + 0.5);
    }

    // ------------------------------------------------------------------
    // Weapon
    // ------------------------------------------------------------------

    // Where the hearts leave the wand.
    private function _tipY() as Float {
        return _h * 0.86 - 28.0 * _u;
    }

    // Hearts in flight: they shrink with the distance, a small one trailing. Big red hearts are heavy,
    // white-edged ones pierce.
    function drawShots(dc as Dc, model as GameModel, heading as Float) as Void {
        var bolts = model.bolts;
        if (bolts.size() == 0) {
            return;
        }
        var sx = _cx;
        var sy = _tipY();
        var pierce = model.upgrades[Adventure.UP_PIERCE] > 0;
        for (var i = 0; i < bolts.size(); i++) {
            var b = bolts[i];
            var rel = MathUtil.wrapDeg(b.bearing - heading);
            var tx = projectX(rel);
            var ty = groundY(b.targetDist) - bodyHeight(b.targetDist, 1.0) * (b.pickup != null ? 0.3 : 0.55);
            var p = b.progress();
            var heavy = b.damage > 1;
            var size = MathUtil.lerp(14.0, 4.0 + 8.0 * depthK(b.targetDist), p) * _u * (heavy ? 1.3 : 1.0);
            if (p > 0.15) {
                var q = p - 0.15;
                dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
                _fillHeart(dc, MathUtil.lerp(sx, tx, q), MathUtil.lerp(sy, ty, q), size * 0.5);
            }
            var px = MathUtil.lerp(sx, tx, p);
            var py = MathUtil.lerp(sy, ty, p);
            if (pierce) {
                dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
                _fillHeart(dc, px, py, size * 1.25);
            }
            dc.setColor(heavy ? 0xFF0000 : COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            _fillHeart(dc, px, py, size);
            if (size > 8.0) {
                dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(px - size * 0.23, py - size * 0.16, size * 0.07 + 0.5);
            }
        }
    }

    // The heart wand: a candy-striped handle, and a heart at the tip that grows back after each shot.
    // Upgrades show on it: a ribbon for the quick reload, little hearts on the sides for the fan, a white
    // glow when piercing, a big red heart when the next one is heavy.
    function drawWeapon(dc as Dc, model as GameModel) as Void {
        var u = _u;
        var y0 = _h * 0.86;
        if (model.time - model.lastShotTime < 0.12) {
            y0 -= 5.0 * u;   // the wand flicks up
        }
        var frac = model.reloadFraction();
        var ups = model.upgrades;
        var rapid = model.rapidTime > 0.0;
        var bottom = _h + 2.0;
        var topY = y0 - 16.0 * u;

        // Handle
        dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[_cx - 7.0 * u, bottom], [_cx + 7.0 * u, bottom], [_cx + 3.5 * u, topY],
            [_cx - 3.5 * u, topY]] as Array<Point2D>);
        dc.setColor(rapid ? COL_YELLOW : COL_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_pen(2.5));
        for (var k = 0; k < 4; k++) {
            var t = (k + 0.5) / 4.0;
            var yy = MathUtil.lerp(topY, bottom, t);
            var hw = MathUtil.lerp(3.5, 7.0, t) * u;
            dc.drawLine(_cx - hw, yy + 2.0 * u, _cx + hw, yy - 2.0 * u);
        }
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_pen(1.0));
        dc.drawLine(_cx - 7.0 * u, bottom, _cx - 3.5 * u, topY);
        dc.drawLine(_cx + 7.0 * u, bottom, _cx + 3.5 * u, topY);
        if (ups[Adventure.UP_RELOAD] > 0) {
            _bow(dc, _cx, topY + 9.0 * u, 6.0 * u, COL_YELLOW);
        }
        dc.setColor(COL_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx, topY, 4.0 * u);

        // Little hearts of the fan
        if (frac > 0.5) {
            var fan = ups[Adventure.UP_SPREAD];
            dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
            for (var k = 1; k <= fan; k++) {
                var o = (8.0 + 9.0 * k) * u;
                var fy = topY - 6.0 * u - k * 3.0 * u;
                _fillHeart(dc, _cx - o, fy, 9.0 * u);
                _fillHeart(dc, _cx + o, fy, 9.0 * u);
            }
        }

        // Heart at the tip
        var heavy = model.nextShotHeavy();
        var hs = MathUtil.lerp(6.0, heavy ? 27.0 : 22.0, frac) * u;
        var hy = topY - hs * 0.42;
        var ready = frac >= 1.0;
        if (ups[Adventure.UP_PIERCE] > 0) {
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            _fillHeart(dc, _cx, hy, hs * 1.22);
        }
        dc.setColor(heavy ? 0xFF0000 : (ready ? COL_HOT_PINK : COL_PINK), Graphics.COLOR_TRANSPARENT);
        _fillHeart(dc, _cx, hy, hs);
        if (hs > 8.0) {
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(_cx - hs * 0.23, hy - hs * 0.16, hs * 0.07 + 0.5);
        }

        // Sparkles once it is ready
        if (ready) {
            var big = ((model.time * 4.0).toNumber() % 2) == 0;
            var l = (big ? 3.5 : 2.0) * u;
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.0));
            var sp = [[-0.8, -0.35], [0.75, -0.55], [-0.6, 0.35], [0.65, 0.3]] as Array<Array<Float>>;
            for (var i = 0; i < sp.size(); i++) {
                var sx = _cx + sp[i][0] * hs;
                var syy = hy + sp[i][1] * hs;
                dc.drawLine(sx - l, syy, sx + l, syy);
                dc.drawLine(sx, syy - l, sx, syy + l);
            }
        }
    }
}
