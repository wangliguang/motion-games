#!/usr/bin/env python3
"""Turn generated raw artwork into clean RGBA game textures, plus procedural juice splatter masks."""
import os
import math
import random
import numpy as np
import cv2
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "assets", "raw")
OUT = os.path.join(ROOT, "assets", "textures")
os.makedirs(OUT, exist_ok=True)


def extract_foreground(path: str, size: int = 320) -> Image.Image:
    img = cv2.imread(path, cv2.IMREAD_COLOR)
    rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB).astype(np.float32)
    h, w = rgb.shape[:2]

    # Near-white background pixels (allow the slight warm/cool tint of generated backdrops)
    mn = rgb.min(axis=2)
    mx = rgb.max(axis=2)
    white = ((mn > 205) & ((mx - mn) < 55)).astype(np.uint8)

    # Flood fill only from the image border so white highlights inside fruit are preserved
    mask = np.zeros((h + 2, w + 2), np.uint8)
    seeds = [(0, x) for x in range(w)] + [(h - 1, x) for x in range(w)]
    seeds += [(y, 0) for y in range(h)] + [(y, w - 1) for y in range(h)]
    for sy, sx in seeds:
        if white[sy, sx]:
            cv2.floodFill(white, mask, (sx, sy), 2)
    bg = (white == 2).astype(np.uint8)

    # Soft alpha from the background mask
    bg_blur = cv2.GaussianBlur(bg * 255.0, (0, 0), 1.2) / 255.0
    alpha = np.clip(1.0 - bg_blur, 0.0, 1.0)

    # Defringe: remove white contamination from semi-transparent edge pixels
    a3 = np.clip(alpha[..., None], 0.08, 1.0)
    fg = np.clip((rgb - (1.0 - a3) * 255.0) / a3, 0.0, 255.0)
    # Keep fully opaque interior untouched
    solid = (alpha > 0.98)[..., None]
    out_rgb = np.where(solid, rgb, fg).astype(np.uint8)
    out_alpha = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)

    rgba = np.dstack([out_rgb, out_alpha])
    ys, xs = np.where(out_alpha > 16)
    if len(xs) == 0:
        raise RuntimeError("empty foreground: " + path)
    pad = 8
    x0, x1 = max(0, xs.min() - pad), min(w, xs.max() + pad)
    y0, y1 = max(0, ys.min() - pad), min(h, ys.max() + pad)
    crop = Image.fromarray(rgba[y0:y1, x0:x1], "RGBA")

    # Fit inside a square canvas, centered, with small margin for rotating
    inner = size - 24
    crop.thumbnail((inner, inner), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(crop, ((size - crop.width) // 2, (size - crop.height) // 2), crop)
    return canvas


def make_splatter(index: int, size: int = 512) -> Image.Image:
    """White RGBA juice splatter mask; Godot tints it per fruit via modulate."""
    rng = random.Random(1000 + index)
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = size * 0.5, size * 0.5

    # Plump, irregular central juice pool
    pts = []
    n = 34
    for i in range(n):
        ang = 2 * math.pi * i / n
        r = size * rng.uniform(0.17, 0.30)
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    d.polygon(pts, fill=(255, 255, 255, 235))

    # Short rounded lobes around the pool
    for _ in range(rng.randint(10, 16)):
        ang = rng.uniform(0, math.tau)
        r = size * rng.uniform(0.20, 0.36)
        x, y = cx + math.cos(ang) * r, cy + math.sin(ang) * r
        rr = rng.uniform(8.0, 22.0)
        d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=(255, 255, 255, rng.randint(180, 240)))
        # short tapered splash arm with rounded tip
        if rng.random() < 0.55:
            r1 = size * rng.uniform(0.32, 0.45)
            w0, w1 = rng.uniform(7, 14), rng.uniform(3, 7)
            px, py = math.cos(ang), math.sin(ang)
            nx, ny = -py, px
            poly = [
                (cx + px * r + nx * w0, cy + py * r + ny * w0),
                (cx + px * r1 + nx * w1, cy + py * r1 + ny * w1),
                (cx + px * r1 - nx * w1, cy + py * r1 - ny * w1),
                (cx + px * r - nx * w0, cy + py * r - ny * w0),
            ]
            d.polygon(poly, fill=(255, 255, 255, rng.randint(170, 230)))
            tip_r = w1 * 1.1
            tx, ty = cx + px * r1, cy + py * r1
            d.ellipse((tx - tip_r, ty - tip_r, tx + tip_r, ty + tip_r), fill=(255, 255, 255, 220))

    # Rounded droplets
    for _ in range(46):
        ang = rng.uniform(0, math.tau)
        r = size * rng.uniform(0.22, 0.48)
        x, y = cx + math.cos(ang) * r, cy + math.sin(ang) * r
        rr = rng.uniform(2.0, 9.0)
        d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=(255, 255, 255, rng.randint(130, 230)))

    im = im.filter(ImageFilter.GaussianBlur(1.2))
    return im


def main() -> None:
    names = [
        "watermelon", "orange", "apple", "lemon", "kiwi", "pineapple", "strawberry", "banana", "bomb",
        "watermelon_half", "orange_half", "apple_half", "lemon_half",
        "kiwi_half", "pineapple_half", "strawberry_half",
    ]
    for name in names:
        src = os.path.join(RAW, name + ".png")
        if not os.path.exists(src):
            print("MISSING", src)
            continue
        out = extract_foreground(src, 320)
        out.save(os.path.join(OUT, name + ".png"))
        print("texture", name)

    bg = Image.open(os.path.join(RAW, "dojo_bg.png")).convert("RGB")
    bg = bg.resize((1920, 1080), Image.Resampling.LANCZOS)
    arr = np.array(bg).astype(np.float32) * 0.88  # slightly darker so fruit pops
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "dojo_bg.png"))
    print("texture dojo_bg")

    for i in range(6):
        make_splatter(i).save(os.path.join(OUT, "splatter_%d.png" % i))
    print("splatter masks x6")


if __name__ == "__main__":
    main()
