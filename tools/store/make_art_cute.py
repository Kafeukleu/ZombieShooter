#!/usr/bin/env python3
"""Lick Attack! store art, drawn with the game's own shapes and colours (world_cute.py, a port of
cute/source/WorldArt.mc). The same files as make_art.py, in cute/store/:
    hero.gif and hero.png             1440 x 720, no text
    cover.gif and cover.png           500 x 500
    icon-oled.png, icon-mip.png       128 x 128 on-device icons (the MIP one in the 64-colour palette)
and the launcher icon cute/resources/drawables/launcher_icon.png (70 x 70, MIP palette).

Usage (Pillow):
    python tools/store/make_art_cute.py           # everything
    python tools/store/make_art_cute.py hero      # or cover, icons
    python tools/store/make_art_cute.py check     # the port next to the simulator's title screen
                                                  # (needs a capture by make_store.py cute)
"""
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gfx  # noqa: E402
import world_cute as C  # noqa: E402
from make_art import report, to_mip  # noqa: E402
from world_cute import BEAR, BIG_CAT, KITTEN, PUPPY, Animal, CuteScene  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
STORE = ROOT / "cute" / "store"
OUT = ROOT / "tools" / "out" / "store-cute"
LAUNCHER = ROOT / "cute" / "resources" / "drawables" / "launcher_icon.png"

HERO_KB = 1536
COVER_KB = 300
BG = (255, 225, 240)       # outside the cover's ring: light pink


# ---------------------------------------------------------------- hero

# The world of the hero, ahead of the player (heading 0): more of everything than on the watch,
# since 140 degrees show at once.
HERO_PROPS = [(-68, 0), (-57, 1), (-47, 2), (-36, 0), (-27, 1), (-14, 0), (-5, 1), (9, 1), (19, 0), (31, 2),
              (40, 1), (52, 0), (63, 1), (71, 0)]
HERO_FLOWERS = [(-66, 6.0), (-58, 3.4), (-49, 9.5), (-39, 5.0), (-31, 3.1), (-24, 12.0), (-17, 6.5), (-9, 3.8),
                (-3, 10.5), (5, 5.5), (15, 3.2), (23, 8.0), (29, 4.4), (37, 11.0), (44, 3.6), (51, 6.0),
                (58, 9.0), (66, 4.2), (72, 7.0)]


def hero_clouds():
    rnd = random.Random(7)
    return [(rnd.uniform(-72, 72), rnd.uniform(130, 330), rnd.uniform(22, 38)) for _ in range(12)]


def hero_frames(n=40):
    """A loop of n frames: the animals trot towards the player; the kitten in the middle takes a heart,
    flashes, is won over (shrinks away under a rising heart), and another one pops up."""
    sc = CuteScene(1440, 720, ss=3, fov=140.0, horizon=0.5, u=4.2)
    base = sc.new_image()
    sc.background(base, 0.0, clouds=hero_clouds(), props=HERO_PROPS, flowers=HERO_FLOWERS, sun=33.0,
                  sun_r=sc.vh * 0.06, rainbow=48.0)
    # kind, bearing, distance, step cycles per loop, phase offset (cycles)
    cast = [(KITTEN, 59, 12.5, 2, 0.1), (PUPPY, -9, 15.0, 4, 0.5), (KITTEN, 13, 13.5, 2, 0.7),
            (PUPPY, -61, 9.5, 4, 0.3), (BIG_CAT, -24, 8.0, 1, 0.0), (KITTEN, 44, 7.2, 2, 0.55),
            (PUPPY, 25, 5.2, 4, 0.25), (BEAR, -45, 4.7, 1, 0.6), (KITTEN, 0, 4.0, 2, 0.0)]
    cast.sort(key=lambda c: -c[2])
    shot, flight, flash, won, gone, pop = 8, 2, 2, 7, 5, 8     # frames
    sx, sy = sc.cx, sc.tip_y()
    frames = []
    for k in range(n):
        img = base.copy()
        target = None
        for kind, bearing, dist, cycles, off in cast:
            a = Animal(kind, bearing, dist, phase=(k / n * cycles + off) * 360.0 / 57.0)
            if kind == BIG_CAT:
                a.hp = 5
            if kind == BEAR:
                a.hp = 2
            if bearing == 0:
                target = a
                t = k - shot - flight
                if 0 <= t < flash:
                    a.flash = True
                elif flash <= t < flash + won:
                    a.dying = (t - flash + 1) / won
                elif flash + won <= t < flash + won + gone:
                    continue
                elif flash + won + gone <= t < flash + won + gone + pop:
                    a.appear = (t - flash - won - gone + 1) / pop
            sc.animal_at(img, a, 0.0)
        if shot <= k < shot + flight:
            ty = sc.ground_y(4.0) - sc.body_h(4.0, 1.0) * 0.55
            sc.heart_shot(img, sx, sy, sc.cx, ty, (k - shot + 0.5) / flight, 4.0)
        on_target = target is not None and (k < shot + flight or k >= shot + flight + flash + won + gone + pop // 2)
        sc.crosshair(img, sc.cx, sc.hz - sc.H * 0.03, on_target, u=sc.u * 1.2)
        frac = min(1.0, max(0.0, (k - shot) * 0.08 / 0.7)) if k >= shot else 1.0
        sc.wand(img, frac=frac, recoil=shot <= k < shot + 2, time=k * 0.08)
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

def badge(size, phase, ss=4, zoom=1.0, ring=True, hearts=True):
    """The kitten coming in for a lick, close up, in the meadow with the rainbow, inside the pink ring of
    the title. phase: the game's lick animation."""
    S = size * ss
    img = Image.new("RGB", (S, S), BG)
    inner = Image.new("RGB", (S, S), C.SKY)
    sc = CuteScene(size, size, ss=ss, fov=70.0, horizon=0.6, u=size / 240.0)
    sc.background(inner, 70.0, clouds=C.GAME_CLOUDS, props=C.GAME_PROPS, flowers=C.GAME_FLOWERS,
                  sun=70.0 + 24.0, sun_r=S * 0.07, rainbow=70.0 - 22.0)
    a = Animal(KITTEN, 0, 2.0, phase=phase, attacking=True)
    h = S * 0.86 * zoom
    hr = h * 0.24
    head_cy = S * (0.42 + (zoom - 1.0) * 0.26)     # closer: lower, so the ears stay inside the ring
    # figure() puts the head centre at feet - h + 0.08 h + hr
    sc.figure(inner, S / 2, head_cy + h - h * 0.08 - hr, h, a)
    if hearts:
        d = ImageDraw.Draw(inner)
        sc.heart(d, S * 0.8, S * 0.27, S * 0.13, C.HOT_PINK)
        sc.circle(d, S * 0.8 - S * 0.13 * 0.23, S * 0.27 - S * 0.13 * 0.16, S * 0.13 * 0.08, C.WHITE)
        sc.heart(d, S * 0.21, S * 0.2, S * 0.08, C.PINK)
    r = S * 0.47
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse((S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r), fill=255)
    img.paste(inner, (0, 0), mask)
    if ring:
        ImageDraw.Draw(img).ellipse((S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r), outline=C.PINK,
                                    width=int(S * 0.028))
    return img.resize((size, size), Image.LANCZOS)


def make_cover():
    n = 16
    # The game's lick animation (animPhase += 6 / s): the head lunges and sways.
    frames = [badge(500, k / n * 360.0 / 57.0) for k in range(n)]
    r = gfx.save_gif(frames, [80] * n, STORE / "cover.gif", COVER_KB)
    png = gfx.save_png(frames[3], STORE / "cover.png", COVER_KB)
    gfx.contact_sheet(STORE / "cover.gif", OUT / "cover-sheet.png", cols=8, scale=0.3)
    report("cover.gif", r["size"], COVER_KB, f"{r['frames']} frames, {r['seconds']:.1f} s, {r['colors']} colours")
    report("cover.png", png, COVER_KB)


def round_icon(size, ss, hearts, zoom=1.0):
    """The badge, transparent outside the ring, for the watch's own background."""
    icon = badge(size, 3.0 * 360.0 / 57.0 / 4, ss=ss, zoom=zoom, hearts=hearts).convert("RGBA")
    m = Image.new("L", (size * ss, size * ss), 0)
    r = size * ss * 0.47 + size * ss * 0.014
    ImageDraw.Draw(m).ellipse((size * ss / 2 - r, size * ss / 2 - r, size * ss / 2 + r, size * ss / 2 + r), fill=255)
    icon.putalpha(m.resize((size, size), Image.LANCZOS))
    return icon


def make_icons():
    size = 128
    icon = round_icon(size, 6, True)
    icon.save(STORE / "icon-oled.png", optimize=True)
    mip = to_mip(icon)
    mip.save(STORE / "icon-mip.png", optimize=True)
    colors = len(set(c for _, c in mip.convert("RGB").getcolors(1 << 16)))
    report("icon-oled.png", (STORE / "icon-oled.png").stat().st_size, None, "128 x 128")
    report("icon-mip.png", (STORE / "icon-mip.png").stat().st_size, None, f"128 x 128, {colors} colours of the MIP palette")
    # The launcher icon: the size of the zombie one (the compiler scales it for each watch), MIP colours
    # so that it shows the same on every screen. Closer, and no small hearts: at 40 px on a watch they
    # would be a few pixels.
    launcher = to_mip(round_icon(70, 8, False, zoom=1.35))
    launcher.save(LAUNCHER, optimize=True)
    report("launcher_icon.png", LAUNCHER.stat().st_size, None, "70 x 70, cute/resources/drawables")


# ---------------------------------------------------------------- check

def check():
    """The port next to the simulator: the title screen's scene (TitleView.onUpdate) at 390 px."""
    import make_store as M
    M.select_flavor("cute")
    clips = M.load_clips()
    real = clips[-1][M.CLIPS[-1]["still"] + 16]     # the title screen of the last clip
    sc = CuteScene(390, 390, ss=4)
    img = sc.new_image()
    sc.background(img, 70.0, clouds=C.GAME_CLOUDS, props=C.GAME_PROPS, flowers=C.GAME_FLOWERS, sun=C.GAME_SUN,
                  rainbow=C.GAME_RAINBOW)
    a = Animal(KITTEN, 0, 2.0, phase=1.2, attacking=True)
    sc.figure(img, sc.W * 0.5, sc.H * 0.84, sc.H * 0.42, a)
    port = sc.finish(img)
    sheet = Image.new("RGB", (390 * 2 + 10, 390), (255, 255, 255))
    sheet.paste(real, (0, 0))
    sheet.paste(port, (400, 0))
    OUT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT / "check-port.png")
    print("tools/out/store-cute/check-port.png: simulator (left), port (right)")


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    STORE.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    if what == "check":
        check()
    if what in ("hero", "all"):
        make_hero()
    if what in ("cover", "all"):
        make_cover()
    if what in ("icons", "all"):
        make_icons()
