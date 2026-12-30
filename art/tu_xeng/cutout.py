"""Cuts the beast side view of ../ref/tu_xeng.png into jointed parts and poses them.
Coordinates are pixels inside BOX of the supplied sheet."""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
import build_te_van as base
from build_te_van import AX, AY, H, S, W, cap, ik, polar

BOX = (632, 432, 868, 718)
SCALE = .25                 # sheet px to game px
U = SCALE / S               # sheet px to pose units
Q = 4                       # supersampling
# outline, joint, point the part aims at
PARTS = {
    "tail": ([(3, 206), (30, 200), (52, 178), (64, 172), (68, 192), (45, 210), (15, 220), (3, 218)], (62, 183), (10, 213)),
    "scarf": ([(56, 70), (80, 44), (100, 34), (102, 46), (84, 62), (72, 90), (58, 96)], (96, 42), (63, 78)),
    "scarf2": ([(12, 118), (24, 80), (56, 66), (70, 62), (72, 86), (50, 116), (36, 138), (30, 136), (36, 104)], (65, 76), (28, 112)),
    "head": ([(118, 24), (140, 8), (180, 8), (206, 36), (230, 54), (228, 66), (208, 80), (172, 74), (160, 78), (140, 56)], (140, 48), (222, 58)),
    "torso": ([(92, 40), (106, 24), (122, 18), (132, 26), (150, 54), (174, 76), (168, 92), (160, 100), (152, 122), (138, 136), (128, 172), (106, 172), (92, 180), (82, 202),
               (76, 206), (66, 216), (62, 180), (50, 184), (62, 156), (66, 124), (72, 84), (84, 58)], (97, 150), (126, 45)),
    "upper": ([(90, 62), (102, 51), (124, 50), (140, 62), (143, 84), (132, 104), (127, 124), (112, 134), (92, 132), (88, 118), (88, 92)], (115, 74), (108, 126)),
    "fore": ([(78, 116), (98, 124), (100, 108), (112, 114), (116, 108), (134, 122), (152, 156), (150, 166), (130, 174), (108, 158), (96, 146)], (110, 128), (140, 164)),
    "claws": ([(126, 166), (150, 156), (172, 178), (188, 216), (180, 218), (178, 232), (162, 234), (146, 228), (134, 208), (126, 184)], (139, 165), (163, 212)),
    "thigh": ([(82, 150), (128, 150), (133, 176), (134, 200), (140, 216), (128, 230), (112, 226), (92, 212), (82, 192)], (104, 158), (126, 208)),
    "shin": ([(90, 212), (112, 206), (138, 214), (130, 230), (108, 246), (84, 240)], (122, 216), (95, 243)),
    "foot": ([(84, 234), (108, 243), (118, 256), (138, 262), (150, 274), (134, 281), (96, 278), (72, 250), (74, 240)], (95, 243), (140, 270)),
}
DIST = lambda p: math.dist(p[1], p[2]) * U


SHEET = Image.open(Path(__file__).resolve().parent.parent / "ref" / "tu_xeng.png").convert("RGB")


def cut(box, poly, paint=None):
    """One part of the sheet: colours lifted, drawing under other limbs painted in, backdrop removed."""
    sheet = SHEET.crop(box)
    rgb = np.asarray(sheet).astype(int)
    backdrop = (rgb[..., 1] - rgb[..., 0] > 7) & (rgb[..., 2] - rgb[..., 0] > 11)
    # The art is dark and the arena is too: lift shadows and colour so it reads at 60 px.
    art = Image.fromarray((255 * (np.asarray(sheet) / 255) ** .74).astype(np.uint8))
    art = ImageEnhance.Contrast(ImageEnhance.Color(art).enhance(1.9)).enhance(1.3)
    art = art.filter(ImageFilter.UnsharpMask(5, 130, 0))
    plain = np.asarray(art)
    if paint:
        paint(ImageDraw.Draw(art))
    mask = Image.new("L", sheet.size)
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    m = np.asarray(mask) > 0
    # Backdrop is only removed where it touches the outside of the cut.
    out = ~m
    while True:
        grown = out | (base.grow(out) & backdrop)
        if (grown == out).all():
            break
        out = grown
    out &= ~(m & (np.asarray(art) != plain).any(2))      # painted areas always stay
    return Image.fromarray(np.dstack([np.asarray(art), np.where(m & ~out, 255, 0).astype(np.uint8)]))


def vest(d):                                             # the vest behind the near arm
    d.polygon([(86, 60), (104, 48), (138, 60), (150, 96), (138, 138), (128, 170), (98, 168), (97, 152), (88, 120)], fill="#3d3a5c")
    d.polygon([(66, 134), (100, 137), (140, 134), (134, 152), (100, 153), (66, 147)], fill="#6b3a86")
    d.line([(110, 50), (128, 134)], fill="#2a2742", width=5)


ART = {name: cut(BOX, part[0], vest if name == "torso" else None) for name, part in PARTS.items()}
SCALES = {}                                              # parts that are not at SCALE
# Ramps grown from the swatches printed on the sheet, light to dark.
RAMPS = {
    "fur": ("#a08672", "#6f5648", "#453230"), "deep": ("#8a6f5e", "#584339", "#2c2024"), "navy": ("#5b6092", "#363a62", "#1f2038"),
    "purple": ("#9455b0", "#643483", "#3e2452"), "red": ("#e8504e", "#b3232f", "#6e1526"), "steel": ("#dfe8f0", "#93a0b0", "#525f74"),
    "claw": ("#fff0cc", "#dcbc8c", "#96734f"), "skin": ("#eba593", "#b8705f", "#74443f"), "eye": ("#ffe9a0", "#ffb733", "#c47a1c"),
}
for name, ramp in RAMPS.items():                         # registers the colours with the palette check
    base.RAMP["art_" + name] = ramp
PALETTE = np.array([base.rgb(c) for n, ramp in RAMPS.items() if n != "eye" for c in ramp])


def tone(rgb):
    """Splits brightness from hue, hue weighted up so fur, steel and cloth stay apart."""
    r, g, b = (rgb[..., k].astype(float) for k in range(3))
    return np.stack([.3 * r + .59 * g + .11 * b, (r - g) * 1.5, (b - g) * 1.5], -1)


def put(canvas, name, x, y, deg, shade=1.0, spread=1.0):
    """Places a part with its joint at x, y (pose units) aiming at deg; spread widens it across its axis."""
    _, a, b = PARTS[name]
    rest = math.degrees(math.atan2(a[1] - b[1], b[0] - a[0]))
    t = math.radians(deg - rest)
    cx, cy, k = (AX + x * S) * Q, (AY - y * S) * Q, 1 / (SCALES.get(name, SCALE) * Q)
    c, s = math.cos(t) * k, math.sin(t) * k
    im = ART[name]
    # Inverse map from canvas to sheet.
    m = np.array([[c, -s], [s, c]])
    if spread != 1.0:
        r = math.radians(-rest)
        turn = np.array([[math.cos(r), -math.sin(r)], [math.sin(r), math.cos(r)]])
        m = turn @ np.diag([1, 1 / spread]) @ turn.T @ m
    o = np.array(a) - m @ np.array([cx, cy])
    im = im.transform(canvas.size, Image.AFFINE, (*m[0], o[0], *m[1], o[1]), Image.BICUBIC)
    if shade != 1.0:
        r, g, b_, al = im.split()
        im = Image.merge("RGBA", [r.point(lambda v: int(v * shade)), g.point(lambda v: int(v * shade)), b_.point(lambda v: int(v * (shade + .08))), al])
    canvas.alpha_composite(im)


ang = lambda x1, y1, x2, y2: math.degrees(math.atan2(y2 - y1, x2 - x1))


def settle(c, im, palette):
    """Brings the posed parts down to game pixels in the given colours."""
    small = np.asarray(im.resize((W, H), Image.BOX)).astype(int)
    solid = small[..., 3] >= 120
    solid[AY:] = False
    flat = small[solid][:, :3]
    near = ((tone(flat)[:, None] - tone(palette)[None]) ** 2).sum(2).argmin(1)
    c.px[solid] = np.concatenate([palette[near], np.full((len(near), 1), 255)], 1).astype(np.uint8)


def body(c, p):
    im = Image.new("RGBA", (W * Q, H * Q))
    hx, hy, up = p["x"], p["y"] * 1.42, 90 - p["lean"]
    back, front = up + 90, up - 90
    at = lambda q: polar(*polar(hx, hy, up, (150 - q[1]) * U), front, (q[0] - 97 - (150 - q[1]) * .28) * U)
    neck, shoulder = at(PARTS["head"][1]), at(PARTS["upper"][1])

    def arm(hand, v, off, shade):
        sx, sy = polar(*shoulder, front, off)
        ex, ey, x, y = ik(sx, sy, sx + hand[0] * 1.3, sy + hand[1] * 1.3, DIST(PARTS["upper"]), DIST(PARTS["fore"]) + 5, -1)
        a = ang(ex, ey, x, y)
        wx, wy = polar(ex, ey, a, DIST(PARTS["fore"]))
        # Claws drag behind the hand and fan out with speed.
        drag = v[0] * math.sin(math.radians(a)) - v[1] * math.cos(math.radians(a))
        put(im, "claws", wx, wy, a + 8 + max(-38, min(38, drag * 9)), shade, min(1.1, .74 + math.hypot(*v) * .09))
        put(im, "fore", ex, ey, a, shade)
        c.marks["nh" if shade == 1 else "fh"], c.marks["sh"] = c.pt(*polar(wx, wy, a, 9)), c.pt(sx, sy)
        put(im, "upper", sx, sy, ang(sx, sy, ex, ey), shade)
        return x, y

    def leg(foot, roll, off, shade):
        x0, y0 = polar(hx, hy - .5, front, off)
        kx, ky, x, y = ik(x0, y0, foot[0] * 1.25, foot[1] + 2.4, DIST(PARTS["thigh"]), DIST(PARTS["shin"]), 1)
        put(im, "foot", x, y, roll - 31, shade)
        c.marks["nf" if shade == 1 else "ff"], c.marks["hip"] = c.pt(*polar(x, y, roll, 4)), c.pt(x0, y0)
        put(im, "shin", kx, ky, ang(kx, ky, x, y), shade)
        put(im, "thigh", x0, y0, ang(x0, y0, kx, ky), shade)

    put(im, "tail", *at((66, 172)), p["tail"] + p["curl"] * .5 + 10)
    still = (0, 0)
    arm(p["fh"], p.get("fv", still), 5, .62)
    leg(p["ff"], p["fr"], 3, .62)
    sway = p["wave"] + (p["tail"] - 200) * .8 - p["lean"] * .5
    root = at(PARTS["scarf"][1])
    knot = polar(*root, 222 + sway * .6, DIST(PARTS["scarf"]))
    put(im, "scarf2", *knot, 222 + sway * 1.5)
    put(im, "scarf", *root, 222 + sway * .6)
    leg(p["nf"], p["nr"], -1, 1.0)
    put(im, "head", *neck, p["head"] - p["lean"] * .6 - 7)
    put(im, "torso", hx, hy, up - 1)
    # Where the eye of the sheet lands after the head turned.
    tilt = p["head"] - p["lean"] * .6
    ex, ey = polar(*polar(*neck, tilt, (187 - 140) * U), tilt + 90, (48 - 42) * U)
    under, im = im, Image.new("RGBA", im.size)
    hand = arm(p["nh"], p.get("nv", still), 0, 1.0)
    covered = np.asarray(im.resize((W, H), Image.BOX))[..., 3] > 60
    under.alpha_composite(im)
    im = under
    settle(c, im, PALETTE)
    if not p["blink"]:
        q = c.pt(ex, ey)
        x, y = round(q[0]), round(q[1])
        if y < AY - 1 and not covered[y, x]:
            c.px[y, x - 1:x + 2] = [base.rgb(RAMPS["eye"][k]) + (255,) for k in (1, 0, 1)]
    if p.get("bread"):
        c.part([cap(hand[0] + 1, hand[1] + 1, hand[0] + 10, hand[1] + 7, 3)], "loaf")
