import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Zombie Shooter FPS art: the zombies, the crates and powers, the crossbow and its bolts. The worlds
// behind them are drawn by Scenery. Drawn with Dc primitives only (no bitmaps), so it adapts to every
// screen size.
class WorldArt extends Scenery {
    const COL_WOOD = 0xAA5500;
    const COL_METAL = 0x555555;
    const COL_ACID = 0x55FF00;
    const COL_ICE = 0x55FFFF;

    // Clothes and skin of each kind in each world, at world * ZombieKind.COUNT + kind
    // (walker, runner, brute, boss, crawler, spitter, bloater).
    const CLOTH = [
        0x0055AA, 0xAA5500, 0x5500AA, 0xAA0000, 0x555555, 0x005555, 0x550055,     // graveyard
        0x555555, 0x0000AA, 0xAA0000, 0xAAAAAA, 0x555500, 0x005555, 0x550055,     // town (the butcher's apron)
        0x555500, 0x005555, 0x550055, 0x00AA55, 0x555500, 0x005500, 0x555555,     // swamp
        0xFFFF55, 0xAAAAAA, 0xFFAA00, 0x555555, 0xAAAAAA, 0xFFFF55, 0xAAAAAA      // lab (hazmat suits, coats)
    ];
    const SKIN = [
        0x55AA55, 0xAAFF55, 0x55AA55, 0xAA5555, 0x55AA55, 0x55AA55, 0x55AA55,
        0x55AA55, 0xAAFF55, 0x55AA55, 0xAA5555, 0x55AA55, 0x55AA55, 0xAAAA55,
        0x55AA00, 0xAAFF55, 0x55AA00, 0x005500, 0x55AA00, 0x55AA00, 0x55AA00,
        0xAAAA55, 0xAAFF55, 0xAAAA55, 0x55FF55, 0xAAAA55, 0xAAAA55, 0xAAFF55
    ];

    private var _skin as Number = 0;
    private var _cloth as Number = 0;

    function initialize() {
        Scenery.initialize();
    }

    // ------------------------------------------------------------------
    // Zombies
    // ------------------------------------------------------------------

    // Draws one zombie standing on (x, feetY), facing the player, h pixels tall.
    // (Older watches accept at most 9 arguments per method, hence the Zombie parameter.)
    function drawZombieFigure(dc as Dc, x as Float, feetY as Float, h as Float, z as Zombie) as Void {
        var kind = z.kind;
        var flash = z.hitFlash > 0.0;
        var dyingP = 0.0;
        if (z.state == ZState.DYING) {
            dyingP = MathUtil.clampF(z.stateTime / Config.DEATH_TIME, 0.0, 1.0);
        }
        if (z.burst && dyingP > 0.0) {
            _drawBurst(dc, x, feetY, h, dyingP);
            return;
        }
        var idx = _world * ZombieKind.COUNT + kind;
        _skin = SKIN[idx] as Number;
        _cloth = CLOTH[idx] as Number;
        if (flash) {
            _skin = COL_WHITE;
            _cloth = COL_WHITE;
        } else if (_frozen && dyingP == 0.0) {
            _skin = 0xAAFFFF;
            _cloth = 0x55AAFF;
        }
        var w = h * _widthMul(kind);

        // Dying zombies sink into the ground: clip everything below the feet.
        var clipped = false;
        var fy = feetY;
        if (dyingP > 0.0) {
            dc.setClip(0, 0, _w, feetY.toNumber());
            clipped = true;
            fy = feetY + h * dyingP;
            if (!flash) {
                _skin = 0x550000;
                _cloth = 0x550000;
            }
        }

        var top = fy - h;
        if (z.state == ZState.ATTACK && !_frozen) {
            x = x + MathUtil.sinDeg(z.animPhase * 57.0) * w * 0.08;
        }

        if (h < 14.0) {
            // Far away: simple silhouette
            dc.setColor(_cloth, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - w * 0.35, top + h * 0.22, w * 0.7, h * 0.78);
            dc.setColor(_skin, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, top + h * 0.12, h * 0.12 < 1.0 ? 1.0 : h * 0.12);
        } else if (kind == ZombieKind.CRAWLER) {
            _drawCrawler(dc, x, fy, h, z);
        } else {
            _drawHumanoid(dc, x, fy, h, z);
        }

        // Health pips for tough zombies
        if (z.maxHp > 1 && dyingP == 0.0 && h >= 14.0) {
            // Bar above the head, kept small and below the compass strip for close zombies.
            var maxHp = z.maxHp;
            var barW = MathUtil.clampF(w * 0.9, 6.0 * _u, 36.0 * _u);
            var pipW = barW / maxHp;
            var pipH = MathUtil.clampF(h * 0.025, 2.0, 4.0 * _u);
            var px = x - barW / 2.0;
            var py = top - pipH * 2.5;
            if (py < _h * 0.25) {
                py = _h * 0.25;
            }
            for (var i = 0; i < maxHp; i++) {
                dc.setColor(i < z.hp ? COL_RED : COL_DIM, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(px + i * pipW, py, pipW * 0.8, pipH);
            }
        }

        if (clipped) {
            dc.clearClip();
        }
    }

    private function _widthMul(kind as Number) as Float {
        if (kind == ZombieKind.RUNNER) {
            return 0.36;
        } else if (kind == ZombieKind.BRUTE) {
            return 0.55;
        } else if (kind == ZombieKind.BOSS) {
            return 0.58;
        } else if (kind == ZombieKind.CRAWLER) {
            return 0.8;
        } else if (kind == ZombieKind.BLOATER) {
            return 0.6;
        }
        return 0.42;
    }

    // A standing zombie: walker, runner, brute, spitter, bloater and the bosses.
    private function _drawHumanoid(dc as Dc, x as Float, fy as Float, h as Float, z as Zombie) as Void {
        var kind = z.kind;
        var phase = _frozen ? 0.0 : z.animPhase;
        var flash = z.hitFlash > 0.0;
        var attacking = z.state == ZState.ATTACK;
        var boss = kind == ZombieKind.BOSS;
        var w = h * _widthMul(kind);
        var top = fy - h;
        var headR = h * (kind == ZombieKind.BLOATER ? 0.085 : 0.10);
        var headCy = top + headR;
        var neckY = top + headR * 2.0;
        var hipY = fy - h * 0.42;
        var swing = MathUtil.sinDeg(phase * 57.0) * w * 0.18;

        // Legs
        dc.setColor(flash ? COL_WHITE : 0x555555, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_penPx(w * 0.2));
        dc.drawLine(x - w * 0.18, hipY, x - w * 0.18 + swing, fy);
        dc.drawLine(x + w * 0.18, hipY, x + w * 0.18 - swing, fy);

        // Torso
        if (kind == ZombieKind.BLOATER) {
            // A huge swollen belly covered with blisters, the shirt torn open
            var by = MathUtil.lerp(neckY, hipY, 0.62);
            var br = w * 0.55;
            dc.setColor(_skin, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, by, br);
            dc.setColor(_cloth, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - w * 0.42, neckY, w * 0.22, by - neckY);
            dc.fillRectangle(x + w * 0.2, neckY, w * 0.22, by - neckY);
            if (!flash) {
                dc.setColor(_frozen ? COL_WHITE : 0xAAAA00, Graphics.COLOR_TRANSPARENT);
                var bl = br * 0.12 + 0.5;
                dc.fillCircle(x - br * 0.35, by - br * 0.2, bl);
                dc.fillCircle(x + br * 0.3, by + br * 0.25, bl * 1.3);
                dc.fillCircle(x + br * 0.05, by - br * 0.55, bl * 0.8);
                dc.fillCircle(x - br * 0.15, by + br * 0.55, bl);
            }
        } else {
            dc.setColor(_cloth, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - w * 0.36, neckY, w * 0.72, hipY - neckY + h * 0.03);
            if (boss && _world == 1 && !flash) {
                // The butcher's apron is stained
                dc.setColor(COL_RED, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x - w * 0.12, neckY + h * 0.12, w * 0.08);
                dc.fillCircle(x + w * 0.15, neckY + h * 0.24, w * 0.06);
            }
        }

        // Arms reaching towards the player
        var armLift = attacking ? -h * 0.06 + MathUtil.sinDeg(phase * 90.0) * h * 0.05 : 0.0;
        var shoulderY = neckY + h * 0.04;
        var handY = shoulderY + h * 0.10 + armLift + swing * 0.2;
        var lhX = x - w * 0.56;
        var rhX = x + w * 0.56;
        var rhY = handY - swing * 0.3;
        if (boss) {
            _drawBossTool(dc, lhX, rhX, handY, rhY, h);
        }
        dc.setColor(_skin, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_penPx(w * 0.16));
        dc.drawLine(x - w * 0.34, shoulderY, lhX, handY);
        dc.drawLine(x + w * 0.34, shoulderY, rhX, rhY);
        dc.fillCircle(lhX, handY, w * 0.1);
        dc.fillCircle(rhX, rhY, w * 0.1);

        // Head
        var tilt = MathUtil.sinDeg(phase * 30.0) * headR * 0.25;
        var hx = x + tilt;
        var windup = z.windup();
        if (kind == ZombieKind.SPITTER) {
            // Swollen throat, glowing while it gathers its acid
            dc.setColor(windup > 0.0 && !flash ? COL_ACID : 0x55AA00, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, neckY + headR * 0.2, headR * (0.6 + 0.4 * windup));
            dc.setColor(_skin, Graphics.COLOR_TRANSPARENT);
            headCy -= headR * 0.3 * windup;   // head thrown back
        }
        dc.fillCircle(hx, headCy, headR);
        if (boss && !flash) {
            _drawBossHead(dc, hx, headCy, headR);
        }

        // Eyes and mouth
        if (!flash) {
            var eyeR = headR * 0.2 < 1.0 ? 1.0 : headR * 0.2;
            dc.setColor(boss && _world == 3 ? COL_ACID : COL_RED, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(hx - headR * 0.4, headCy - headR * 0.1, eyeR);
            dc.fillCircle(hx + headR * 0.4, headCy - headR * 0.1, eyeR);
            if (windup > 0.0) {
                dc.setColor(COL_ACID, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(hx, headCy + headR * 0.5, headR * (0.2 + 0.3 * windup));
            } else {
                dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
                var mouthH = attacking ? headR * 0.35 : headR * 0.15;
                dc.fillRectangle(hx - headR * 0.4, headCy + headR * 0.4, headR * 0.8, mouthH < 1.0 ? 1.0 : mouthH);
            }
        }
    }

    // What each boss holds: the gravedigger's shovel, the butcher's cleaver, moss hanging from the
    // swamp king's arms. Patient Zero holds nothing.
    private function _drawBossTool(dc as Dc, lhX as Float, rhX as Float, lhY as Float, rhY as Float, h as Float) as Void {
        if (_world == 0) {
            dc.setColor(COL_WOOD, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(h * 0.025));
            dc.drawLine(lhX, lhY + h * 0.12, lhX, lhY - h * 0.3);
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[lhX - h * 0.05, lhY + h * 0.1], [lhX + h * 0.05, lhY + h * 0.1], [lhX + h * 0.04, lhY + h * 0.24],
                [lhX, lhY + h * 0.28], [lhX - h * 0.04, lhY + h * 0.24]] as Array<Point2D>);
        } else if (_world == 1) {
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(rhX - h * 0.02, rhY - h * 0.2, h * 0.11, h * 0.12);
            dc.setColor(COL_WOOD, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(rhX - h * 0.01, rhY - h * 0.08, h * 0.03, h * 0.08);
        } else if (_world == 2) {
            dc.setColor(0x00AA00, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(h * 0.012));
            dc.drawLine(lhX - h * 0.03, lhY, lhX - h * 0.04, lhY + h * 0.14);
            dc.drawLine(lhX + h * 0.02, lhY, lhX + h * 0.02, lhY + h * 0.1);
            dc.drawLine(rhX - h * 0.02, rhY, rhX - h * 0.02, rhY + h * 0.12);
            dc.drawLine(rhX + h * 0.03, rhY, rhX + h * 0.04, rhY + h * 0.08);
        }
    }

    // The bosses' heads: hat, bald with a cleaver scar, crown of reeds, glowing stitches.
    private function _drawBossHead(dc as Dc, hx as Float, cy as Float, r as Float) as Void {
        if (_world == 0) {
            dc.setColor(COL_DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(hx - r * 1.5, cy - r * 0.8, r * 3.0, r * 0.3);
            dc.fillRectangle(hx - r * 0.8, cy - r * 1.7, r * 1.6, r * 1.0);
        } else if (_world == 1) {
            dc.setColor(0x550000, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(r * 0.12));
            dc.drawLine(hx - r * 0.6, cy - r * 0.7, hx + r * 0.2, cy - r * 0.2);
        } else if (_world == 2) {
            dc.setColor(0xAAAA00, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[hx - r * 0.9, cy - r * 0.5], [hx - r * 0.8, cy - r * 1.5], [hx - r * 0.35, cy - r * 0.95],
                [hx, cy - r * 1.75], [hx + r * 0.35, cy - r * 0.95], [hx + r * 0.8, cy - r * 1.5],
                [hx + r * 0.9, cy - r * 0.5]] as Array<Point2D>);
        } else {
            dc.setColor(COL_ACID, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawCircle(hx, cy, r * 1.25);
            dc.setColor(0x005500, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(hx - r * 0.7, cy - r * 0.55, hx + r * 0.7, cy - r * 0.55);
            for (var k = -2; k <= 2; k++) {
                dc.drawLine(hx + k * r * 0.28, cy - r * 0.7, hx + k * r * 0.28, cy - r * 0.4);
            }
        }
    }

    // A zombie without legs, dragging itself on its arms.
    private function _drawCrawler(dc as Dc, x as Float, fy as Float, h as Float, z as Zombie) as Void {
        var phase = _frozen ? 0.0 : z.animPhase;
        var w = h * _widthMul(z.kind);
        var swing = MathUtil.sinDeg(phase * 80.0);
        var bodyCy = fy - h * 0.36;

        dc.setColor(_cloth, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, bodyCy, w * 0.42, h * 0.24);

        // Arms pulling on the ground, one after the other
        var sy = bodyCy - h * 0.08;
        dc.setColor(_skin, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_penPx(w * 0.12));
        var lhY = fy - (swing > 0.0 ? swing : 0.0) * h * 0.25;
        var rhY = fy - (swing < 0.0 ? -swing : 0.0) * h * 0.25;
        dc.drawLine(x - w * 0.3, sy, x - w * 0.62, lhY);
        dc.drawLine(x + w * 0.3, sy, x + w * 0.62, rhY);
        dc.fillCircle(x - w * 0.62, lhY, w * 0.08);
        dc.fillCircle(x + w * 0.62, rhY, w * 0.08);

        // Head, low and in front
        var headR = h * 0.2;
        var hx = x + MathUtil.sinDeg(phase * 30.0) * headR * 0.2;
        var hy = fy - h * 0.6;
        dc.fillCircle(hx, hy, headR);
        if (z.hitFlash <= 0.0) {
            var eyeR = headR * 0.2 < 1.0 ? 1.0 : headR * 0.2;
            dc.setColor(COL_RED, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(hx - headR * 0.4, hy - headR * 0.1, eyeR);
            dc.fillCircle(hx + headR * 0.4, hy - headR * 0.1, eyeR);
            dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
            var mouthH = z.state == ZState.ATTACK ? headR * 0.35 : headR * 0.15;
            dc.fillRectangle(hx - headR * 0.4, hy + headR * 0.4, headR * 0.8, mouthH < 1.0 ? 1.0 : mouthH);
        }
    }

    // A bloater bursting: a green cloud, drops flying out, a puddle left on the ground.
    private function _drawBurst(dc as Dc, x as Float, feetY as Float, h as Float, p as Float) as Void {
        var cy = feetY - h * 0.45;
        dc.setColor(0x005500, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x, feetY, h * 0.3 * (0.6 + p), h * 0.04 + 1.0);
        if (p < 0.45) {
            dc.setColor(0x55AA00, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, cy, h * 0.3 * (1.0 - p * 2.0) + 1.0);
        }
        var r = h * (0.2 + 0.5 * p);
        var d = h * 0.05 * (1.0 - p * 0.6) + 1.0;
        dc.setColor(p < 0.5 ? COL_ACID : 0x55AA00, Graphics.COLOR_TRANSPARENT);
        for (var k = 0; k < 8; k++) {
            var a = k * 45.0 + 22.0;
            dc.fillCircle(x + MathUtil.cosDeg(a) * r, cy + MathUtil.sinDeg(a) * r * 0.8 + p * p * h * 0.35, d);
        }
    }

    // ------------------------------------------------------------------
    // Crates, powers, spit
    // ------------------------------------------------------------------

    // A wooden crate standing on (x, groundY), with the icon of what is inside and a blinking light; h is
    // the height of a zombie at that distance. Collected: the icon jumps out and grows.
    function drawPickup(dc as Dc, x as Float, groundY as Float, h as Float, p as Pickup, time as Float) as Void {
        var s = h * 0.32;
        if (p.isCollected()) {
            var k = p.collectTime / Config.PICKUP_COLLECT_TIME;
            drawPowerIcon(dc, x, groundY - s * 0.5 - k * h * 0.5, s * (0.45 + 0.4 * k) + 2.0, p.kind);
            return;
        }
        if (p.life < Config.PICKUP_BLINK && ((p.life * 8.0).toNumber() % 2) == 0) {
            return;
        }
        var top = groundY - s;
        dc.setColor(COL_WOOD, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - s / 2.0, top, s, s);
        dc.setColor(0x550000, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_penPx(s * 0.06));
        dc.drawRectangle(x - s / 2.0, top, s, s);
        if (s >= 12.0) {
            dc.drawLine(x - s / 2.0, top + s * 0.18, x + s / 2.0, top + s * 0.18);
            dc.drawLine(x - s / 2.0, top + s * 0.82, x + s / 2.0, top + s * 0.82);
            dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, top + s * 0.5, s * 0.3);
            drawPowerIcon(dc, x, top + s * 0.5, s * 0.24, p.kind);
        }
        var on = ((time * 4.0).toNumber() % 2) == 0;
        dc.setColor(on ? COL_YELLOW : 0xAA5500, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, top - s * 0.06, s * 0.08 + 1.0);
        if (on && s >= 10.0) {
            dc.setPenWidth(1);
            dc.drawLine(x - s * 0.3, top - s * 0.15, x - s * 0.15, top - s * 0.1);
            dc.drawLine(x + s * 0.3, top - s * 0.15, x + s * 0.15, top - s * 0.1);
            dc.drawLine(x, top - s * 0.35, x, top - s * 0.2);
        }
    }

    // The icon of a crate's content (PickupKind), r pixels around (x, y): first aid, scrap gear, bomb,
    // snowflake, lightning, shield.
    function drawPowerIcon(dc as Dc, x as Float, y as Float, r as Float, kind as Number) as Void {
        if (r < 2.0) {
            r = 2.0;
        }
        if (kind == PickupKind.HEAL) {
            var a = r * 0.3;
            dc.setColor(COL_RED, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - a, y - r * 0.85, a * 2.0, r * 1.7);
            dc.fillRectangle(x - r * 0.85, y - a, r * 1.7, a * 2.0);
        } else if (kind == PickupKind.SCRAP) {
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            for (var k = 0; k < 6; k++) {
                dc.fillCircle(x + MathUtil.cosDeg(k * 60.0) * r * 0.72, y + MathUtil.sinDeg(k * 60.0) * r * 0.72, r * 0.22);
            }
            dc.fillCircle(x, y, r * 0.66);
            dc.setColor(COL_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, r * 0.25);
        } else if (kind == PickupKind.BOMB) {
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - r * 0.1, y + r * 0.15, r * 0.7);
            dc.setColor(COL_DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x - r * 0.05, y + r * 0.2, r * 0.6);
            dc.setColor(COL_WOOD, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(r * 0.15));
            dc.drawLine(x + r * 0.3, y - r * 0.35, x + r * 0.55, y - r * 0.7);
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + r * 0.6, y - r * 0.78, r * 0.2);
        } else if (kind == PickupKind.FREEZE) {
            dc.setColor(COL_ICE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(r * 0.18));
            for (var k = 0; k < 3; k++) {
                var c = MathUtil.cosDeg(k * 60.0 + 90.0) * r * 0.9;
                var s = MathUtil.sinDeg(k * 60.0 + 90.0) * r * 0.9;
                dc.drawLine(x - c, y - s, x + c, y + s);
            }
            dc.fillCircle(x, y, r * 0.2);
        } else if (kind == PickupKind.RAPID) {
            dc.setColor(COL_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x + r * 0.25, y - r * 0.95], [x - r * 0.5, y + r * 0.12], [x - r * 0.02, y + r * 0.12],
                [x - r * 0.25, y + r * 0.95], [x + r * 0.5, y - r * 0.12], [x + r * 0.02, y - r * 0.12]] as Array<Point2D>);
        } else if (kind == PickupKind.SHIELD) {
            dc.setColor(0x00AAFF, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - r * 0.72, y - r * 0.8], [x + r * 0.72, y - r * 0.8], [x + r * 0.72, y],
                [x, y + r * 0.92], [x - r * 0.72, y]] as Array<Point2D>);
            dc.setColor(COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_penPx(r * 0.12));
            dc.drawLine(x, y - r * 0.6, x, y + r * 0.6);
        }
    }

    // A spitter's acid blob flying at the player, size pixels wide.
    function drawSpit(dc as Dc, x as Float, y as Float, size as Float) as Void {
        dc.setColor(0x55AA00, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, size);
        dc.fillCircle(x + size * 0.6, y + size * 0.75, size * 0.3);
        dc.setColor(COL_ACID, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - size * 0.15, y - size * 0.15, size * 0.7);
        dc.setColor(0xAAFFAA, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - size * 0.35, y - size * 0.35, size * 0.18 + 0.5);
    }

    // ------------------------------------------------------------------
    // Weapon
    // ------------------------------------------------------------------

    private function _boltTipY() as Float {
        return _h * 0.86 - 36.0 * _u;
    }

    // Crossbow bolts in flight: red-headed and thicker when heavy, glowing when piercing.
    function drawShots(dc as Dc, model as GameModel, heading as Float) as Void {
        var bolts = model.bolts;
        if (bolts.size() == 0) {
            return;
        }
        var sx = _cx;
        var sy = _boltTipY();
        var shaft = model.upgrades[Adventure.UP_PIERCE] > 0 ? COL_ICE : COL_MOON;
        for (var i = 0; i < bolts.size(); i++) {
            var b = bolts[i];
            var rel = MathUtil.wrapDeg(b.bearing - heading);
            var tx = projectX(rel);
            var bh = bodyHeight(b.targetDist, 1.0);
            var ty = groundY(b.targetDist) - bh * (b.pickup != null ? 0.16 : 0.55);
            var p = b.progress();
            var px = MathUtil.lerp(sx, tx, p);
            var py = MathUtil.lerp(sy, ty, p);
            var dx = tx - sx;
            var dy = ty - sy;
            var len = Math.sqrt(dx * dx + dy * dy).toFloat();
            if (len < 1.0) {
                continue;
            }
            var heavy = b.damage > 1;
            var l = MathUtil.lerp(26.0, 4.0, p) * _u;
            dc.setColor(shaft, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen((heavy ? 3.0 : 2.0) - p));
            dc.drawLine(px, py, px - dx / len * l, py - dy / len * l);
            if (heavy) {
                dc.setColor(COL_RED, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(px, py, MathUtil.lerp(2.5, 1.0, p) * _u + 0.5);
            }
        }
    }

    // The crossbow at the bottom of the screen, with the look of its upgrades: a crank for the quick
    // reload, side bolts for the spread shot, a glowing bolt when piercing, a red head when the next bolt
    // is heavy.
    function drawWeapon(dc as Dc, model as GameModel) as Void {
        var u = _u;
        var y0 = _h * 0.86;
        if (model.time - model.lastShotTime < 0.12) {
            y0 += 4.0 * u;   // recoil
        }
        var frac = model.reloadFraction();
        var ups = model.upgrades;

        // Stock
        dc.setColor(COL_WOOD, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[_cx - 11.0 * u, _h + 2.0], [_cx + 11.0 * u, _h + 2.0], [_cx + 6.0 * u, y0 - 20.0 * u],
            [_cx - 6.0 * u, y0 - 20.0 * u]] as Array<Point2D>);
        dc.setColor(0x550000, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(_cx - 1.5 * u, y0 - 20.0 * u, 3.0 * u, 22.0 * u);

        // Crank of the quick reload, turning while reloading
        if (ups[Adventure.UP_RELOAD] > 0) {
            var kx = _cx + 10.0 * u;
            var ky = y0 - 2.0 * u;
            var a = frac * 720.0;
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(kx, ky, 3.0 * u);
            dc.setPenWidth(_pen(2.0));
            dc.drawLine(kx, ky, kx + MathUtil.cosDeg(a) * 7.0 * u, ky + MathUtil.sinDeg(a) * 7.0 * u);
        }

        // Limbs (the bow), a shallow V at the front of the stock
        var tipX = 40.0 * u;
        var tipY = y0 - 6.0 * u;
        var midY = y0 - 18.0 * u;
        dc.setColor(COL_METAL, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_pen(4.0));
        dc.drawLine(_cx - tipX, tipY, _cx, midY);
        dc.drawLine(_cx, midY, _cx + tipX, tipY);

        // String: pulled back when loaded, straight just after a shot; blue while the rapid power runs
        var nockY = MathUtil.lerp(tipY, y0 + 6.0 * u, frac);
        dc.setColor(model.rapidTime > 0.0 ? COL_ICE : COL_LIGHT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(_pen(model.rapidTime > 0.0 ? 2.0 : 1.0));
        dc.drawLine(_cx - tipX, tipY, _cx, nockY);
        dc.drawLine(_cx, nockY, _cx + tipX, tipY);

        // Loaded bolt slides in during the end of the reload
        if (frac > 0.5) {
            var slide = (1.0 - (frac - 0.5) * 2.0) * 18.0 * u;
            var bTop = y0 - 30.0 * u + slide;
            var bBottom = nockY + slide;
            var spread = ups[Adventure.UP_SPREAD];
            dc.setColor(COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.5));
            for (var k = 1; k <= spread; k++) {
                var o = 7.0 * u * k;
                dc.drawLine(_cx - o * 0.5, bBottom, _cx - o, bTop + 4.0 * u);
                dc.drawLine(_cx + o * 0.5, bBottom, _cx + o, bTop + 4.0 * u);
            }
            dc.setColor(ups[Adventure.UP_PIERCE] > 0 ? COL_ICE : COL_LIGHT, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(2.0));
            dc.drawLine(_cx, bBottom, _cx, bTop);
            var heavy = model.nextShotHeavy();
            var hw = (heavy ? 4.5 : 3.0) * u;
            dc.setColor(heavy ? COL_RED : COL_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[_cx, bTop - 6.0 * u - (heavy ? 2.0 * u : 0.0)], [_cx - hw, bTop + 1.0], [_cx + hw, bTop + 1.0]] as Array<Point2D>);
            dc.setColor(COL_RED, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(_pen(1.0));
            dc.drawLine(_cx, bBottom - 2.0 * u, _cx - 3.0 * u, bBottom + 2.0 * u);
            dc.drawLine(_cx, bBottom - 2.0 * u, _cx + 3.0 * u, bBottom + 2.0 * u);
        }
    }
}
