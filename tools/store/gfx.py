"""Shared helpers for the store images: the watch frame and captions of the screenshots, and GIF / PNG
files that fit a size budget."""
import io
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
FONT = HERE / "fonts" / "SairaCondensed-Bold.ttf"

# The game's colours (the 64-colour MIP palette, GameRenderer.mc).
GREEN = (85, 255, 0)       # title
RED = (255, 0, 0)
ORANGE = (255, 170, 0)
YELLOW = (255, 255, 0)
PINK = (255, 85, 170)      # Lick Attack!'s title
HOT_PINK = (255, 0, 85)

SIZE = 500
SCREEN = 390               # Forerunner 570 42 mm, shown 1:1
SCREEN_CY = 282


def font(px):
    return ImageFont.truetype(str(FONT), px)


# ---------------------------------------------------------------- screenshots

BG = (12, 16, 34)          # night blue: flat, the GIF budget goes to the game
CUTE_BG = (255, 225, 240)  # Lick Attack!: light pink, flat too


def _watch(img):
    """A generic round sports watch (no brand): 3 buttons on the left, 2 on the right."""
    ss = 4
    big = img.resize((SIZE * ss, SIZE * ss), Image.NEAREST)
    d = ImageDraw.Draw(big)
    cx, cy = SIZE // 2 * ss, SCREEN_CY * ss
    r_screen = SCREEN // 2 * ss
    r_case = r_screen + 20 * ss
    for ang in (150, 180, 210, 35, -35):
        a = math.radians(ang)
        bx, by = cx + math.cos(a) * (r_case + 1 * ss), cy - math.sin(a) * (r_case + 1 * ss)
        d.rounded_rectangle((bx - 9 * ss, by - 14 * ss, bx + 9 * ss, by + 14 * ss), radius=5 * ss,
                            fill=(78, 82, 94))
    d.ellipse((cx - r_case, cy - r_case, cx + r_case, cy + r_case), fill=(120, 124, 136))
    r_bezel = r_case - 3 * ss
    d.ellipse((cx - r_bezel, cy - r_bezel, cx + r_bezel, cy + r_bezel), fill=(46, 48, 56))
    d.ellipse((cx - r_screen - 2 * ss, cy - r_screen - 2 * ss, cx + r_screen + 2 * ss, cy + r_screen + 2 * ss),
              fill=(0, 0, 0))
    return big.resize((SIZE, SIZE), Image.LANCZOS)


def _caption(img, text, color):
    text = text.upper()
    px = 46
    while font(px).getlength(text) > SIZE - 36:
        px -= 1
    f = font(px)
    d = ImageDraw.Draw(img)
    y = 36
    d.text((SIZE // 2, y + 3), text, font=f, fill=(0, 0, 0), anchor="mm")
    d.text((SIZE // 2, y), text, font=f, fill=color, anchor="mm", stroke_width=2, stroke_fill=(0, 0, 0))


_BASES = {}


def _screen_mask():
    ss = 4
    m = Image.new("L", (SCREEN * ss, SCREEN * ss), 0)
    ImageDraw.Draw(m).ellipse((0, 0, SCREEN * ss - 1, SCREEN * ss - 1), fill=255)
    return m.resize((SCREEN, SCREEN), Image.LANCZOS)


def watch_shot(screen, text, color, bg=BG):
    """A 390 px screen capture in the watch, on the background, with the caption."""
    key = (text, color, bg)
    if key not in _BASES:
        base = _watch(Image.new("RGB", (SIZE, SIZE), bg))
        _caption(base, text, color)
        _BASES[key] = (base, _screen_mask())
    base, mask = _BASES[key]
    out = base.copy()
    out.paste(screen.convert("RGB"), (SIZE // 2 - SCREEN // 2, SCREEN_CY - SCREEN // 2), mask)
    return out


# ---------------------------------------------------------------- GIF and PNG

def frame_durations(n, frame_ms):
    """GIF delays are in 10 ms steps: 15 frames per second become 70, 70, 60... ms."""
    out, t = [], 0.0
    for i in range(n):
        nxt = round((t + frame_ms) / 10) * 10
        out.append(int(nxt - round(t / 10) * 10))
        t += frame_ms
    return out


def _merge_same(frames, durations):
    """Identical frames in a row become one, shown longer."""
    out, times = [], []
    for f, d in zip(frames, durations):
        if out and ImageChops.difference(out[-1], f).getbbox() is None:
            times[-1] += d
        else:
            out.append(f)
            times.append(d)
    return out, times


def _palette(frames, colors):
    sample = frames[:: max(1, len(frames) // 10)][:10]
    w, h = frames[0].size
    mont = Image.new("RGB", (w, h * len(sample)))
    for n, f in enumerate(sample):
        mont.paste(f, (0, n * h))
    return mont.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)


def _encode(frames, durations, colors):
    """colors: 255, 127, 63... The transparent index comes right after them, so that the colour table
    holds it (strict decoders want it) in 2^k entries: 63 colours make a 64-entry table, whose LZW codes
    start at 7 bits instead of 9 (about 15 % smaller than a 256-entry table)."""
    pal = _palette(frames, colors)
    idx = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    trans = colors
    size = 4
    while size < colors + 1:
        size *= 2
    flat = (pal.getpalette()[:3 * colors] + [0] * (3 * size))[:3 * size]
    out = []
    for n, cur in enumerate(idx):
        a = Image.frombytes("L", cur.size, cur.tobytes())
        if n:
            # Unchanged pixels become transparent: the previous frame shows through (disposal 1).
            b = Image.frombytes("L", cur.size, idx[n - 1].tobytes())
            changed = ImageChops.difference(a, b).point(lambda v: 255 if v else 0)
            d = Image.new("L", cur.size, trans)
            d.paste(a, mask=changed)
            a = d
        p = Image.frombytes("P", cur.size, a.tobytes())
        p.putpalette(flat)
        out.append(p)
    buf = io.BytesIO()
    out[0].save(buf, format="GIF", save_all=True, append_images=out[1:], duration=durations,
                loop=0, disposal=1, transparency=trans, optimize=False)
    return buf.getvalue()


def save_gif(frames, durations, path, budget_kb, colors=255, min_colors=63):
    """Writes an animated GIF, with fewer colours (255, 127, 63) until it fits budget_kb (down to
    min_colors). Identical frames in a row become one. Returns {"size", "frames", "seconds", "colors"}:
    a size over the budget means the clip itself must get shorter."""
    frames = [f.convert("RGB") for f in frames]
    frames, durations = _merge_same(frames, durations)
    while True:
        data = _encode(frames, durations, colors)
        if len(data) <= budget_kb * 1024 or colors <= min_colors:
            break
        colors = max(min_colors, (colors + 1) // 2 - 1)
    Path(path).write_bytes(data)
    return {"size": len(data), "frames": len(frames), "seconds": sum(durations) / 1000, "colors": colors}


def save_png(img, path, budget_kb):
    """PNG under budget_kb: full colour first, then 256 / 128 / 64 colours."""
    img = img.convert("RGB")
    for colors in (None, 256, 128, 64):
        im = img if colors is None else img.quantize(colors=colors, method=Image.Quantize.MEDIANCUT,
                                                     dither=Image.Dither.NONE)
        buf = io.BytesIO()
        im.save(buf, format="PNG", optimize=True)
        if buf.tell() <= budget_kb * 1024 or colors == 64:
            Path(path).write_bytes(buf.getvalue())
            return buf.tell()


def gif_frames(path):
    """The frames of a GIF as shown, with their durations."""
    im = Image.open(path)
    out = []
    try:
        while True:
            out.append((im.convert("RGB").copy(), im.info.get("duration", 100)))
            im.seek(im.tell() + 1)
    except EOFError:
        pass
    return out


def contact_sheet(path, out_path, cols=8, scale=0.36):
    frames = gif_frames(path)
    w, h = int(frames[0][0].width * scale), int(frames[0][0].height * scale)
    rows = (len(frames) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (w + 4), rows * (h + 4)), (255, 255, 255))
    for n, (f, _) in enumerate(frames):
        sheet.paste(f.resize((w, h), Image.LANCZOS), ((n % cols) * (w + 4), (n // cols) * (h + 4)))
    Path(out_path).parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
