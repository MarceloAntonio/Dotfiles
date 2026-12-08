"""Picks the Fastfetch icon whose colors best match the wallpaper (like kitty_adaptive)."""
import colorsys
import json
from pathlib import Path
import sys
from PIL import Image, ImageSequence

HOME = Path.home()
ICONS = HOME / '.config/fastfetch/icons'
CACHE = HOME / '.cache/fastfetch-adaptive'
ICON_CACHE = HOME / '.cache/fastfetch-adaptive-icons.json'  # icon colors; decoding GIFs is the slow part
BINS = 12  # hue bins; index BINS is the neutral bin (gray, near black or white)


def histogram(frames):
    hist = [0.0] * (BINS + 1)
    for frame in frames:
        frame = frame.convert('RGBA')
        frame.thumbnail((96, 96))
        alpha = frame.getchannel('A')
        rgb = frame.convert('RGB').quantize(colors=12)
        # count only opaque pixels of each quantized color
        counts = [0] * 256
        for index, a in zip(rgb.tobytes(), alpha.tobytes()):
            if a > 128:
                counts[index] += 1
        palette = rgb.getpalette()
        for index, count in enumerate(counts):
            if not count:
                continue
            h, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in palette[index * 3:index * 3 + 3]))
            if s < .12 or v < .12 or v > .95:  # same limits as kitty_adaptive.py
                hist[BINS] += count * .5
            else:
                # split between the two nearest bins, so cyan and blue still count as close
                position = h * BINS - .5
                low = int(position // 1)
                weight = count * (.15 + s)
                hist[low % BINS] += weight * (1 - (position - low))
                hist[(low + 1) % BINS] += weight * (position - low)
    total = sum(hist) or 1
    return [x / total for x in hist]


def match(a, b):
    # only real hues count (gray/black is shared by almost every icon); the product
    # favors the icon with more of the wallpaper's colors, not just a little of each
    return sum(x * y for x, y in zip(a[:BINS], b[:BINS]))


def frames(image, samples=3):
    n = getattr(image, 'n_frames', 1)
    picks = sorted({round(i * (n - 1) / max(samples - 1, 1)) for i in range(samples)})
    for i, frame in enumerate(ImageSequence.Iterator(image)):
        if i in picks:
            yield frame.copy()


def pick(wallpaper, folder):
    with Image.open(wallpaper) as image:
        image.draft('RGB', (192, 192))  # JPEG decodes already reduced, much faster
        target = histogram([image])
    try:
        cached = json.loads(ICON_CACHE.read_text())
    except (OSError, ValueError):
        cached = {}
    fresh = {}
    best, best_score = None, -1
    for path in sorted(folder.iterdir()):
        if path.suffix.lower() not in {'.gif', '.png', '.jpg', '.jpeg', '.webp'}:
            continue
        stat = path.stat()
        key = f'{path}|{stat.st_size}|{stat.st_mtime_ns}'  # an edited icon gets a new key
        hist = cached.get(key)
        if hist is None:
            try:
                with Image.open(path) as image:
                    hist = histogram(frames(image))
            except OSError:
                continue
        fresh[key] = hist
        score = match(target, hist)
        if score > best_score:
            best, best_score = path, score
    if fresh != cached:
        ICON_CACHE.parent.mkdir(parents=True, exist_ok=True)
        ICON_CACHE.write_text(json.dumps(fresh))
    return best


if __name__ == '__main__':
    wall = Path(sys.argv[1]) if len(sys.argv) > 1 else Path((HOME / '.config/hypr/.current_wallpaper').read_text().strip()).expanduser()
    folder = Path(sys.argv[2]) if len(sys.argv) > 2 else ICONS
    chosen = pick(wall, folder)
    if chosen is None:
        sys.exit(1)
    if len(sys.argv) <= 1:
        CACHE.parent.mkdir(parents=True, exist_ok=True)
        CACHE.write_text(str(chosen))
    print(chosen)
