#!/usr/bin/env python3
"""Store art drawn with the game's own shapes and colours (world.py, a port of GameRenderer.mc):
    store/hero.gif and hero.png       1440 x 720, no text
    store/cover.gif and cover.png     500 x 500
    store/icon-oled.png, icon-mip.png 128 x 128 on-device icons (the MIP one in the 64-colour palette)

Usage (Pillow):
    python tools/store/make_art.py            # everything
    python tools/store/make_art.py hero       # or cover, icons
    python tools/store/make_art.py check      # the port next to the simulator's title screen
                                              # (needs a capture by make_store.py)
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gfx  # noqa: E402
import world as Wd  # noqa: E402
from world import BOSS, BRUTE, RUNNER, WALKER, Scene, Zombie  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
STORE = ROOT / "store"
OUT = ROOT / "tools" / "out" / "store"

HERO_KB = 1536
COVER_KB = 300


# ---------------------------------------------------------------- hero

# The world of the hero, ahead of the player (heading 0): more of everything than on the watch,
# since 140 degrees show at once.
HERO_PROPS = [(-68, 0), (-57, 1), (-47, 2), (-36, 0), (-27, 1), (-14, 0), (-5, 1), (9, 1), (19, 0), (31, 2),
              (40, 1), (52, 0), (63, 1), (71, 0)]
HERO_TUFTS = [(-66, 6.0), (-58, 3.4), (-49, 9.5), (-39, 5.0), (-31, 3.1), (-24, 12.0), (-17, 6.5), (-9, 3.8),
              (-3, 10.5), (5, 5.5), (15, 3.2), (23, 8.0), (29, 4.4), (37, 11.0), (44, 3.6), (51, 6.0),
              (58, 9.0), (66, 4.2), (72, 7.0)]


def hero_stars():
    import random
    rnd = random.Random(7)
    return [(rnd.uniform(-72, 72), rnd.uniform(0.25, 0.48)) for _ in range(34)]


def hero_frames(n=40):
    """A loop of n frames: the zombies shamble towards the player; the one in the middle takes a
    bolt, flashes, sinks into the ground, and the next one rises out of it."""
    sc = Scene(1440, 720, ss=3, fov=140.0, horizon=0.5, u=4.2)
    base = sc.new_image()
    sc.background(base, 0.0, stars=hero_stars(), props=HERO_PROPS, tufts=HERO_TUFTS, moon=44.0,
                  moon_r=sc.vh * 0.055)
    # kind, bearing, distance, leg cycles per loop, phase offset (cycles)
    cast = [(WALKER, 59, 12.5, 2, 0.1), (RUNNER, -9, 15.0, 4, 0.5), (WALKER, 13, 13.5, 2, 0.7),
            (WALKER, -61, 9.5, 2, 0.3), (BOSS, -24, 8.0, 1, 0.0), (WALKER, 44, 7.2, 2, 0.55),
            (RUNNER, 25, 5.2, 4, 0.25), (BRUTE, -45, 4.7, 1, 0.6), (WALKER, 0, 4.0, 2, 0.0)]
    cast.sort(key=lambda c: -c[2])
    shot, flight, flash, sink, gone, rise = 8, 2, 2, 6, 6, 12     # frames
    sx, sy = sc.cx, sc.bolt_tip_y()
    frames = []
    for k in range(n):
        img = base.copy()
        target = None
        for kind, bearing, dist, cycles, off in cast:
            z = Zombie(kind, bearing, dist, phase=(k / n * cycles + off) * 360.0 / 57.0)
            if kind == BOSS:
                z.hp = 5
            if bearing == 0:
                target = z
                t = k - shot - flight
                if 0 <= t < flash:
                    z.flash = True
                elif flash <= t < flash + sink:
                    z.dying = (t - flash + 1) / sink
                elif flash + sink <= t < flash + sink + gone:
                    continue
                elif flash + sink + gone <= t < flash + sink + gone + rise:
                    z.rising = (t - flash - sink - gone + 1) / rise
            sc.zombie_at(img, z, 0.0)
        ty = sc.ground_y(4.0) - sc.body_h(4.0, 1.0) * 0.55
        if shot <= k < shot + flight:
            sc.bolt(img, sx, sy, sc.cx, ty, (k - shot + 0.5) / flight)
        on_target = target is not None and (k < shot + flight or k >= shot + flight + flash + sink + gone + rise // 2)
        sc.crosshair(img, sc.cx, sc.hz - sc.H * 0.03, on_target, u=sc.u * 1.2)
        frac = min(1.0, max(0.0, (k - shot) * 0.08 / 0.7)) if k >= shot else 1.0
        sc.crossbow(img, frac=frac, recoil=shot <= k < shot + 2)
        frames.append(sc.finish(img))
    return frames


def make_hero():
    frames = hero_frames()
    r = gfx.save_gif(frames, [80] * len(frames), STORE / "hero.gif", HERO_KB)
    png = gfx.save_png(frames[0], STORE / "hero.png", HERO_KB)
    gfx.contact_sheet(STORE / "hero.gif", OUT / "hero-sheet.png", cols=5, scale=0.2)
    report("hero.gif", r["size"], HERO_KB, f"{r['frames']} frames, {r['seconds']:.1f} s, {r['colors']} colours")
    report("hero.png", png, HERO_KB)


# ---------------------------------------------------------------- cover and icons

def badge(size, phase, ss=4, zoom=1.0, ring=True):
    """The launcher icon's idea, large: a walker lunging at you in the night, in the crosshair,
    inside the green ring of the title. phase: the game's attack animation."""
    S = size * ss
    img = Image.new("RGB", (S, S), gfx.BG)
    inner = Image.new("RGB", (S, S), Wd.BLACK)
    sc = Scene(size, size, ss=ss, fov=70.0, horizon=0.6, u=size / 240.0)
    sc.background(inner, 70.0, stars=Wd.GAME_STARS, props=Wd.GAME_PROPS, tufts=Wd.GAME_TUFTS,
                  moon=70.0 + 21.0, moon_r=S * 0.075)
    z = Zombie(WALKER, 0, 2.0, phase=phase, attacking=True)
    h = S * 0.86 * zoom
    head_r = h * 0.10
    head_cy = S * 0.33
    sc.figure(inner, S / 2, head_cy - head_r + h, h, z)
    # The game's red crosshair, opened up around the head so that the eyes still show.
    d = ImageDraw.Draw(inner)
    g, ln, w = head_r * 1.35, head_r * 0.85, max(ss, head_r * 0.2)
    cx = S / 2
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        d.line(((cx + dx * g, head_cy + dy * g), (cx + dx * (g + ln), head_cy + dy * (g + ln))), fill=Wd.RED,
               width=int(w))
    r = S * 0.47
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse((S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r), fill=255)
    img.paste(inner, (0, 0), mask)
    if ring:
        ImageDraw.Draw(img).ellipse((S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r), outline=Wd.TITLE_GREEN,
                                    width=int(S * 0.028))
    return img.resize((size, size), Image.LANCZOS)


def make_cover():
    n = 16
    # One sway and two arm lifts per loop, like the game's attack animation (animPhase += 6 / s).
    frames = [badge(500, k / n * 360.0 / 57.0) for k in range(n)]
    r = gfx.save_gif(frames, [80] * n, STORE / "cover.gif", COVER_KB)
    png = gfx.save_png(frames[3], STORE / "cover.png", COVER_KB)
    gfx.contact_sheet(STORE / "cover.gif", OUT / "cover-sheet.png", cols=8, scale=0.3)
    report("cover.gif", r["size"], COVER_KB, f"{r['frames']} frames, {r['seconds']:.1f} s, {r['colors']} colours")
    report("cover.png", png, COVER_KB)


MIP_LEVELS = (0, 85, 170, 255)


def to_mip(img):
    """Each channel to the nearest of 0, 85, 170, 255: the 64 colours of MIP screens, no dithering."""
    lut = [min(MIP_LEVELS, key=lambda v: abs(v - i)) for i in range(256)]
    rgb = img.convert("RGB").point(lut * 3)
    if img.mode == "RGBA":
        a = img.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
        rgb.putalpha(a)
    return rgb


def make_icons():
    size = 128
    icon = badge(size, 3.0 * 360.0 / 57.0 / 4, ss=6, zoom=1.0).convert("RGBA")
    # Transparent outside the ring, for the watch's own background.
    ss = 6
    m = Image.new("L", (size * ss, size * ss), 0)
    r = size * ss * 0.47 + size * ss * 0.014
    ImageDraw.Draw(m).ellipse((size * ss / 2 - r, size * ss / 2 - r, size * ss / 2 + r, size * ss / 2 + r), fill=255)
    icon.putalpha(m.resize((size, size), Image.LANCZOS))
    icon.save(STORE / "icon-oled.png", optimize=True)
    mip = to_mip(icon)
    mip.save(STORE / "icon-mip.png", optimize=True)
    colors = len(set(c for _, c in mip.convert("RGB").getcolors(1 << 16)))
    report("icon-oled.png", (STORE / "icon-oled.png").stat().st_size, None, "128 x 128")
    report("icon-mip.png", (STORE / "icon-mip.png").stat().st_size, None, f"128 x 128, {colors} colours of the MIP palette")


# ---------------------------------------------------------------- check

def check():
    """The port next to the simulator: the title screen's scene (TitleView.onUpdate) at 390 px."""
    import make_store as M
    clips = M.load_clips()
    real = clips[-1][M.CLIPS[-1]["still"] + 16]     # the title screen of the last clip
    sc = Scene(390, 390, ss=4)
    img = sc.new_image()
    sc.background(img, 70.0, stars=Wd.GAME_STARS, props=Wd.GAME_PROPS, tufts=Wd.GAME_TUFTS, moon=Wd.GAME_MOON)
    z = Zombie(WALKER, 0, 2.0, phase=1.2, attacking=True)
    sc.figure(img, sc.W * 0.5, sc.H * 0.84, sc.H * 0.42, z)
    port = sc.finish(img)
    sheet = Image.new("RGB", (390 * 2 + 10, 390), (255, 255, 255))
    sheet.paste(real, (0, 0))
    sheet.paste(port, (400, 0))
    OUT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT / "check-port.png")
    print("tools/out/store/check-port.png: simulator (left), port (right)")


def report(name, size, budget_kb, note=""):
    flag = "" if budget_kb is None or size <= budget_kb * 1024 else "  OVER BUDGET"
    print(f"{name:16} {size / 1024:7.1f} KB  {note}{flag}")


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    STORE.mkdir(exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    if what == "check":
        check()
    if what in ("hero", "all"):
        make_hero()
    if what in ("cover", "all"):
        make_cover()
    if what in ("icons", "all"):
        make_icons()
