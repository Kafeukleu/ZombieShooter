#!/usr/bin/env python3
"""Store screenshots: the real game, captured in the Connect IQ simulator on a Forerunner 570 42 mm
(390 px screen, shown 1:1), each in a drawn watch with a caption. 500 x 500 animated GIFs and PNG
fallbacks in store/.

Usage (Windows, Connect IQ SDK, Pillow):
    python tools/store/make_store.py capture   # builds tools/store/app, plays it in the simulator, grabs every frame
    python tools/store/make_store.py screens   # composes store/screen-*.gif and .png from the capture
    python tools/store/make_store.py           # both
    python tools/store/make_store.py cute ...  # the same for Lick Attack! (store-cute.jungle, cute/store/,
                                               # frames in tools/out/store-cute/)

One play of the clips takes about three minutes. It neither clicks nor presses keys: the store build
plays its clips by itself, one frame every 600 ms, and tools/store/capture.ps1 reads the simulator
window with PrintWindow, so other windows may cover it. The simulator opens if it is not running.
It sometimes stalls for half a second: the frames it showed late are taken from another play (up to
4 plays), so leave the PC idle meanwhile.
The clips are scripted in tools/store/app/source/StoreApp.mc: the game code itself is unchanged.
Frames go to tools/out/store/ (git-ignored), with contact sheets of each GIF for checking.
CIQ_SDK / CIQ_KEY: SDK folder and developer key, else the SDK Manager and VS Code settings.
"""
import os
import re
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gfx  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
DEVICE = "fr57042mm"
APP_SOURCE = ROOT / "tools" / "store" / "app" / "source" / "StoreApp.mc"
CAPTURE = ROOT / "tools" / "store" / "capture.ps1"

# The timeline, as StoreApp.mc defines it.
_src = APP_SOURCE.read_text(encoding="utf8")
SLOT_MS = int(re.search(r"const SLOT_MS = (\d+);", _src).group(1))
SYNC_LINE = int(re.search(r"const SYNC_LINE = (\d+);", _src).group(1))
FRAME_MS = 1000 * float(re.search(r"const DT = ([\d.]+);", _src).group(1))
LENGTHS = [int(n) for n in re.search(r"_lengths = \[([\d, ]+)\]", _src).group(1).split(",")]
BUDGET_KB = 150

SEP = (0, 255, 255)

# The clips, in the order of the timeline of StoreApp.mc: file name, caption, caption colour,
# frames kept (first, last; None = to the end) and which frame is the PNG fallback (index in the
# frames kept). Each flavor has its own build, folders, captions and background.
# thin: ranges of the frames kept, [first, last[, where every other frame goes (the one before stays on
# screen twice as long), or (first, last, n): one frame in n stays. Lick Attack!'s sunny meadow costs
# more bytes per frame than the night of the zombies: its turns go to 5 frames per second, so that each
# GIF stays under 150 KB.
# The worlds clip: 4 levels of 15 frames (WORLD_FRAMES), each an intro of 10 frames, then the action.
# Two frames of each intro are enough (half a second each): the action keeps all its frames.
WORLD_INTROS = [(15 * w, 15 * w + 10, 5) for w in range(4)]
# Lick Attack!'s worlds cost more bytes (sky, sea, falling snow): one intro frame each, and the animal
# won over (the last 3 frames of the action) in one frame.
CUTE_WORLDS = [r for w in range(4) for r in ((15 * w, 15 * w + 10, 10), (15 * w + 12, 15 * w + 15, 3))]

FLAVORS = {
    "zombie": dict(
        jungle="tools/store/app/store.jungle", prg="store", out="tools/out/store", store="store", bg=gfx.BG,
        clips=[
            dict(id="1-aim", text="Turn around to aim", color=gfx.GREEN, keep=(0, None), still=11),
            dict(id="2-worlds", text="4 worlds to fight through", color=gfx.ORANGE, keep=(0, None), still=40,
                 thin=WORLD_INTROS),
            dict(id="3-powers", text="Crates and powers", color=gfx.YELLOW, keep=(0, None), still=22),
            dict(id="4-boss", text="A boss in each world", color=gfx.RED, keep=(0, None), still=17),
            dict(id="5-sides", text="They come from all sides", color=gfx.RED, keep=(0, None), still=22),
            dict(id="6-workshop", text="Upgrade your crossbow", color=gfx.ORANGE, keep=(0, None), still=40),
            dict(id="7-record", text="Beat your best score", color=gfx.YELLOW, keep=(0, None), still=-1),
            dict(id="8-glance", text="Your records at a glance", color=gfx.GREEN, keep=(0, None), still=0),
        ]),
    "cute": dict(
        jungle="tools/store/app/store-cute.jungle", prg="store-cute", out="tools/out/store-cute", store="cute/store",
        bg=gfx.CUTE_BG,
        clips=[
            dict(id="1-aim", text="Turn around to aim", color=gfx.PINK, keep=(0, None), still=11,
                 thin=[(3, 10), (16, 25)]),
            dict(id="2-worlds", text="4 worlds to explore", color=gfx.HOT_PINK, keep=(0, None), still=40,
                 thin=CUTE_WORLDS),
            dict(id="3-powers", text="Gifts and powers", color=gfx.YELLOW, keep=(0, None), still=22,
                 thin=[(2, 10), (16, 22), (30, 34)]),
            dict(id="4-boss", text="A giant cat in each world", color=gfx.YELLOW, keep=(0, None), still=17,
                 thin=[(7, 13), (22, 26)]),
            dict(id="5-sides", text="They come from all sides", color=gfx.HOT_PINK, keep=(0, None), still=22,
                 thin=[(15, 28)]),
            dict(id="6-workshop", text="Upgrade your wand", color=gfx.PINK, keep=(0, None), still=40),
            dict(id="7-record", text="Beat your best score", color=gfx.YELLOW, keep=(0, None), still=-1,
                 thin=[(10, 17)]),
            dict(id="8-glance", text="Your records at a glance", color=gfx.PINK, keep=(0, None), still=0),
        ]),
}


def select_flavor(name):
    """Points the module at one flavor's build, folders, captions and background."""
    global FLAVOR, JUNGLE, PRG, OUT, FRAMES, BANK, STORE, CLIPS, BG
    f = FLAVORS[name]
    FLAVOR = name
    JUNGLE = ROOT / f["jungle"]
    PRG = ROOT / "bin" / f"{f['prg']}-{DEVICE}.prg"
    OUT = ROOT / f["out"]
    FRAMES = OUT / "frames"         # the last play, one file per slot
    BANK = OUT / "bank"             # the good frames of all plays, one per clip and frame
    STORE = ROOT / f["store"]
    CLIPS = f["clips"]
    BG = f["bg"]


select_flavor("zombie")


# ---------------------------------------------------------------- capture

def sdk_and_key():
    appdata = Path(os.environ["APPDATA"])
    sdk = os.environ.get("CIQ_SDK") or (appdata / "Garmin/ConnectIQ/current-sdk.cfg").read_text().strip()
    key = os.environ.get("CIQ_KEY")
    if not key:
        settings = (appdata / "Code/User/settings.json").read_text(encoding="utf8")
        key = re.search(r'"monkeyC.developerKeyPath":\s*"([^"]*)"', settings).group(1).replace("\\\\", "\\")
    return Path(sdk), key


def build(sdk, key):
    PRG.parent.mkdir(exist_ok=True)
    r = subprocess.run(["cmd", "/c", str(sdk / "bin" / "monkeyc.bat"), "-f", str(JUNGLE), "-d", DEVICE,
                        "-o", str(PRG), "-y", key, "-l", "3"], cwd=ROOT, capture_output=True, text=True, timeout=600)
    if "BUILD SUCCESSFUL" not in r.stdout:
        raise SystemExit(r.stdout + r.stderr)


def simulator_running():
    r = subprocess.run(["tasklist", "/FI", "IMAGENAME eq simulator.exe"], capture_output=True, text=True)
    return "simulator.exe" in r.stdout


def run_once(sdk):
    """One play of the timeline: grabs every slot to FRAMES, the app's log to app.log."""
    log = OUT / "app.log"
    # The capture waits for the magenta sync screen: start it first.
    cap = subprocess.Popen(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(CAPTURE),
                            "-OutDir", str(FRAMES), "-Size", str(gfx.SCREEN), "-SlotMs", str(SLOT_MS),
                            "-SyncLine", str(SYNC_LINE)],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    time.sleep(3)
    with open(log, "w") as f:
        # println output only shows when monkeydo's output goes to a file.
        app = subprocess.Popen(["cmd", "/c", str(sdk / "bin" / "monkeydo.bat"), str(PRG), DEVICE],
                               cwd=ROOT, stdout=f, stderr=subprocess.STDOUT)
    try:
        out, _ = cap.communicate(timeout=900)
    finally:
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(app.pid)], capture_output=True)
    print(" ", out.strip())
    if cap.returncode:
        raise SystemExit("capture failed")
    return log


def slots():
    """The timeline after the sync screen: (clip, frame) per slot, None for the separators."""
    out = []
    for c, n in enumerate(LENGTHS):
        out.append(None)
        out += [(c, f) for f in range(n)]
    return out


def bank_good_frames(log):
    """Keeps the frames grabbed while they were on screen. The app logs when each frame showed (ms
    into its slot); the capture logs when it grabbed (times.txt; its clock starts within a few tens of
    ms of the app's). A frame the simulator drew late, or never, was grabbed over the previous one:
    another play fills it in, the store build being deterministic."""
    shown = {}
    for line in log.read_text(errors="replace").splitlines():
        m = re.search(r"FRAME (\d+) (\d+) (\d+) (\d+)", line)
        if m:
            shown[(int(m.group(1)), int(m.group(2)))] = int(m.group(3)) + int(m.group(4))
    grabbed = {}
    for line in (FRAMES / "times.txt").read_text().splitlines():
        i, t = line.split()
        grabbed[int(i)] = float(t.replace(",", ".")) - int(i) * SLOT_MS
    BANK.mkdir(parents=True, exist_ok=True)
    new = 0
    for i, key in enumerate(slots()):
        path = FRAMES / f"f{i:04d}.png"
        if not path.exists():
            print(f"  slot {i} not captured, run discarded")
            return 0
        if key is None:
            # The separators keep the capture and the app in step: one grabbed elsewhere means the
            # whole play is off.
            if not is_color(Image.open(path).convert("RGB"), SEP):
                print(f"  slot {i}: no separator there, run discarded")
                return 0
            continue
        ok = key in shown and shown[key] < SLOT_MS * 0.78 and grabbed.get(i, SLOT_MS) < SLOT_MS - 15
        dst = BANK / f"c{key[0]}_f{key[1]:03d}.png"
        if ok and not dst.exists():
            path.replace(dst)
            new += 1
    return new


def missing():
    return [k for k in slots() if k is not None and not (BANK / f"c{k[0]}_f{k[1]:03d}.png").exists()]


def capture(attempts=4, fresh=True):
    sdk, key = sdk_and_key()
    print("building the store build...")
    build(sdk, key)
    if not simulator_running():
        print("opening the simulator...")
        subprocess.Popen([str(sdk / "bin" / "simulator.exe")], cwd=sdk / "bin",
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(10)
    OUT.mkdir(parents=True, exist_ok=True)
    if fresh:
        for f in BANK.glob("*.png"):
            f.unlink()
    left = missing()
    if not left:
        return
    for n in range(1, attempts + 1):
        minutes = (len(slots()) * SLOT_MS + 6000) / 60000
        print(f"play {n}: {len(left)} frames to capture, {minutes:.1f} min")
        got = bank_good_frames(run_once(sdk))
        left = missing()
        print(f"  {got} frames kept, {len(left)} left")
        if not left:
            return
    raise SystemExit(f"{len(left)} frames still missing after {attempts} plays, e.g. {left[:5]}")


def is_color(img, rgb):
    w, h = img.size
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            p = img.getpixel((w // 2 + i * w // 4, h // 2 + j * h // 4))
            if max(abs(p[k] - rgb[k]) for k in range(3)) >= 12:
                return False
    return True


def load_clips():
    """The frames of each clip, from the bank."""
    left = missing()
    if left:
        raise SystemExit(f"{len(left)} frames not captured: run 'capture' first")
    return [[Image.open(BANK / f"c{c}_f{f:03d}.png").convert("RGB") for f in range(n)]
            for c, n in enumerate(LENGTHS)]


# ---------------------------------------------------------------- composition

def thin(frames, durations, ranges):
    """In each [first, last[ range, keeps one frame in 2 (or in n, for a range (first, last, n)); the frame
    kept shows for the time of the ones dropped after it."""
    out, times = [], []
    for i, (f, d) in enumerate(zip(frames, durations)):
        if out and any(r[0] <= i < r[1] and (i - r[0]) % (r[2] if len(r) > 2 else 2) != 0 for r in ranges):
            times[-1] += d
        else:
            out.append(f)
            times.append(d)
    return out, times


def screens():
    clips = load_clips()
    STORE.mkdir(exist_ok=True)
    print(f"{'file':22} {'KB':>6}  notes")
    ok = True
    for clip, frames in zip(CLIPS, clips):
        a, b = clip["keep"]
        frames = frames[a:b]
        durations = gfx.frame_durations(len(frames), FRAME_MS)
        composed = [gfx.watch_shot(f, clip["text"], clip["color"], BG) for f in frames]
        still = composed[clip["still"]]
        composed, durations = thin(composed, durations, clip.get("thin", ()))
        gif = STORE / f"screen-{clip['id']}.gif"
        png = STORE / f"screen-{clip['id']}.png"
        r = gfx.save_gif(composed, durations, gif, BUDGET_KB)
        size_png = gfx.save_png(still, png, BUDGET_KB)
        gfx.contact_sheet(gif, OUT / f"screen-{clip['id']}-sheet.png")
        for path, size, note in [(gif, r["size"], f"{r['frames']} frames, {r['seconds']:.1f} s, {r['colors']} colours"),
                                 (png, size_png, "")]:
            flag = "" if size <= BUDGET_KB * 1024 else "  OVER BUDGET"
            ok = ok and not flag
            print(f"{path.name:22} {size / 1024:6.1f}  {note}{flag}")
    return ok


# ---------------------------------------------------------------- hero

# The last "clip" of the timeline is the hero image, in tiles (StoreApp.mc, CLIP_HERO): columns of
# HERO_COL px in HERO_SLOTS frames: a black one, while the app draws the column, then its HERO_ROWS
# tiles of HERO_TILE px, shown at HERO_TILE_XY on the round screen. The tiles are drawn a little wider
# (HERO_PAD) and cut back to HERO_COL: the simulator darkens the last column of pixels of a bitmap,
# which made a seam every HERO_COL px.
HERO_COL = int(re.search(r"const HERO_COL = (\d+);", _src).group(1))
HERO_TILE = int(re.search(r"const HERO_TILE = (\d+);", _src).group(1))
HERO_ROWS = int(re.search(r"const HERO_ROWS = (\d+);", _src).group(1))
HERO_SLOTS = int(re.search(r"const HERO_SLOTS = (\d+);", _src).group(1))
HERO_TILE_XY = (int(re.search(r"const HERO_TILE_X = (\d+);", _src).group(1)),
                int(re.search(r"const HERO_TILE_Y = (\d+);", _src).group(1)))
HERO_KB = 1536


def hero():
    """store/hero.png, 1440 x 720, no text: the tiles put together."""
    frames = load_clips()[len(CLIPS)]
    cols = len(frames) // HERO_SLOTS
    img = Image.new("RGB", (cols * HERO_COL, HERO_ROWS * HERO_TILE))
    x0, y0 = HERO_TILE_XY
    for f, tile in enumerate(frames):
        row = f % HERO_SLOTS - 1
        if row < 0:
            continue
        img.paste(tile.crop((x0, y0, x0 + HERO_COL, y0 + HERO_TILE)),
                  ((f // HERO_SLOTS) * HERO_COL, row * HERO_TILE))
    size = gfx.save_png(img, STORE / "hero.png", HERO_KB)
    flag = "" if size <= HERO_KB * 1024 else "  OVER BUDGET"
    print(f"{'hero.png':22} {size / 1024:6.1f}  {img.width} x {img.height}{flag}")
    return not flag


if __name__ == "__main__":
    args = sys.argv[1:]
    if args and args[0] in FLAVORS:
        select_flavor(args.pop(0))
    what = args[0] if args else "all"
    if what in ("capture", "resume", "all"):
        # resume keeps the frames already banked (same build, an interrupted capture).
        capture(fresh=what != "resume")
    ok = True
    if what in ("screens", "all"):
        ok = screens()
    if what in ("hero", "screens", "all"):
        ok = hero() and ok
    sys.exit(0 if ok else 1)
