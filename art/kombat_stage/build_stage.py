"""Pixel layers for the "Lo Banh Co" arena. Code-drawn, no image model.
Usage: python build_stage.py <output dir>   (1 px = 1 game pixel)"""
import math, random, sys
from pathlib import Path
from PIL import Image, ImageDraw

W = 1100
C = W // 2
rng = random.Random(7)
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def new(h, color=(0, 0, 0, 0), w=W):
    im = Image.new("RGBA", (w, h), color)
    return im, ImageDraw.Draw(im)


def dither(im, box, stops):
    """Vertical gradient between flat colours with an ordered dither."""
    x0, y0, x1, y1 = box
    cols = [tuple(int(s[i:i + 2], 16) for i in (1, 3, 5)) + (255,) for s in stops]
    for y in range(y0, y1):
        v = (y - y0) / (y1 - y0) * (len(cols) - 1)
        i = min(int(v), len(cols) - 2)
        for x in range(x0, x1):
            im.putpixel((x, y), cols[i + (v - i > (BAYER[y % 4][x % 4] + .5) / 16)])


def bricks(d, x0, y0, x1, y1, base, lights, mortar, bw=10, bh=5):
    d.rectangle([x0, y0, x1, y1], fill=mortar)
    for r, y in enumerate(range(y0, y1 + 1, bh)):
        for x in range(x0 - (r % 2) * bw // 2, x1 + 1, bw):
            a, b, e, f = max(x, x0), y, min(x + bw - 2, x1), min(y + bh - 2, y1)
            if e < a or f < b:
                continue
            col = rng.choice([base, base, base] + lights)
            d.rectangle([a, b, e, f], fill=col)
            if col != base and e > a:
                d.line([a, b, e, b], fill=lights[-1])


def sky(out):
    im, d = new(420)
    dither(im, (0, 0, W, 420), ["#0b0e26", "#141536", "#261f4c", "#442c62", "#6b3d6c", "#8a4d68"])
    for _ in range(260):
        d.point((rng.randrange(W), rng.randrange(300)), fill=rng.choice(["#cfd6ff", "#8f93c9", "#5f62a0"]))
    mx, my, r = C - 120, 215, 30
    d.ellipse([mx - r - 5, my - r - 5, mx + r + 5, my + r + 5], fill="#3b3063")
    d.ellipse([mx - r, my - r, mx + r, my + r], fill="#f3ecd0")
    for x, y, q in ((-12, -8, 7), (9, 5, 9), (-4, 15, 5), (12, -14, 4)):
        d.ellipse([mx + x - q, my + y - q, mx + x + q, my + y + q], fill="#dccfae")
    for n, (base, amp, col, rim) in enumerate(((325, 60, "#2f2550", "#46366c"), (365, 45, "#1c1836", "#2c2550"))):
        pts = [(x, base - amp * abs(math.sin(x * .013 + n * 2) * .7 + math.sin(x * .031 + n) * .3) - rng.randrange(3)) for x in range(0, W + 5, 5)]
        d.polygon([(0, 420)] + pts + [(W, 420)], fill=col)
        d.line(pts, fill=rim)
    im.save(out / "sky.png")


def temple(out):
    H = 230                                              # bottom row is the foot of the stairs
    im, d = new(H)
    top = H - 22
    bricks(d, 0, top - 78, W, top, "#4a2f3f", ["#553647", "#5f3d4c"], "#2f1e2f")
    d.rectangle([0, top - 84, W, top - 78], fill="#5d5a74")
    d.line([0, top - 84, W, top - 84], fill="#8a88a6")
    for x in range(4, W, 34):
        d.rectangle([x, top - 98, x + 17, top - 85], fill="#4e4b64")
        d.line([x, top - 98, x + 17, top - 98], fill="#7c7a98")
        d.line([x + 17, top - 97, x + 17, top - 85], fill="#34324a")
    for side in (-1, 1):
        for dx in (150, 270, 390, 510):                  # red banners with a loaf
            x = C + side * dx
            d.polygon([(x - 13, top - 74), (x + 13, top - 74), (x + 13, top - 24), (x, top - 16), (x - 13, top - 24)], fill="#8e1d2c")
            d.rectangle([x + 7, top - 74, x + 13, top - 26], fill="#6a1526")
            d.rectangle([x - 16, top - 77, x + 16, top - 74], fill="#c99a3c")
            d.line([x - 6, top - 44, x + 6, top - 52], fill="#96551f", width=7)
            d.line([x - 6, top - 45, x + 6, top - 53], fill="#e79a45", width=4)
        for dx in (100, 205, 330, 455):                  # columns
            x = C + side * dx
            d.rectangle([x - 9, top - 112, x + 9, top], fill="#5d5a74")
            d.rectangle([x - 9, top - 112, x - 6, top], fill="#8583a2")
            d.rectangle([x + 4, top - 112, x + 9, top], fill="#403e58")
            for y in range(top - 96, top - 6, 17):
                d.line([x - 9, y, x + 9, y], fill="#403e58")
            for y in (top - 118, top - 6):
                d.rectangle([x - 13, y, x + 13, y + 6], fill="#716f8c")
                d.line([x - 13, y, x + 13, y], fill="#a3a1be")
        for dx in (122, 176, 232, 300, 356):             # hooded bakers watching
            x, y = C + side * dx, top
            d.polygon([(x - 9, y), (x - 6, y - 24), (x + 6, y - 24), (x + 9, y)], fill="#241a30")
            d.ellipse([x - 6, y - 35, x + 6, y - 21], fill="#2f2340")
            d.ellipse([x - 4, y - 32, x + 4, y - 22], fill="#0d0914")
            d.point([(x - 2, y - 28), (x + 2, y - 28)], fill="#ffb02e")
            d.line([x - 9, y, x - 6, y - 24], fill="#44345a")
    # the giant oven
    d.polygon([(C - 26, top - 128), (C + 26, top - 128), (C + 18, 0), (C - 18, 0)], fill="#2f1e2f")
    for y in range(0, top - 126, 5):
        w = int(18 + 8 * y / (top - 128))
        bricks(d, C - w, y, C + w, y + 4, "#7a4038", ["#8b4c3e", "#a05c46"], "#4a262c")
    bricks(d, C - 72, top - 122, C + 72, top, "#7a4038", ["#8b4c3e", "#a05c46"], "#4a262c", 12, 6)
    d.rectangle([C + 60, top - 122, C + 72, top], fill="#5a2f30")
    d.rectangle([C - 80, top - 130, C + 80, top - 121], fill="#716f8c")
    d.line([C - 80, top - 130, C + 80, top - 130], fill="#a3a1be")
    d.line([C - 80, top - 121, C + 80, top - 121], fill="#403e58")
    for r, col in ((48, "#403e58"), (46, "#807e9b"), (38, "#2a0f12"), (36, "#7a1d10"), (31, "#c43c12"), (24, "#f07a1c"), (15, "#ffc24a")):
        d.pieslice([C - r, top - 48 - r, C + r, top - 48 + r], 180, 360, fill=col)
        d.rectangle([C - r, top - 48, C + r, top - 4], fill=col)
    for i in range(1, 12):
        a = math.pi * i / 12
        d.line([C + math.cos(a) * 39, top - 48 - math.sin(a) * 39, C + math.cos(a) * 46, top - 48 - math.sin(a) * 46], fill="#403e58")
    d.rectangle([C - 52, top - 9, C + 52, top], fill="#5d5a74")
    d.line([C - 52, top - 9, C + 52, top - 9], fill="#a3a1be")
    for x in range(C - 34, C + 35, 17):
        d.line([x - 5, top - 12, x + 5, top - 13], fill="#96551f", width=7)
        d.line([x - 5, top - 13, x + 5, top - 14], fill="#e79a45", width=4)
    d.ellipse([C - 13, top - 119, C + 13, top - 97], fill="#a87a2c")
    d.ellipse([C - 11, top - 118, C + 11, top - 99], fill="#e0b04a")
    d.line([C - 6, top - 106, C + 6, top - 111], fill="#96551f", width=5)
    for i in range(3):                                   # stairs
        y = top + i * 7
        d.rectangle([0, y, W, H], fill=["#555270", "#4b4863", "#413e57"][i])
        d.line([0, y, W, y], fill=["#8583a2", "#716f8c", "#5f5c78"][i])
        for x in range(rng.randrange(20), W, 46):
            d.line([x, y + 1, x, y + 6], fill="#34324a")
    im.save(out / "temple.png")


def floor(out):
    im, d = new(260)
    d.rectangle([0, 0, W, 260], fill="#4a4258")
    y, h, row = 0, 5, 0
    while y < 260:
        pitch = 36 + row * 9
        for k in range(-W // pitch, W // pitch + 2):
            x = C + k * pitch + (row % 2) * pitch // 2
            d.rectangle([x, y, x + pitch - 2, y + h - 2], fill=rng.choice(["#544b63", "#4f475e", "#5a5069", "#4a4258"]))
            d.line([x, y, x + pitch - 2, y], fill="#6d627d")
            if rng.random() < .3:
                cx = x + rng.randrange(4, pitch - 8)
                d.line([cx, y + 2, cx + rng.randrange(2, 6), y + h - 3], fill="#3a3347")
        d.line([0, y + h - 1, W, y + h - 1], fill="#332c40")
        y, h, row = y + h, h + 4, row + 1
    d.line([0, 0, W, 0], fill="#2a2436")
    im.save(out / "floor.png")


def small(out):
    im, d = new(48, w=32)                                # brazier, foot at the bottom row
    d.rectangle([14, 22, 17, 44], fill="#403e58")
    d.line([14, 22, 14, 44], fill="#716f8c")
    d.polygon([(4, 12), (27, 12), (21, 23), (10, 23)], fill="#4e4b64")
    d.rectangle([3, 10, 28, 13], fill="#716f8c")
    d.line([3, 10, 28, 10], fill="#ffb35a")
    d.polygon([(8, 47), (23, 47), (18, 42), (13, 42)], fill="#4e4b64")
    im.save(out / "brazier.png")
    im, d = new(96, w=96)
    for r, a in ((46, 16), (36, 22), (26, 30), (15, 42)):
        lay, e = new(96, w=96)
        e.ellipse([48 - r, 48 - r, 47 + r, 47 + r], fill=(255, 130, 50, a))
        im = Image.alpha_composite(im, lay)
    im.save(out / "glow.png")
    im, d = new(10, w=48)
    d.ellipse([2, 1, 45, 8], fill=(12, 8, 20, 120))
    d.ellipse([9, 2, 38, 7], fill=(12, 8, 20, 170))
    im.save(out / "shadow.png")
    # Hit sparks, blow travelling right. Rows: light, heavy, cut. 5 frames of 96 px.
    im, d = new(288, w=480)
    r2 = random.Random(3)
    for row, size in enumerate((24, 42, 28)):
        rays = [(a + r2.uniform(-.18, .18), r2.uniform(.6, 1) * (1 if math.cos(a) > .2 else .62)) for a in (math.tau * i / 11 for i in range(11))]
        for f in range(5):
            ox, oy = f * 96 + 48, row * 96 + 48
            at = lambda a, r: (ox + math.cos(a) * r, oy + math.sin(a) * r)

            def star(r, inner, col):
                pts = []
                for i, (a, k) in enumerate(rays):
                    b = rays[(i + 1) % 11][0] + (math.tau if i == 10 else 0)
                    pts += [at(a, r * k), at((a + b) / 2, inner)]
                d.polygon(pts, fill=col)

            def slit(half, w, col):
                a = -.7
                d.polygon([at(a, half), at(a + math.pi / 2, w), at(a + math.pi, half), at(a - math.pi / 2, w)], fill=col)

            if row == 2:
                half, w = ((22, 3), (33, 4), (35, 2), (30, 1), (0, 0))[f]
                if half:
                    slit(half, w + 2, ("#ffd98a", "#ff8a2e", "#e0482a", "#8e1f24")[f])
                    slit(half * .8, w, ("#ffffff", "#ffffff", "#ffe9a0", "#ff8a2e")[f])
            elif f == 0:
                star(size * .7, size * .32, "#ffffff")
            elif f == 1:
                star(size, size * .34, "#ff8a2e")
                star(size * .82, size * .28, "#ffd45e")
                star(size * .56, size * .2, "#ffffff")
            elif f == 2:
                star(size, size * .16, "#e0482a")
                star(size * .7, size * .1, "#ffd45e")
            if f >= 2:                                   # the burst breaks into flying streaks
                for a, k in rays:
                    r = size * k * (.75 + .12 * f)
                    d.line([at(a, r), at(a, min(47, r + size * (.3, .22, .1)[f - 2]))], fill=("#ffe9a0", "#ff8a2e", "#8e1f24")[f - 2], width=(3, 2, 1)[f - 2])
    im.save(out / "spark.png")
    im, d = new(72, w=216)                               # 3 frame slash, opens to the right
    for f, (a0, a1, thick) in enumerate(((-85, 45, 18), (-65, 74, 13), (-10, 80, 6))):
        for col, k in (("#ffffff70", 1.0), ("#ffffff", .55)):
            outer, inner = [], []
            for i in range(25):
                q = i / 24
                a, w = math.radians(a0 + (a1 - a0) * q), thick * k * math.sin(math.pi * q ** .6)
                outer.append((f * 72 + 34 + math.cos(a) * 34, 36 + math.sin(a) * 34))
                inner.append((f * 72 + 34 + math.cos(a) * (34 - w), 36 + math.sin(a) * (34 - w)))
            d.polygon(outer + inner[::-1], fill=col)
    im.save(out / "slash.png")
    im, d = new(9, w=18)
    d.ellipse([0, 1, 17, 8], fill="#4a2412")
    d.ellipse([1, 2, 16, 7], fill="#d98e3f")
    d.line([4, 3, 12, 3], fill="#f7c777")
    d.point([(5, 5), (6, 4), (9, 5), (10, 4), (13, 5)], fill="#96551f")
    im.save(out / "loaf.png")


out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
for make in (sky, temple, floor, small):
    make(out)
