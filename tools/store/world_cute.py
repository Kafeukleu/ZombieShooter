"""Lick Attack!'s world drawn in Python, for its store art (hero, cover, icons): a port of
cute/source/WorldArt.mc, with the same shapes, proportions and 64-colour palette, on world.py's Scene
(projection, anti-aliasing).

Angles are in degrees, bearings clockwise from north; distances in the game's units (2.0 is the attack
distance, where an animal of scale 1 is as tall as 0.72 of the screen). Garmin arcs turn counter-clockwise
from 3 o'clock, Pillow's clockwise: a Garmin arc from a to b is a Pillow arc from -b to -a."""
from PIL import ImageDraw

from world import Scene, cos_d, sin_d, wrap

BLACK = (0, 0, 0)
WHITE = (255, 255, 255)
LIGHT = (170, 170, 170)
ORANGE = (255, 170, 0)
YELLOW = (255, 255, 0)
SKY = (85, 170, 255)
SKY_LOW = (170, 255, 255)
GRASS = (85, 170, 0)
GRASS_DARK = (0, 170, 0)
LEAF = (0, 170, 0)
SUN = (255, 255, 85)
SUN_RAY = (255, 170, 0)
PINK = (255, 85, 170)
HOT_PINK = (255, 0, 85)
PALE_PINK = (255, 170, 255)
BLUSH = (255, 170, 170)
OUTLINE = (85, 0, 0)
BROWN = (170, 85, 0)
CREAM = (255, 255, 170)
TAN = (255, 170, 85)
NAVY = (0, 0, 170)             # Theme.CROSSHAIR
PURPLE = (85, 0, 85)           # Theme.RESULT_BG
RAINBOW_BANDS = [(255, 0, 0), (255, 170, 0), (255, 255, 0), (85, 255, 0), (0, 170, 255), (170, 85, 255)]

KITTEN, PUPPY, BEAR, BIG_CAT = range(4)     # ZombieKind WALKER, RUNNER, BRUTE, BOSS
SCALE = {KITTEN: 1.0, PUPPY: 0.85, BEAR: 1.3, BIG_CAT: 1.7}
MAX_HP = {KITTEN: 1, PUPPY: 1, BEAR: 3, BIG_CAT: 8}
# fur, lighter parts, body width (in heights)
KINDS = {
    KITTEN: (TAN, CREAM, 0.22),
    PUPPY: (CREAM, WHITE, 0.21),
    BEAR: (BROWN, TAN, 0.29),
    BIG_CAT: (WHITE, WHITE, 0.27),
}

# The game's world (WorldArt.initialize): props (bearing, 0 tree / 1 tulip / 2 cottage), clouds (bearing,
# y in per mille of the screen height, size in per mille), flowers (bearing, distance).
GAME_PROPS = [(15, 0), (48, 1), (62, 0), (95, 2), (140, 0), (175, 1), (190, 1), (228, 0), (262, 2), (290, 0),
              (318, 1), (335, 0)]
GAME_CLOUDS = [(8, 300, 34), (52, 250, 26), (84, 330, 30), (132, 280, 38), (176, 240, 26), (212, 320, 34),
               (256, 260, 30), (298, 310, 38), (338, 250, 26)]
GAME_FLOWERS = [(b, d / 10.0) for b, d in [
    (10, 40), (37, 90), (70, 55), (99, 130), (124, 35), (151, 75), (168, 110), (197, 45), (222, 95), (245, 60),
    (271, 120), (296, 40), (312, 85), (341, 55), (355, 140), (83, 30)]]
GAME_SUN = 120.0
GAME_RAINBOW = 40.0


class Animal:
    def __init__(self, kind, bearing, dist, phase=0.0, attacking=False, hp=None):
        self.kind, self.bearing, self.dist = kind, bearing, dist
        self.phase = phase              # walk / lick animation (the game's animPhase)
        self.attacking = attacking
        self.hp = MAX_HP[kind] if hp is None else hp
        self.flash = False              # hit by a heart: pale pink
        self.dying = 0.0                # 0..1: won over, shrinking away under a rising heart
        self.appear = 1.0               # 0..1: popping up (store art only)


class CuteScene(Scene):
    def pen(self, px):
        return int(max(self.ss, px))

    @staticmethod
    def ellipse(d, x, y, a, b, fill=None, outline=None, width=1):
        d.ellipse((x - a, y - b, x + a, y + b), fill=fill, outline=outline, width=width)

    @staticmethod
    def arc(d, x, y, r, a, b, fill, width):
        """Garmin drawArc(x, y, r, ARC_COUNTER_CLOCKWISE, a, b)."""
        d.arc((x - r, y - r, x + r, y + r), -b, -a, fill=fill, width=width)

    def heart(self, d, x, y, s, fill):
        """WorldArt._fillHeart: a heart centred on (x, y), s pixels wide."""
        if s < 4 * self.ss:
            self.circle(d, x, y, max(self.ss, s * 0.5), fill)
            return
        r = s * 0.27
        self.circle(d, x - s * 0.23, y - s * 0.12, r, fill)
        self.circle(d, x + s * 0.23, y - s * 0.12, r, fill)
        d.polygon(((x - s * 0.49, y - s * 0.04), (x + s * 0.49, y - s * 0.04), (x, y + s * 0.45)), fill=fill)

    # ---- world (WorldArt.drawBackground)

    def background(self, img, heading, clouds=(), props=(), flowers=(), sun=None, sun_r=None, rainbow=None):
        """clouds: (bearing, y per mille of vh from the top of the game screen, size per mille of vh);
        props: (bearing, 0 tree / 1 tulip / 2 cottage); flowers: (bearing, distance); sun, rainbow: bearings."""
        d = ImageDraw.Draw(img)
        W, hz, vh = self.W, self.hz, self.vh
        half = self.fov / 2.0
        d.rectangle((0, 0, W, hz), fill=SKY)
        d.rectangle((0, hz - vh * 0.16, W, hz), fill=SKY_LOW)
        if rainbow is not None:
            rr = vh * 0.17
            x = self.px(wrap(rainbow - heading))
            b = rr * 0.09
            for i, col in enumerate(RAINBOW_BANDS):
                ri = rr - b * (i + 0.5)
                self.arc(d, x, hz, ri, 0, 180, col, int(b + self.ss))
        if sun is not None:
            r = sun_r if sun_r is not None else min(self.W, vh) * 0.05
            self.sun(d, self.px(wrap(sun - heading)), hz - vh * 0.23, r)
        for b, y, size in clouds:
            rel = wrap(b - heading)
            if abs(rel) < half + 8:
                cs = vh * size / 1000.0
                cx, cy = self.px(rel), hz - vh * (0.5 - y / 1000.0)
                self.circle(d, cx - cs * 0.9, cy, cs * 0.55, WHITE)
                self.circle(d, cx, cy - cs * 0.3, cs * 0.75, WHITE)
                self.circle(d, cx + cs * 0.9, cy, cs * 0.55, WHITE)
                d.rectangle((cx - cs * 0.9, cy, cx + cs * 0.9, cy + cs * 0.55), fill=WHITE)
        for b, kind in props:
            rel = wrap(b - heading)
            if abs(rel) < half + 6:
                self._prop(d, self.px(rel), hz, kind)
        d.rectangle((0, hz, W, self.H), fill=GRASS)
        for y in (hz, self.ground_y(9.0), self.ground_y(4.5)):
            d.line((0, y, W, y), fill=GRASS_DARK, width=max(1, self.ss))
        for t, (b, dist) in enumerate(flowers):
            rel = wrap(b - heading)
            if abs(rel) < half + 3:
                petal = (WHITE, PINK, YELLOW)[t % 3]
                self.flower(d, self.px(rel), self.ground_y(dist), 8.0 * self.u * self.depth_k(dist), petal)

    def sun(self, d, x, y, r):
        for a in range(0, 360, 45):
            c, s = cos_d(a), sin_d(a)
            self.line(d, (x + c * r * 1.3, y + s * r * 1.3), (x + c * r * 1.7, y + s * r * 1.7), self.u * 2, SUN_RAY)
        self.circle(d, x, y, r, SUN)
        e = max(self.ss, r * 0.1)
        self.circle(d, x - r * 0.32, y - r * 0.12, e, BROWN)
        self.circle(d, x + r * 0.32, y - r * 0.12, e, BROWN)
        self.arc(d, x, y + r * 0.05, r * 0.4, 200, 340, BROWN, self.pen(self.u))

    def _prop(self, d, x, hz, kind):
        vh = self.vh
        if kind == 0:   # round tree
            th = vh * 0.085
            d.rectangle((x - th * 0.07, hz - th * 0.5, x + th * 0.07, hz), fill=BROWN)
            self.circle(d, x, hz - th * 0.72, th * 0.32, LEAF)
            self.circle(d, x - th * 0.22, hz - th * 0.52, th * 0.22, LEAF)
            self.circle(d, x + th * 0.22, hz - th * 0.52, th * 0.22, LEAF)
            f = max(self.ss, th * 0.05)
            self.circle(d, x - th * 0.12, hz - th * 0.8, f, HOT_PINK)
            self.circle(d, x + th * 0.18, hz - th * 0.62, f, HOT_PINK)
        elif kind == 1:  # tulip
            g = vh * 0.035
            d.line(((x, hz), (x, hz - g)), fill=LEAF, width=self.pen(self.u * 1.5))
            d.polygon(((x - g * 0.32, hz - g), (x - g * 0.36, hz - g * 1.55), (x - g * 0.12, hz - g * 1.3),
                       (x, hz - g * 1.6), (x + g * 0.12, hz - g * 1.3), (x + g * 0.36, hz - g * 1.55),
                       (x + g * 0.32, hz - g), (x, hz - g * 0.85)), fill=PINK)
        else:            # cottage
            hw, hh = vh * 0.04, vh * 0.045
            d.rectangle((x - hw, hz - hh, x + hw, hz), fill=WHITE)
            d.polygon(((x - hw * 1.25, hz - hh), (x, hz - hh * 1.85), (x + hw * 1.25, hz - hh)), fill=PINK)
            d.rectangle((x + hw * 0.2, hz - hh * 0.6, x + hw * 0.65, hz), fill=BROWN)
            self.heart(d, x - hw * 0.45, hz - hh * 0.55, hw * 0.65, HOT_PINK)

    def flower(self, d, x, y, s, petal):
        cy = y - s
        if s < 2.5 * self.ss:
            self.circle(d, x, cy, self.ss, petal)
            return
        pr = s * 0.42
        for dx, dy in ((-0.55, 0), (0.55, 0), (0, -0.55), (0, 0.55)):
            self.circle(d, x + dx * s, cy + dy * s, pr, petal)
        self.circle(d, x, cy, s * 0.32, ORANGE)

    # ---- animals (WorldArt.drawZombieFigure)

    def animal_at(self, img, a, heading):
        rel = wrap(a.bearing - heading)
        h = self.body_h(a.dist, SCALE[a.kind])
        self.figure(img, self.px(rel), self.ground_y(a.dist), h, a)

    def figure(self, img, x, feet_y, h, a):
        """One animal standing on (x, feet_y), h pixels tall (of the canvas)."""
        d = ImageDraw.Draw(img)
        kind, ph = a.kind, a.phase
        full_h = h
        if a.dying > 0:
            h *= 1.0 - 0.6 * a.dying
        h *= a.appear
        if h < self.ss:
            return
        fur, light, body_mul = KINDS[kind]
        if a.flash:
            fur = light = PALE_PINK
        step = sin_d(ph * 57.0)
        bw, bh, hr = h * body_mul, h * 0.23, h * 0.24
        self.ellipse(d, x, feet_y, bw * 1.15 + self.ss, h * 0.035 + self.ss, fill=GRASS_DARK)
        fy = feet_y - abs(step) * h * (0.08 if kind == PUPPY else 0.02)
        top = fy - h
        ol = self.pen(h * 0.012 + 0.5 * self.ss)

        # tail
        if kind in (KITTEN, BIG_CAT, PUPPY):
            wag = (sin_d(ph * 171.0) if kind == PUPPY else step) * h * 0.05
            tx, ty = x + bw * 1.15 + wag, fy - h * (0.3 if kind == PUPPY else 0.42)
            base = (x + bw * 0.6, fy - h * 0.12)
            self.line(d, base, (tx, ty), max(self.ss, h * 0.07) + ol * 2, OUTLINE)
            self.line(d, base, (tx, ty), max(self.ss, h * 0.07), fur)
            self.circle(d, tx, ty, h * 0.035, fur)

        # body and belly
        bcy = fy - bh
        self.ellipse(d, x, bcy, bw, bh, fill=fur, outline=OUTLINE, width=ol)
        self.ellipse(d, x, bcy + bh * 0.15, bw * 0.55, bh * 0.65, fill=light)
        if kind == BIG_CAT and not a.flash:
            self.ellipse(d, x - bw * 0.55, bcy - bh * 0.1, bw * 0.3, bh * 0.4, fill=LIGHT)

        # paws
        pr = h * 0.065
        lp = fy - pr - max(step, 0.0) * h * 0.04
        rp = fy - pr - max(-step, 0.0) * h * 0.04
        for px, py in ((x - bw * 0.5, lp), (x + bw * 0.5, rp)):
            self.ellipse(d, px, py, pr, pr, fill=light, outline=OUTLINE, width=ol)

        # head
        hx = x + sin_d(ph * 30.0) * hr * 0.15
        hcy = top + h * 0.08 + hr
        if a.attacking:
            hcy += hr * 0.1 * (1.0 + sin_d(ph * 90.0))
        cat = kind in (KITTEN, BIG_CAT)
        if cat:
            for s in (-1, 1):
                self.cat_ear(d, hx, hcy, hr, s, fur, a.flash)
        elif kind == BEAR:
            for s in (-1, 1):
                ex, ey = hx + s * hr * 0.75, hcy - hr * 0.72
                self.circle(d, ex, ey, hr * 0.34 + ol, OUTLINE)
                self.circle(d, ex, ey, hr * 0.34, fur)
                self.circle(d, ex, ey, hr * 0.17, light)
        self.ellipse(d, hx, hcy, hr, hr, fill=fur, outline=OUTLINE, width=ol)
        if kind == BIG_CAT and not a.flash:
            self.ellipse(d, hx - hr * 0.48, hcy - hr * 0.38, hr * 0.36, hr * 0.28, fill=LIGHT)
        if kind in (PUPPY, BEAR):
            muzzle = WHITE if kind == PUPPY and not a.flash else light
            self.ellipse(d, hx, hcy + hr * 0.38, hr * 0.42, hr * 0.3, fill=muzzle)
        if kind == PUPPY:
            flop = step * hr * 0.08
            ear = PALE_PINK if a.flash else BROWN
            self.ellipse(d, hx - hr * 0.92, hcy + hr * 0.05 + flop, hr * 0.28, hr * 0.55, fill=ear)
            self.ellipse(d, hx + hr * 0.92, hcy + hr * 0.05 - flop, hr * 0.28, hr * 0.55, fill=ear)
        if kind == KITTEN and not a.flash:
            w = self.pen(hr * 0.08)
            d.line(((hx, hcy - hr * 0.95), (hx, hcy - hr * 0.68)), fill=BROWN, width=w)
            d.line(((hx - hr * 0.28, hcy - hr * 0.9), (hx - hr * 0.22, hcy - hr * 0.66)), fill=BROWN, width=w)
            d.line(((hx + hr * 0.28, hcy - hr * 0.9), (hx + hr * 0.22, hcy - hr * 0.66)), fill=BROWN, width=w)

        self.face(d, hx, hcy, hr, kind, a.attacking, a.dying > 0, ph)
        if kind == BIG_CAT:
            self.crown_and_collar(d, hx, hcy, hr, bw)

        # love meter
        n = MAX_HP[kind]
        if n > 1 and a.dying == 0 and a.appear >= 1:
            bar_w = min(max(bw * 2.0, 10 * self.u), 48 * self.u)
            pip = bar_w / n
            py = top - pip * 0.7
            loved = n - a.hp
            for i in range(n):
                self.heart(d, x - bar_w / 2 + pip * (i + 0.5), py, pip * 0.9, HOT_PINK if i < loved else LIGHT)

        # won over: a big heart rises
        if a.dying > 0:
            hs = full_h * (0.22 + 0.12 * a.dying)
            y = feet_y - full_h * (0.95 + 0.3 * a.dying)
            self.heart(d, x, y, hs, HOT_PINK)
            self.circle(d, x - hs * 0.24, y - hs * 0.16, hs * 0.07 + 0.5 * self.ss, WHITE)

    def cat_ear(self, d, hx, hcy, hr, side, fur, flash):
        o = hr * 0.1
        d.polygon(((hx + side * (hr * 0.95 + o), hcy - hr * 0.22), (hx + side * hr * 0.8, hcy - hr * 1.32 - o),
                   (hx + side * (hr * 0.15 - o), hcy - hr * 0.88)), fill=OUTLINE)
        d.polygon(((hx + side * hr * 0.92, hcy - hr * 0.25), (hx + side * hr * 0.8, hcy - hr * 1.28),
                   (hx + side * hr * 0.18, hcy - hr * 0.88)), fill=fur)
        if not flash:
            d.polygon(((hx + side * hr * 0.78, hcy - hr * 0.45), (hx + side * hr * 0.74, hcy - hr * 1.05),
                       (hx + side * hr * 0.4, hcy - hr * 0.8)), fill=BLUSH)

    def face(self, d, hx, hcy, hr, kind, attacking, happy, ph):
        cat = kind in (KITTEN, BIG_CAT)
        ey, ex = hcy - hr * 0.02, hr * 0.4
        er = max(self.ss, hr * 0.17)
        for s in (-1, 1):
            self.ellipse(d, hx + s * hr * 0.62, hcy + hr * 0.3, hr * 0.17, hr * 0.1 + 0.5 * self.ss,
                         fill=PINK if happy else BLUSH)
        if happy:
            for s in (-1, 1):
                self.arc(d, hx + s * ex, ey + er * 0.4, er, 20, 160, BLACK, self.pen(hr * 0.08))
        else:
            for s in (-1, 1):
                self.circle(d, hx + s * ex, ey, er, BLACK)
            if er >= 2 * self.ss:
                for s in (-1, 1):
                    self.circle(d, hx + s * ex - er * 0.3, ey - er * 0.35, er * 0.38, WHITE)
        ny = hcy + hr * 0.24
        if cat:
            d.polygon(((hx - hr * 0.11, ny - hr * 0.06), (hx + hr * 0.11, ny - hr * 0.06), (hx, ny + hr * 0.07)), fill=PINK)
        else:
            self.ellipse(d, hx, ny, hr * 0.13 + 0.5 * self.ss, hr * 0.09 + 0.5 * self.ss, fill=BLACK)
        if not cat and (attacking or kind == PUPPY):     # the cats keep their tongues in
            tl = hr * (0.42 + 0.18 * sin_d(ph * 90.0)) if attacking else hr * 0.24
            tw = sin_d(ph * 57.0) * hr * 0.06 if attacking else 0.0
            self.ellipse(d, hx + tw, ny + hr * 0.18 + tl * 0.5, hr * 0.15 + 0.5 * self.ss, tl * 0.5 + 0.5 * self.ss,
                         fill=PINK)
            if hr > 10 * self.ss:
                d.line(((hx + tw, ny + hr * 0.22), (hx + tw, ny + hr * 0.12 + tl * 0.8)), fill=HOT_PINK,
                       width=self.ss)
        if hr > 6 * self.ss:
            mr = hr * 0.1
            for s in (-1, 1):
                self.arc(d, hx + s * mr, ny + hr * 0.07, mr, 180, 360, OUTLINE, self.pen(hr * 0.05))
        if cat and hr > 9 * self.ss:
            for s in (-1, 1):
                d.line(((hx + s * hr * 0.38, ny + hr * 0.06), (hx + s * hr * 1.08, ny - hr * 0.08)), fill=OUTLINE,
                       width=self.ss)
                d.line(((hx + s * hr * 0.38, ny + hr * 0.12), (hx + s * hr * 1.06, ny + hr * 0.2)), fill=OUTLINE,
                       width=self.ss)

    def crown_and_collar(self, d, hx, hcy, hr, bw):
        self.ellipse(d, hx, hcy + hr, bw * 0.62, hr * 0.13 + 0.5 * self.ss, fill=PINK)
        self.circle(d, hx, hcy + hr * 1.12, hr * 0.12 + 0.5 * self.ss, YELLOW)
        d.polygon(((hx - hr * 0.42, hcy - hr * 0.8), (hx - hr * 0.5, hcy - hr * 1.38), (hx - hr * 0.22, hcy - hr * 1.1),
                   (hx, hcy - hr * 1.5), (hx + hr * 0.22, hcy - hr * 1.1), (hx + hr * 0.5, hcy - hr * 1.38),
                   (hx + hr * 0.42, hcy - hr * 0.8)), fill=YELLOW)
        self.circle(d, hx, hcy - hr * 0.98, hr * 0.08 + 0.5 * self.ss, HOT_PINK)

    # ---- weapon and HUD (WorldArt.drawWeapon, drawShots, GameRenderer._drawCrosshair)

    def tip_y(self):
        return self.H * 0.86 - 28 * self.u

    def wand(self, img, frac=1.0, recoil=False, time=0.0):
        d = ImageDraw.Draw(img)
        u, cx = self.u, self.cx
        y0 = self.H * 0.86 - (5 * u if recoil else 0)
        bottom, top = self.H + 2, y0 - 16 * u
        d.polygon(((cx - 7 * u, bottom), (cx + 7 * u, bottom), (cx + 3.5 * u, top), (cx - 3.5 * u, top)), fill=PINK)
        for k in range(4):
            t = (k + 0.5) / 4
            yy = top + (bottom - top) * t
            hw = (3.5 + 3.5 * t) * u
            d.line(((cx - hw, yy + 2 * u), (cx + hw, yy - 2 * u)), fill=WHITE, width=self.pen(2.5 * u))
        d.line(((cx - 7 * u, bottom), (cx - 3.5 * u, top)), fill=OUTLINE, width=self.pen(u))
        d.line(((cx + 7 * u, bottom), (cx + 3.5 * u, top)), fill=OUTLINE, width=self.pen(u))
        self.circle(d, cx, top, 4 * u, ORANGE)
        hs = (6 + 16 * frac) * u
        hy = top - hs * 0.42
        ready = frac >= 1.0
        self.heart(d, cx, hy, hs, HOT_PINK if ready else PINK)
        if hs > 8 * self.ss:
            self.circle(d, cx - hs * 0.23, hy - hs * 0.16, hs * 0.07 + 0.5 * self.ss, WHITE)
        if ready:
            ln = (3.5 if int(time * 4) % 2 == 0 else 2.0) * u
            for sx, sy in ((-0.8, -0.35), (0.75, -0.55), (-0.6, 0.35), (0.65, 0.3)):
                x, y = cx + sx * hs, hy + sy * hs
                d.line(((x - ln, y), (x + ln, y)), fill=YELLOW, width=self.pen(u))
                d.line(((x, y - ln), (x, y + ln)), fill=YELLOW, width=self.pen(u))

    def heart_shot(self, img, sx, sy, tx, ty, p, target_dist):
        d = ImageDraw.Draw(img)
        size = (14 + (4 + 8 * self.depth_k(target_dist) - 14) * p) * self.u
        if p > 0.15:
            q = p - 0.15
            self.heart(d, sx + (tx - sx) * q, sy + (ty - sy) * q, size * 0.5, PINK)
        x, y = sx + (tx - sx) * p, sy + (ty - sy) * p
        self.heart(d, x, y, size, HOT_PINK)
        if size > 8 * self.ss:
            self.circle(d, x - size * 0.23, y - size * 0.16, size * 0.07 + 0.5 * self.ss, WHITE)

    def crosshair(self, img, x, y, on_target, u=None):
        d = ImageDraw.Draw(img)
        u = u or self.u
        col = HOT_PINK if on_target else NAVY
        g, ln, w = 4 * u, 7 * u, int(2 * u)
        d.line(((x - g - ln, y), (x - g, y)), fill=col, width=w)
        d.line(((x + g, y), (x + g + ln, y)), fill=col, width=w)
        d.line(((x, y - g - ln), (x, y - g)), fill=col, width=w)
        d.line(((x, y + g), (x, y + g + ln)), fill=col, width=w)
        self.circle(d, x, y, u, col)
