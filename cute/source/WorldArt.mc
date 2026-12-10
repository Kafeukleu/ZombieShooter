import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Lick Attack! art: a sunny meadow, the animals, the heart wand and its hearts.
// Same methods as the zombie WorldArt (../../source-zombie/WorldArt.mc), drawn with Dc primitives only.
// The enemy kinds (ZombieKind) are: WALKER the kitten, RUNNER the puppy, BRUTE the bear cub, BOSS the
// giant cat.
class WorldArt extends RenderBase {
    const COL_SKY = 0x55AAFF;
    const COL_SKY_LOW = 0xAAFFFF;
    const COL_GRASS = 0x55AA00;
    const COL_GRASS_DARK = 0x00AA00;
    const COL_LEAF = 0x00AA00;
    const COL_SUN = 0xFFFF55;
    const COL_SUN_RAY = 0xFFAA00;
    const COL_PINK = 0xFF55AA;
    const COL_HOT_PINK = 0xFF0055;
    const COL_PALE_PINK = 0xFFAAFF;      // hit flash
    const COL_BLUSH = 0xFFAAAA;
    const COL_OUTLINE = 0x550000;
    const COL_BROWN = 0xAA5500;
    const COL_CREAM = 0xFFFFAA;
    const COL_TAN = 0xFFAA55;

    const SUN_BEARING = 120.0;
    const RAINBOW_BEARING = 40.0;

    // [bearing, type] type: 0 round tree, 1 tulip, 2 cottage
    private var _props as Array<Array<Number>>;
    // [bearing, y in per mille of the height, size in per mille of the height]
    private var _clouds as Array<Array<Number>>;
    // [bearing, depth x 10]: little flowers on the grass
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

    // ------------------------------------------------------------------
    // World
    // ------------------------------------------------------------------

    function drawBackground(dc as Dc, heading as Float, world as Number) as Void {
        setup(dc);
        var hz = _horizon;

        // Day sky, paler near the horizon
        dc.setColor(COL_SKY, COL_SKY);
        dc.clear();
        dc.setColor(COL_SKY_LOW, COL_SKY_LOW);
        dc.fillRectangle(0, hz - _h * 0.16, _w, _h * 0.16);

        // Rainbow
        var rRel = MathUtil.wrapDeg(RAINBOW_BEARING - heading);
        var rr = _h * 0.17;
        if (MathUtil.absF(rRel) < Config.HALF_FOV_DEG + rr / _pxPerDeg) {
            _drawRainbow(dc, projectX(rRel), hz, rr);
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

        // Far props on the horizon
        for (var p = 0; p < _props.size(); p++) {
            var rel = MathUtil.wrapDeg(_props[p][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 6.0) {
                _drawProp(dc, projectX(rel), hz, _props[p][1]);
            }
        }

        // Grass
        dc.setColor(COL_GRASS, COL_GRASS);
        dc.fillRectangle(0, hz, _w, _h - hz);
        dc.setPenWidth(1);
        dc.setColor(COL_GRASS_DARK, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, hz, _w, hz);
        dc.drawLine(0, groundY(9.0), _w, groundY(9.0));
        dc.drawLine(0, groundY(4.5), _w, groundY(4.5));

        // Little flowers: they slide when the player turns
        for (var t = 0; t < _flowers.size(); t++) {
            var rel = MathUtil.wrapDeg(_flowers[t][0] - heading);
            if (MathUtil.absF(rel) < Config.HALF_FOV_DEG + 3.0) {
                var depth = _flowers[t][1] / 10.0;
                var petal = t % 3 == 0 ? COL_WHITE : (t % 3 == 1 ? COL_PINK : COL_YELLOW);
                _drawFlower(dc, projectX(rel), groundY(depth), 8.0 * _u * depthK(depth), petal);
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

    private function _drawProp(dc as Dc, x as Float, hz as Float, type as Number) as Void {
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
        var fullH = h;
        if (dyingP > 0.0) {
            h = h * (1.0 - 0.6 * dyingP);     // won over: shrinks away under a rising heart
        }

        // Fur and lighter parts (belly, muzzle, inner ears)
        var fur = COL_TAN;
        var light = COL_CREAM;
        if (kind == ZombieKind.RUNNER) {
            fur = COL_CREAM;
            light = COL_WHITE;
        } else if (kind == ZombieKind.BRUTE) {
            fur = COL_BROWN;
            light = COL_TAN;
        } else if (kind == ZombieKind.BOSS) {
            fur = COL_WHITE;
            light = COL_WHITE;
        }
        if (z.hitFlash > 0.0) {
            fur = COL_PALE_PINK;
            light = COL_PALE_PINK;
        }

        var step = MathUtil.sinDeg(z.animPhase * 57.0);
        var bw = h * _bodyMul(kind);
        var bh = h * 0.23;
        var hr = h * 0.24;

        // Shadow on the grass; the puppy hops above it, the others bob.
        dc.setColor(COL_GRASS_DARK, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, feetY, bw * 1.15 + 1.0, h * 0.035 + 1.0);
        var fy = feetY - MathUtil.absF(step) * h * (kind == ZombieKind.RUNNER ? 0.08 : 0.02);
        var top = fy - h;

        if (h < 14.0) {
            // Far away: simple silhouette
            dc.setColor(fur, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(x, fy - bh, bw + 1.0, bh + 1.0);
            dc.fillCircle(x, top + h * 0.32, hr < 1.0 ? 1.0 : hr);
            dc.fillCircle(x - hr * 0.7, top + h * 0.32 - hr * 0.75, hr * 0.35 < 1.0 ? 1.0 : hr * 0.35);
            dc.fillCircle(x + hr * 0.7, top + h * 0.32 - hr * 0.75, hr * 0.35 < 1.0 ? 1.0 : hr * 0.35);
        } else {
            _drawAnimal(dc, x, fy, h, z, fur, light, dyingP);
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

    // The animal in full, standing on (x, fy), h pixels tall, with its love meter.
    private function _drawAnimal(dc as Dc, x as Float, fy as Float, h as Float, z as Zombie, fur as Number,
            light as Number, dyingP as Float) as Void {
        var kind = z.kind;
        var phase = z.animPhase;
        var flash = z.hitFlash > 0.0;
        var attacking = z.state == ZState.ATTACK;
        var step = MathUtil.sinDeg(phase * 57.0);
        var bw = h * _bodyMul(kind);
        var bh = h * 0.23;
        var hr = h * 0.24;
        var top = fy - h;
        var outline = _penPx(h * 0.012 + 0.5);

        // Tail behind the body: cats curl it up, the puppy wags it.
        if (kind == ZombieKind.WALKER || kind == ZombieKind.BOSS || kind == ZombieKind.RUNNER) {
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
        if (kind == ZombieKind.BOSS && !flash) {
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
        if (attacking) {
            hcy += hr * 0.1 * (1.0 + MathUtil.sinDeg(phase * 90.0));
        }
        var cat = kind == ZombieKind.WALKER || kind == ZombieKind.BOSS;
        if (cat) {
            _catEar(dc, hx, hcy, hr, -1.0, fur, flash);
            _catEar(dc, hx, hcy, hr, 1.0, fur, flash);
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

        if (kind == ZombieKind.BOSS && !flash) {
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
        if (kind == ZombieKind.WALKER && !flash) {
            // Tabby stripes
            dc.setColor(COL_BROWN, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(hr * 0.08));
            dc.drawLine(hx, hcy - hr * 0.95, hx, hcy - hr * 0.68);
            dc.drawLine(hx - hr * 0.28, hcy - hr * 0.9, hx - hr * 0.22, hcy - hr * 0.66);
            dc.drawLine(hx + hr * 0.28, hcy - hr * 0.9, hx + hr * 0.22, hcy - hr * 0.66);
        }

        _drawFace(dc, hx, hcy, hr, kind, attacking, dyingP > 0.0, phase);

        if (kind == ZombieKind.BOSS) {
            _drawCrownAndCollar(dc, hx, hcy, hr, bw);
        }

        // Love meter for tough animals: a heart fills for each heart they took. Above the head, or on the
        // chest when the animal is so close that its head reaches the compass strip.
        if (z.maxHp > 1 && dyingP == 0.0) {
            var n = z.maxHp;
            var barW = MathUtil.clampF(bw * 2.0, 10.0 * _u, 48.0 * _u);
            var pip = barW / n;
            var py = top - pip * 0.7;
            if (py < _h * 0.25) {
                py = hcy + hr * 1.4;
            }
            var loved = n - z.hp;
            for (var i = 0; i < n; i++) {
                dc.setColor(i < loved ? COL_HOT_PINK : COL_LIGHT, Graphics.COLOR_TRANSPARENT);
                _fillHeart(dc, x - barW / 2.0 + pip * (i + 0.5), py, pip * 0.9);
            }
        }
    }

    // Body half-width, in animal heights.
    private function _bodyMul(kind as Number) as Float {
        if (kind == ZombieKind.RUNNER) {
            return 0.21;
        } else if (kind == ZombieKind.BRUTE) {
            return 0.29;
        } else if (kind == ZombieKind.BOSS) {
            return 0.27;
        }
        return 0.22;
    }

    // A pointed cat ear on side -1 (left) or 1 (right) of the head, with a pink inside.
    private function _catEar(dc as Dc, hx as Float, hcy as Float, hr as Float, side as Float, fur as Number,
            flash as Boolean) as Void {
        var o = hr * 0.1;
        dc.setColor(COL_OUTLINE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[hx + side * (hr * 0.95 + o), hcy - hr * 0.22], [hx + side * hr * 0.8, hcy - hr * 1.32 - o],
            [hx + side * (hr * 0.15 - o), hcy - hr * 0.88]] as Array<Point2D>);
        dc.setColor(fur, Graphics.COLOR_TRANSPARENT);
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

    // The giant cat: a crown and a pink collar with a bell.
    private function _drawCrownAndCollar(dc as Dc, hx as Float, hcy as Float, hr as Float, bw as Float) as Void {
        dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(hx, hcy + hr * 1.0, bw * 0.62, hr * 0.13 + 0.5);
        dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(hx, hcy + hr * 1.12, hr * 0.12 + 0.5);
        dc.fillPolygon([[hx - hr * 0.42, hcy - hr * 0.8], [hx - hr * 0.5, hcy - hr * 1.38], [hx - hr * 0.22, hcy - hr * 1.1],
            [hx, hcy - hr * 1.5], [hx + hr * 0.22, hcy - hr * 1.1], [hx + hr * 0.5, hcy - hr * 1.38],
            [hx + hr * 0.42, hcy - hr * 0.8]] as Array<Point2D>);
        dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(hx, hcy - hr * 0.98, hr * 0.08 + 0.5);
    }

    // ------------------------------------------------------------------
    // Weapon
    // ------------------------------------------------------------------

    // Where the hearts leave the wand.
    private function _tipY() as Float {
        return _h * 0.86 - 28.0 * _u;
    }

    // Hearts in flight: they shrink with the distance, a small one trailing.
    function drawShots(dc as Dc, model as GameModel, heading as Float) as Void {
        var bolts = model.bolts;
        if (bolts.size() == 0) {
            return;
        }
        var sx = _cx;
        var sy = _tipY();
        for (var i = 0; i < bolts.size(); i++) {
            var b = bolts[i];
            var rel = MathUtil.wrapDeg(b.bearing - heading);
            var tx = projectX(rel);
            var ty = groundY(b.targetDist) - bodyHeight(b.targetDist, 1.0) * 0.55;
            var p = b.progress();
            var size = MathUtil.lerp(14.0, 4.0 + 8.0 * depthK(b.targetDist), p) * _u;
            if (p > 0.15) {
                var q = p - 0.15;
                dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
                _fillHeart(dc, MathUtil.lerp(sx, tx, q), MathUtil.lerp(sy, ty, q), size * 0.5);
            }
            var px = MathUtil.lerp(sx, tx, p);
            var py = MathUtil.lerp(sy, ty, p);
            dc.setColor(COL_HOT_PINK, Graphics.COLOR_TRANSPARENT);
            _fillHeart(dc, px, py, size);
            if (size > 8.0) {
                dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(px - size * 0.23, py - size * 0.16, size * 0.07 + 0.5);
            }
        }
    }

    // The heart wand: a candy-striped handle, and a heart at the tip that grows back after each shot.
    function drawWeapon(dc as Dc, model as GameModel) as Void {
        var u = _u;
        var y0 = _h * 0.86;
        if (model.time - model.lastShotTime < 0.12) {
            y0 -= 5.0 * u;   // the wand flicks up
        }
        var frac = model.reloadFraction();
        var bottom = _h + 2.0;
        var topY = y0 - 16.0 * u;

        // Handle
        dc.setColor(COL_PINK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[_cx - 7.0 * u, bottom], [_cx + 7.0 * u, bottom], [_cx + 3.5 * u, topY],
            [_cx - 3.5 * u, topY]] as Array<Point2D>);
        dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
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
        dc.setColor(COL_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx, topY, 4.0 * u);

        // Heart at the tip
        var hs = MathUtil.lerp(6.0, 22.0, frac) * u;
        var hy = topY - hs * 0.42;
        var ready = frac >= 1.0;
        dc.setColor(ready ? COL_HOT_PINK : COL_PINK, Graphics.COLOR_TRANSPARENT);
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
