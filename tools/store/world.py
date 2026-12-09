"""The game's world drawn in Python, for the store art (hero, cover, icons): the same shapes,
proportions and 64-colour palette as GameRenderer.mc, at any size and anti-aliased (drawn at
`ss` times the size, then scaled down).

Angles are in degrees, bearings clockwise from north; distances in the game's units (2.0 is the
attack distance, where a zombie is as tall as 0.72 of the screen)."""
import math

from PIL import Image, ImageDraw

BLACK = (0, 0, 0)
SKY_LOW = (0, 0, 85)
FOG = (85, 85, 85)
GRASS = (0, 85, 0)
MOON = (255, 255, 170)
MOON_DARK = (170, 170, 85)
STAR = (170, 170, 170)
PROP = (85, 85, 85)
WHITE = (255, 255, 255)
DIM = (85, 85, 85)
LIGHT = (170, 170, 170)
RED = (255, 0, 0)
ORANGE = (255, 170, 0)
YELLOW = (255, 255, 0)
GREEN = (0, 255, 0)
WOOD = (170, 85, 0)
DARK_RED = (85, 0, 0)
TITLE_GREEN = (85, 255, 0)

# The game's world (GameRenderer.initialize): props (bearing, 0 tree / 1 grave / 2 house), stars
# (bearing, height above the horizon in screen heights), grass tufts (bearing, distance).
GAME_PROPS = [(15, 0), (48, 1), (62, 0), (95, 2), (140, 0), (175, 1), (190, 1), (228, 0), (262, 2), (290, 0),
              (318, 1), (335, 0)]
GAME_STARS = [(b, (500 - pm) / 1000.0) for b, pm in [
    (5, 120), (33, 210), (58, 90), (80, 260), (104, 150), (131, 80), (157, 230), (183, 130), (209, 200),
    (236, 100), (251, 270), (277, 160), (303, 70), (326, 240), (348, 180)]]
GAME_TUFTS = [(b, d / 10.0) for b, d in [
    (10, 40), (37, 90), (70, 55), (99, 130), (124, 35), (151, 75), (168, 110), (197, 45), (222, 95), (245, 60),
    (271, 120), (296, 40), (312, 85), (341, 55), (355, 140), (83, 30)]]
GAME_MOON = 120.0

WALKER, RUNNER, BRUTE, BOSS = range(4)
# skin, cloth, width factor, scale (Zombie.mc / GameRenderer.drawZombieFigure)
KINDS = {
    WALKER: ((85, 170, 85), (0, 85, 170), 0.42, 1.0),
    RUNNER: ((170, 255, 85), (170, 85, 0), 0.36, 0.85),
    BRUTE: ((85, 170, 85), (85, 0, 170), 0.55, 1.3),
    BOSS: ((170, 85, 85), (170, 0, 0), 0.58, 1.7),
}
MAX_HP = {WALKER: 1, RUNNER: 1, BRUTE: 3, BOSS: 8}


def wrap(a):
    return (a + 180.0) % 360.0 - 180.0


def sin_d(a):
    return math.sin(math.radians(a))


def cos_d(a):
    return math.cos(math.radians(a))


class Zombie:
    def __init__(self, kind, bearing, dist, phase=0.0, attacking=False, hp=None):
        self.kind, self.bearing, self.dist = kind, bearing, dist
        self.phase = phase              # walk / attack animation (the game's animPhase)
        self.attacking = attacking
        self.hp = MAX_HP[kind] if hp is None else hp
        self.flash = False              # hit by a bolt: white
        self.dying = 0.0                # 0..1: dark red, sinking into the ground
        self.rising = 1.0               # 0..1: coming out of the ground (store art only)


class Scene:
    """A view of the world: w x h pixels, fov degrees across, the horizon at `horizon` of the height.
    vh: the height the game's proportions refer to (the watch screen height); u: the HUD unit
    (1 px on a 240 px screen)."""

    def __init__(self, w, h, ss=3, fov=70.0, horizon=0.5, vh=None, u=None):
        self.w, self.h, self.ss = w, h, ss
        self.W, self.H = w * ss, h * ss
        self.fov = fov
        self.vh = (vh or h) * ss
        self.hz = self.H * horizon
        self.cx = self.W / 2.0
        self.ppd = self.W / fov
        self.u = (u if u is not None else min(w, h) / 240.0) * ss

    # ---- projection (GameRenderer.projectX, depthK, groundY, bodyHeight)

    def px(self, rel):
        return self.cx + rel * self.ppd

    @staticmethod
    def depth_k(dist):
        return 2.0 / max(dist, 0.5)

    def ground_y(self, dist):
        return self.hz + self.vh * 0.40 * self.depth_k(dist)

    def body_h(self, dist, scale):
        return self.vh * 0.72 * self.depth_k(dist) * scale

    def new_image(self):
        return Image.new("RGB", (self.W, self.H), BLACK)

    def finish(self, img):
        return img.resize((self.w, self.h), Image.LANCZOS)

    # ---- helpers

    @staticmethod
    def line(d, a, b, width, fill, round_caps=True):
        d.line((a, b), fill=fill, width=max(1, int(round(width))))
        if round_caps and width > 2:
            r = width / 2.0
            for x, y in (a, b):
                d.ellipse((x - r, y - r, x + r, y + r), fill=fill)

    @staticmethod
    def circle(d, x, y, r, fill):
        d.ellipse((x - r, y - r, x + r, y + r), fill=fill)

    # ---- world (GameRenderer.drawBackground)

    def background(self, img, heading, stars=(), props=(), tufts=(), moon=None, moon_r=None):
        """stars: (bearing, height above the horizon in vh); props: (bearing, 0 tree / 1 grave / 2 house);
        tufts: (bearing, distance); moon: bearing."""
        d = ImageDraw.Draw(img)
        W, hz, vh = self.W, self.hz, self.vh
        d.rectangle((0, hz - vh * 0.22, W, hz), fill=SKY_LOW)
        half = self.fov / 2.0
        s = max(self.ss, self.u * 1.5)
        for b, y in stars:
            rel = wrap(b - heading)
            if abs(rel) < half + 2:
                x, yy = self.px(rel), hz - y * vh
                d.rectangle((x, yy, x + s, yy + s), fill=STAR)
        if moon is not None:
            rel = wrap(moon - heading)
            mr = moon_r if moon_r is not None else min(self.W, self.vh) * 0.045
            mx, my = self.px(rel), hz - vh * 0.23
            self.circle(d, mx, my, mr, MOON)
            self.circle(d, mx - mr * 0.3, my - mr * 0.2, mr * 0.25, MOON_DARK)
            self.circle(d, mx + mr * 0.35, my + mr * 0.3, mr * 0.18, MOON_DARK)
        for b, kind in props:
            rel = wrap(b - heading)
            if abs(rel) < half + 6:
                self._prop(d, self.px(rel), hz, kind)
        d.rectangle((0, hz, W, self.H), fill=BLACK)
        d.line((0, hz, W, hz), fill=FOG, width=max(1, self.ss))
        for dist in (9.0, 4.5):
            y = self.ground_y(dist)
            d.line((0, y, W, y), fill=GRASS, width=max(1, self.ss))
        pen = max(self.ss, self.u * 1.5)
        for b, dist in tufts:
            rel = wrap(b - heading)
            if abs(rel) < half + 3:
                gx, gy = self.px(rel), self.ground_y(dist)
                gs = 10.0 * self.u * self.depth_k(dist)
                for ex, ey in ((gx - gs * 0.5, gy - gs), (gx, gy - gs * 1.2), (gx + gs * 0.5, gy - gs)):
                    d.line(((gx, gy), (ex, ey)), fill=GRASS, width=int(pen))

    def _prop(self, d, x, hz, kind):
        vh = self.vh
        if kind == 0:   # dead tree
            th = vh * 0.085
            self.line(d, (x, hz), (x, hz - th), self.u * 2, PROP, False)
            w1 = max(self.ss, self.u)
            d.line(((x, hz - th * 0.6), (x - th * 0.32, hz - th * 0.88)), fill=PROP, width=int(w1))
            d.line(((x, hz - th * 0.45), (x + th * 0.36, hz - th * 0.72)), fill=PROP, width=int(w1))
            d.line(((x, hz - th * 0.8), (x + th * 0.18, hz - th * 1.02)), fill=PROP, width=int(w1))
        elif kind == 1:  # grave cross
            g = vh * 0.03
            w1 = int(max(self.ss, self.u * 1.5))
            d.line(((x, hz), (x, hz - g)), fill=LIGHT, width=w1)
            d.line(((x - g * 0.35, hz - g * 0.7), (x + g * 0.35, hz - g * 0.7)), fill=LIGHT, width=w1)
        else:            # abandoned house with a lit window
            hw, hh = vh * 0.04, vh * 0.045
            d.rectangle((x - hw, hz - hh, x + hw, hz), fill=PROP)
            d.polygon(((x - hw * 1.2, hz - hh), (x, hz - hh * 1.8), (x + hw * 1.2, hz - hh)), fill=PROP)
            d.rectangle((x - hw * 0.55, hz - hh * 0.7, x - hw * 0.15, hz - hh * 0.35), fill=ORANGE)

    # ---- zombies (GameRenderer.drawZombieFigure)

    def zombie_at(self, img, z, heading):
        rel = wrap(z.bearing - heading)
        skin, cloth, wmul, scale = KINDS[z.kind]
        h = self.body_h(z.dist, scale)
        self.figure(img, self.px(rel), self.ground_y(z.dist), h, z)

    def figure(self, img, x, feet_y, h, z):
        """One zombie standing on (x, feet_y), h pixels tall (of the canvas)."""
        skin, cloth, wmul, _ = KINDS[z.kind]
        if z.flash:
            skin = cloth = WHITE
        legs = WHITE if z.flash else (85, 85, 85)
        clip = None
        fy = feet_y
        if z.dying > 0:
            clip = feet_y
            fy = feet_y + h * z.dying
            if not z.flash:
                skin = cloth = DARK_RED
        elif z.rising < 1:
            clip = feet_y
            fy = feet_y + h * (1.0 - z.rising)
        if clip is not None:
            layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
            d = ImageDraw.Draw(layer)
        else:
            layer = None
            d = ImageDraw.Draw(img)

        w = h * wmul
        top = fy - h
        ph = z.phase
        if z.attacking:
            x = x + sin_d(ph * 57.0) * w * 0.08
        head_r = h * 0.10
        head_cy = top + head_r
        neck_y = top + head_r * 2
        hip_y = fy - h * 0.42
        swing = sin_d(ph * 57.0) * w * 0.18
        # legs
        self.line(d, (x - w * 0.18, hip_y), (x - w * 0.18 + swing, fy), w * 0.2, legs)
        self.line(d, (x + w * 0.18, hip_y), (x + w * 0.18 - swing, fy), w * 0.2, legs)
        # torso
        d.rectangle((x - w * 0.36, neck_y, x + w * 0.36, hip_y + h * 0.03), fill=cloth)
        # arms reaching towards the player
        lift = (-h * 0.06 + sin_d(ph * 90.0) * h * 0.05) if z.attacking else 0.0
        sh_y = neck_y + h * 0.04
        hand_y = sh_y + h * 0.10 + lift + swing * 0.2
        self.line(d, (x - w * 0.34, sh_y), (x - w * 0.56, hand_y), w * 0.16, skin, False)
        self.line(d, (x + w * 0.34, sh_y), (x + w * 0.56, hand_y - swing * 0.3), w * 0.16, skin, False)
        self.circle(d, x - w * 0.56, hand_y, w * 0.1, skin)
        self.circle(d, x + w * 0.56, hand_y - swing * 0.3, w * 0.1, skin)
        # head
        tilt = sin_d(ph * 30.0) * head_r * 0.25
        hx = x + tilt
        self.circle(d, hx, head_cy, head_r, skin)
        if z.kind == BOSS:
            for s in (-1, 1):
                d.polygon(((hx + s * head_r * 0.8, head_cy - head_r * 0.5), (hx + s * head_r * 1.1, head_cy - head_r * 1.6),
                           (hx + s * head_r * 0.3, head_cy - head_r * 0.9)), fill=skin)
        if not z.flash:
            eye_r = max(self.ss, head_r * 0.2)
            eye_col = RED if z.dying == 0 else (170, 0, 0)
            self.circle(d, hx - head_r * 0.4, head_cy - head_r * 0.1, eye_r, eye_col)
            self.circle(d, hx + head_r * 0.4, head_cy - head_r * 0.1, eye_r, eye_col)
            mouth_h = max(self.ss, head_r * (0.35 if z.attacking else 0.15))
            d.rectangle((hx - head_r * 0.4, head_cy + head_r * 0.4, hx + head_r * 0.4, head_cy + head_r * 0.4 + mouth_h),
                        fill=BLACK)
        # health pips for tough zombies
        max_hp = MAX_HP[z.kind]
        if max_hp > 1 and z.dying == 0 and z.rising >= 1:
            bar_w = min(max(w * 0.9, 6 * self.u), 36 * self.u)
            pip_w = bar_w / max_hp
            pip_h = min(max(h * 0.025, 2 * self.ss), 4 * self.u)
            px0, py = x - bar_w / 2, top - pip_h * 2.5
            for i in range(max_hp):
                d.rectangle((px0 + i * pip_w, py, px0 + i * pip_w + pip_w * 0.8, py + pip_h),
                            fill=RED if i < z.hp else DIM)
        if layer is not None:
            alpha = layer.getchannel("A")
            ImageDraw.Draw(alpha).rectangle((0, int(clip), layer.width, layer.height), fill=0)
            layer.putalpha(alpha)
            img.paste(layer, (0, 0), layer)

    # ---- weapon and HUD (GameRenderer._drawCrossbow, _drawCrosshair, _drawBolts)

    def crossbow(self, img, frac=1.0, recoil=False, y0=None):
        d = ImageDraw.Draw(img)
        u, cx = self.u, self.cx
        y0 = (self.H * 0.86 if y0 is None else y0) + (4 * u if recoil else 0)
        d.polygon(((cx - 11 * u, self.H + 2), (cx + 11 * u, self.H + 2), (cx + 6 * u, y0 - 20 * u),
                   (cx - 6 * u, y0 - 20 * u)), fill=WOOD)
        d.rectangle((cx - 1.5 * u, y0 - 20 * u, cx + 1.5 * u, y0 + 2 * u), fill=DARK_RED)
        tip_x, tip_y, mid_y = 40 * u, y0 - 6 * u, y0 - 18 * u
        self.line(d, (cx - tip_x, tip_y), (cx, mid_y), 4 * u, (85, 85, 85))
        self.line(d, (cx, mid_y), (cx + tip_x, tip_y), 4 * u, (85, 85, 85))
        nock_y = tip_y + (y0 + 6 * u - tip_y) * frac
        d.line(((cx - tip_x, tip_y), (cx, nock_y)), fill=LIGHT, width=int(max(self.ss, u)))
        d.line(((cx, nock_y), (cx + tip_x, tip_y)), fill=LIGHT, width=int(max(self.ss, u)))
        if frac > 0.5:
            slide = (1.0 - (frac - 0.5) * 2.0) * 18 * u
            b_top, b_bottom = y0 - 30 * u + slide, nock_y + slide
            d.line(((cx, b_bottom), (cx, b_top)), fill=LIGHT, width=int(2 * u))
            d.polygon(((cx, b_top - 6 * u), (cx - 3 * u, b_top + 1), (cx + 3 * u, b_top + 1)), fill=WHITE)
            d.line(((cx, b_bottom - 2 * u), (cx - 3 * u, b_bottom + 2 * u)), fill=RED, width=int(max(self.ss, u)))
            d.line(((cx, b_bottom - 2 * u), (cx + 3 * u, b_bottom + 2 * u)), fill=RED, width=int(max(self.ss, u)))
        return y0

    def bolt_tip_y(self):
        return self.H * 0.86 - 36 * self.u

    def bolt(self, img, sx, sy, tx, ty, p):
        d = ImageDraw.Draw(img)
        x, y = sx + (tx - sx) * p, sy + (ty - sy) * p
        dx, dy = tx - sx, ty - sy
        n = math.hypot(dx, dy)
        length = (26 + (4 - 26) * p) * self.u
        d.line(((x, y), (x - dx / n * length, y - dy / n * length)), fill=MOON, width=int(max(self.ss, (2 - p) * self.u)))

    def crosshair(self, img, x, y, on_target, u=None):
        d = ImageDraw.Draw(img)
        u = u or self.u
        col = RED if on_target else WHITE
        g, l, w = 4 * u, 7 * u, int(2 * u)
        d.line(((x - g - l, y), (x - g, y)), fill=col, width=w)
        d.line(((x + g, y), (x + g + l, y)), fill=col, width=w)
        d.line(((x, y - g - l), (x, y - g)), fill=col, width=w)
        d.line(((x, y + g), (x, y + g + l)), fill=col, width=w)
        self.circle(d, x, y, u, col)
