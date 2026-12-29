"""Te Van, an original pangolin fighter. Code-drawn pixel art, no image model.
Usage: python build_te_van.py <new output dir>
Pose units: x forward, y up from the ground, angles in degrees."""
import json, math, sys
from multiprocessing import Pool
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

W, H, AX, AY, S, SS = 192, 136, 92, 122, 1.3, 6
RAMP = {  # light, mid, dark
    "scale": ("#e8a05a", "#b8682f", "#74381f"), "scale_far": ("#b8682f", "#8a4a26", "#532819"),
    "skin": ("#f6dfb4", "#dcb583", "#a37650"), "skin_far": ("#dcb583", "#b48a60", "#805a40"),
    "cloth": ("#4a5486", "#323a63", "#1f2443"), "cloth_far": ("#323a63", "#262c4e", "#191d38"),
    "teal": ("#6fe0c6", "#2aa79b", "#176b70"), "teal_far": ("#2aa79b", "#1d7f80", "#125357"),
    "dirt": ("#a5835a", "#7a5a3c", "#4d3828"),
}
INK, WHITE = "#14121f", "#fff6e0"
rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def shift(m, dx, dy):
    o = np.zeros_like(m)
    h, w = m.shape
    o[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = m[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return o


def grow(m):
    return m | shift(m, 1, 0) | shift(m, -1, 0) | shift(m, 0, 1) | shift(m, 0, -1)


class Canvas:
    def __init__(self, flip=False):
        self.px = np.zeros((H, W, 4), np.uint8)
        self.f = -1 if flip else 1

    def pt(self, x, y):
        return AX + self.f * x * S, AY - y * S

    def part(self, shapes, ramp, line=True):
        im = Image.new("L", (W * SS, H * SS))
        d = ImageDraw.Draw(im)
        for sh in shapes:
            if sh[0] == "poly":
                d.polygon([tuple(v * SS for v in self.pt(*p)) for p in sh[1]], fill=255)
                continue
            _, x1, y1, x2, y2, r1, r2 = sh
            n = max(2, int(math.hypot(x2 - x1, y2 - y1) * 3))
            for i in range(n + 1):
                t = i / n
                cx, cy = self.pt(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)
                r = (r1 + (r2 - r1) * t) * S
                d.ellipse([(cx - r) * SS, (cy - r) * SS, (cx + r) * SS, (cy + r) * SS], fill=255)
        m = np.asarray(im.resize((W, H), Image.BOX)) >= 128
        light, mid, dark = (rgb(c) + (255,) for c in RAMP[ramp])
        if line:
            self.px[grow(m) & ~m & (self.px[..., 3] > 0)] = dark
        self.px[m] = mid
        # Bigger forms get a deeper shadow; its edge is dithered so the volume reads as round.
        deep = max(1, round(math.sqrt(m.sum()) * .16))
        core, soft = m & ~shift(m, -deep, -deep), m & ~shift(m, -deep - 1, -deep - 2)
        checker = np.indices(m.shape).sum(0) % 2 == 0
        self.px[core | (soft & checker & (deep > 2))] = dark
        self.px[m & ~shift(m, 1, 2) & ~core] = light

    def dot(self, x, y, color, w=1, h=1):
        cx, cy = self.pt(x, y)
        self.px[round(cy):round(cy) + h, round(cx):round(cx) + w] = rgb(color) + (255,)

    def finish(self):
        a = self.px[..., 3] > 0
        self.px[grow(a) & ~a] = rgb(INK) + (255,)
        return Image.fromarray(self.px)


def cap(x1, y1, x2, y2, r1, r2=None):
    return ("cap", x1, y1, x2, y2, r1, r1 if r2 is None else r2)


def polar(x, y, deg, d):
    return x + math.cos(math.radians(deg)) * d, y + math.sin(math.radians(deg)) * d


def ik(ax, ay, bx, by, l1, l2, side):
    dx, dy = bx - ax, by - ay
    d = max(math.hypot(dx, dy), 0.01)
    c = min(max(d, abs(l1 - l2) + 0.1), l1 + l2 - 0.1)
    bx, by = ax + dx / d * c, ay + dy / d * c
    a = math.atan2(dy, dx) + side * math.acos((l1 * l1 + c * c - l2 * l2) / (2 * l1 * c))
    return ax + math.cos(a) * l1, ay + math.sin(a) * l1, bx, by


# hands are relative to the shoulder; feet are ankle positions relative to the root
STANCE = dict(x=0, y=20, lean=14, head=-4, nh=(8, -6), fh=(13, -3), nf=(-9, 4), ff=(9, 4), nr=0, fr=0,
              tail=232, curl=-13, wave=0, rot=0, blink=0)


def draw(p):
    p = {**STANCE, **p}
    c = Canvas(p.get("flip", False))
    if "ball" in p:
        ball(c, *p["ball"], p["rot"])
    elif not p.get("hidden"):
        body(c, p)
    if p.get("bury"):
        c.px[AY:] = 0
    for x, y, r in p.get("dirt", []):
        c.part([cap(x, y, x, y, r)], "dirt")
    if "mound" in p:
        x, r = p["mound"]
        c.part([("poly", [(x - r, .8), (x - r * .55, r * .4), (x, r * .62), (x + r * .6, r * .36), (x + r, .8)])], "dirt")
    return c.finish()


def ball(c, x, y, r, rot):
    c.part([cap(x, y, x, y, r)], "scale")
    for ring, n, size in ((.72, 9, .36), (.36, 6, .32)):
        for i in range(n):
            q = polar(x, y, -rot - i * 360 / n, r * ring)
            c.part([cap(*q, *q, r * size)], "scale" if i % 3 else "scale_far")
    q = polar(x, y, -rot, r * .15)
    c.part([cap(*q, *polar(x, y, -rot, r * .8), r * .2, r * .1)], "teal")


def leg(c, hx, hy, foot, roll, far):
    s = "_far" if far else ""
    kx, ky, fx, fy = ik(hx, hy, foot[0], foot[1], 10, 10, 1)
    ky = max(ky, 5)
    toe = polar(fx, fy - 1, roll, 6)
    c.part([cap(fx - 1, fy - .7, *toe, 2.6, 2.2)], "skin" + s)
    c.part([cap(kx, ky, fx, fy, 3.1, 2.5)], "teal" + s)
    c.part([cap(hx, hy, kx, ky, 5.2, 3.9)], "cloth" + s)


def arm(c, sx, sy, hand, far):
    s = "_far" if far else ""
    ex, ey, x, y = ik(sx, sy, sx + hand[0], sy + hand[1], 9.5, 10, -1)
    c.part([cap(sx, sy, ex, ey, 3.4, 2.7)], "skin" + s)
    c.part([cap(ex, ey, x, y, 2.8, 2.6)], "teal" + s)
    a = math.degrees(math.atan2(y - ey, x - ex))
    q = polar(x, y, a, 2.2)
    c.part([cap(*q, *q, 3.7)], "skin" + s)
    c.part([cap(sx - .5, sy + .8, sx - .5, sy + .8, 4.4)], "scale" + s)


def body(c, p):
    hx, hy, up = p["x"], p["y"], 90 - p["lean"]
    nx, ny = polar(hx, hy, up, 19)                       # neck
    sx, sy = polar(hx, hy, up, 15)                       # shoulders
    back = up + 90
    seg, x, y, a = [], *polar(hx, hy, back, 3), p["tail"]
    for i in range(11):                                  # tail, tip painted first so scales overlap
        seg.append((x, y, 6.6 - i * .48))
        x, y = polar(x, y, a, 4.3)
        a += p["curl"]
    for x, y, r in reversed(seg):
        y = max(y, r + .8)
        c.part([cap(x, y, x, y, r)], "scale")
    arm(c, *polar(sx, sy, up - 90, 3), p["fh"], True)
    leg(c, *polar(hx, hy, up - 90, 2), p["ff"], p["fr"], True)
    for i, w in enumerate((0, 9)):                       # scarf ends
        q1 = polar(nx, ny, 172 + p["wave"] + w, 9)
        q2 = polar(*q1, 196 - p["wave"] * 1.5 + w * 2, 9)
        c.part([cap(nx, ny, *q1, 1.8, 2.1), cap(*q1, *q2, 2.1, 1.5)], "teal_far" if i else "teal")
    b1, b2 = polar(hx, hy, up - 90, 1.5), polar(sx, sy, up - 90, 1.5)
    c.part([cap(*b1, *b2, 6.6, 7.2)], "skin")
    for i in range(5):                                   # back plates
        q = polar(*polar(hx, hy, up, i * 4.1 - 1), back, 4.6)
        c.part([cap(*q, *q, 5.3)], "scale")
    c.part([cap(*polar(hx, hy + .5, back, 4.5), *polar(hx, hy + .5, up - 90, 5.5), 2.6)], "teal")
    leg(c, *polar(hx, hy - 1, back, 2), p["nf"], p["nr"], False)
    f = p["head"] - p["lean"] * .35                      # facing angle of the snout
    cx, cy = polar(nx, ny, up - 8, 6)
    c.part([cap(cx, cy, *polar(cx, cy, f - 8, 13), 6.2, 1.9)], "skin")
    for ang, d, r in ((f + 205, 4.6, 4.3), (f + 160, 4.4, 4.5), (f + 115, 4, 4.4), (f + 68, 4.4, 3.4)):
        q = polar(cx, cy, ang, d)
        c.part([cap(*q, *q, r)], "scale")
    q = polar(cx, cy, f + 195, 1.4)
    c.part([cap(*q, *q, 1.9)], "skin_far")               # ear
    ex, ey = polar(cx, cy, f + 12, 4.4)
    if p["blink"]:
        c.dot(ex, ey, INK, 3, 1)
    else:
        c.dot(ex, ey, INK, 2, 3)
        c.dot(ex, ey, WHITE)
    c.dot(*polar(cx, cy, f - 8, 13.6), INK, 2, 2)
    c.part([cap(*polar(nx, ny, back, 4), *polar(nx, ny, up - 90, 4.5), 2.7)], "teal")
    arm(c, *polar(sx, sy, back, 1.5), p["nh"], False)


def mix(a, b, t):
    a, b = {**STANCE, **a}, {**STANCE, **b}
    lerp = lambda u, v: tuple(i + (j - i) * t for i, j in zip(u, v)) if isinstance(u, tuple) else u + (v - u) * t
    return {**a, **{k: lerp(a[k], b[k]) for k in STANCE}}


NO_ENTRY = {"hurt", "gut", "knockdown", "get_up", "air_heel", "air_claw"}     # do not start from the idle stance


def animate(name, is_loop, keys, events):
    """Turns key poses into eased frames. Clip length and event times stay exactly as authored.
    Before a strike (a key under 4 ticks) the body keeps winding up; after it, it overshoots and settles."""
    extras = lambda p: {k: v for k, v in p.items() if k not in STANCE}
    out, at = [], {}
    n = len(keys)
    for i, (ticks, p) in enumerate(keys):
        at[i] = len(out)
        after = keys[(i + 1) % n] if is_loop or i + 1 < n else None
        before = keys[i - 1] if i else ((0, {}) if name not in NO_ENTRY and not is_loop else None)
        near = lambda k: k is not None and extras(k[1]) == extras(p) and "ball" not in p and "hidden" not in p
        if ticks < 4 or not (near(after) or near(before)):
            out.append((ticks, p))
            continue
        step = max(2, ticks // 2) if is_loop else 2
        starts = list(range(0, ticks - step + 1, step))
        for k, t in enumerate(starts):
            u = t / ticks
            if is_loop:
                q = mix(p, after[1], u) if near(after) else p
            else:
                q = {**STANCE, **p}
                if near(before) and t < 4:
                    if i and before[0] < 4:              # strike lands: overshoot, then settle
                        q = mix(before[1], p, (1.18, 1.07)[k])
                    elif not i:                          # leave the stance quickly
                        q = mix(before[1], p, (.55, .9)[k])
                if near(after) and t >= 4 or near(after) and i and before and before[0] >= 4:
                    if after[0] < 4:                     # wind up a little further
                        q = mix(p, after[1], -.22 * u)
                    else:
                        v = max(0, (t - 2) / (ticks - 2))
                        q = mix(p, after[1], v * v * (3 - 2 * v))
            out.append(((starts + [ticks])[k + 1] - t, {**q, **extras(p)}))
    return is_loop, follow(out, is_loop), {at[k]: v for k, v in events.items()}


def follow(frames, is_loop):
    """Scarf, tail and head trail behind the body on damped springs; hand speed is kept for the wrists."""
    clamp = lambda v, lo, hi: max(lo, min(hi, v))
    swing = speed = 0.0
    last = None
    for turn in range(3 if is_loop else 1):              # loops run in until the motion repeats
        out = []
        for ticks, p in frames:
            if "ball" in p or "hidden" in p:
                last, swing, speed = None, 0.0, 0.0
                out.append((ticks, p))
                continue
            p = {**STANCE, **p}
            a = math.radians(p["lean"])
            neck = (p["x"] + math.sin(a) * 18, p["y"] + math.cos(a) * 18)
            now = (neck, p["lean"], [(neck[0] + p[h][0], neck[1] + p[h][1]) for h in ("nh", "fh")])
            was = last or now
            dx, dy = (now[0][0] - was[0][0]) / ticks, (now[0][1] - was[0][1]) / ticks
            goal = clamp(-26 * dx + 30 * dy, -60, 60)
            for _ in range(ticks):
                speed = (speed + (goal - swing) * .13) * .8
                swing += speed
            turned = clamp((p["lean"] - was[1]) / ticks * 1.6, -12, 12)
            hands = {k: ((n[0] - w[0]) / ticks, (n[1] - w[1]) / ticks) for k, n, w in zip(("nv", "fv"), now[2], was[2])}
            out.append((ticks, {**p, "wave": p["wave"] + clamp(swing, -60, 60), "tail": p["tail"] - clamp(swing * .3, -14, 14), "head": p["head"] + turned, **hands}))
            last = now
    return out


def loop(n, fn):
    return [fn(i / n * math.tau) for i in range(n)]


def run(t, y, stride, lift, **pose):
    """Sprint cycle: short ground contact, heel kicked up behind, both feet off the ground between steps."""
    def foot(ph):
        u = (ph / math.tau) % 1
        if u < .36:
            return (stride * (1 - 2 * u / .36), 4), -30 * max(0, u - .22) / .14
        v = (u - .36) / .64
        x = -stride - 3 * math.sin(math.pi * min(1, v * 2)) + 2 * stride * v * v * (3 - 2 * v)
        return (x, 4 + lift * math.sin(math.pi * v ** .8)), -75 * math.sin(math.pi * v ** .7)
    (nf, nr), (ff, fr) = foot(t), foot(t + math.pi)
    return dict(dict(y=y + 1.6 * math.sin(2 * t - 1), nf=nf, nr=nr, ff=ff, fr=fr, wave=-12 + 8 * math.sin(t),
                     nh=(2 - 10 * math.cos(t), -4), fh=(6 + 9 * math.cos(t), -2)), **pose)


def drop_kick(crouch, y):
    """The kick every fighter knows: both feet, body flat in the air."""
    kick = dict(x=6, y=y + 5, lean=-64, head=26, nf=(30, y + 7), ff=(28, y + 2), nr=62, fr=55, nh=(-5, 5), fh=(3, 8), wave=-15)
    coil = dict(crouch, x=-4, lean=crouch["lean"] + 14, nh=(-7, -4), fh=(-2, -6))
    return False, [(6, coil), (2, mix(coil, kick, .6)), (8, kick), (6, crouch), (5, {})], {2: "hit"}


def walk(t):
    def foot(ph):
        u = (ph / math.tau) % 1
        if u < .5:
            return (10 - 40 * u, 4), 0
        v = (u - .5) * 2
        return (-10 + 20 * v, 4 + 5.5 * math.sin(math.pi * v)), -28 * math.sin(math.pi * v)
    (nf, nr), (ff, fr) = foot(t), foot(t + math.pi)
    return dict(y=19.3 - .9 * math.cos(2 * t), lean=12, nf=nf, nr=nr, ff=ff, fr=fr, tail=232 + 5 * math.sin(t),
                curl=-13 + 2 * math.cos(t), wave=9 * math.sin(t), nh=(7 - 5 * math.cos(t), -6), fh=(12 + 4 * math.cos(t), -3))


CROUCH = dict(y=12, lean=28, head=8, nf=(-4, 4), ff=(9, 4), tail=205, curl=-5, nh=(8, -5), fh=(13, -3))
DASH = dict(y=15, lean=44, head=18, nf=(-12, 6), nr=-35, ff=(13, 5), nh=(-6, -4), fh=(5, 3), tail=190, curl=-3)
GUARD = dict(y=17, lean=24, head=-14, nh=(12, 3), fh=(15, 6), tail=215, curl=-20)
JAB0 = dict(x=-2, lean=6, nh=(4, -2), fh=(8, 3))
JAB = dict(x=3, lean=20, fh=(20, 5), nh=(7, 1), ff=(13, 4), wave=10)
CROSS0 = dict(x=0, lean=4, nh=(-6, 0), fh=(11, 6), wave=-6)
CROSS = dict(x=6, y=18, lean=30, nh=(20, 4), fh=(5, 2), ff=(16, 4), nf=(-9, 5), nr=-25, wave=16, tail=212, curl=-6)
UP0 = dict(x=1, y=12, lean=38, head=10, nf=(-3, 4), nh=(4, -13), fh=(11, 4), tail=200, curl=-4)
UP1 = dict(x=6, y=21, lean=4, head=16, nh=(13, 13), fh=(6, -4), ff=(12, 4), nf=(-4, 5), nr=-30, tail=245, curl=-8, wave=-20)
UP2 = dict(x=6, y=25, lean=-10, head=30, nh=(5, 19), fh=(3, -8), ff=(9, 7), nf=(0, 7), nr=-50, fr=-40, tail=255, curl=-5, wave=-35)
KICK0 = dict(y=20, lean=2, nf=(6, 17), nr=-20, ff=(3, 4), nh=(5, 3))
KICK = dict(x=2, y=20, lean=-24, head=14, nf=(23, 26), nr=55, ff=(4, 4), nh=(-5, -7), fh=(11, 4), tail=220, curl=-8, wave=18)
TURN = dict(y=17, lean=18, head=0, nh=(9, 4), fh=(11, 5), nf=(-6, 4), ff=(7, 4), tail=215, curl=-14)
WHIP = dict(TURN, flip=True, lean=40, y=18, tail=158, curl=1.5, wave=-15, nh=(8, -6), fh=(12, -3))
WHIP2 = dict(WHIP, tail=135, curl=7)
SWEEP = dict(CROUCH, flip=True, lean=42, tail=203, curl=-2.2, nh=(8, -10), fh=(13, -9))
FAN0 = dict(x=-2, lean=-8, nh=(-9, 9), fh=(15, 5), wave=-10)
FAN = dict(x=5, y=18, lean=30, nh=(19, -1), fh=(-4, -4), ff=(15, 4), wave=20)
AIR = dict(y=24, lean=16, nf=(-6, 10), ff=(8, 13), nr=-35, fr=-20, tail=215, curl=-6, wave=-20)
DIVE = dict(y=26, lean=-14, head=0, nf=(17, 12), nr=-15, ff=(8, 17), fr=-20, nh=(-3, 6), fh=(6, 8), tail=160, curl=4, wave=30)
HURT = dict(x=-7, y=17.5, lean=-32, head=26, nh=(9, -9), fh=(11, -4), blink=1, wave=-20, tail=225, curl=-10)
GUT = dict(x=-8, y=17, lean=52, head=-6, nh=(8, -10), fh=(11, -7), nf=(-8, 4), ff=(5, 4), blink=1, wave=20, tail=190, curl=8)
FALL = dict(x=-4, y=14, lean=-55, head=30, nh=(8, 8), fh=(10, 11), nf=(12, 10), ff=(14, 14), nr=30, fr=30, blink=1, tail=190, curl=-2)
LIE = dict(x=2, y=10, lean=-86, head=60, nh=(3, -6), fh=(8, -5), nf=(20, 4), ff=(21, 6), nr=65, fr=60, blink=1, tail=200, curl=-3, wave=0)
WIN = dict(y=20.5, lean=-4, head=10, nh=(3, 19), fh=(6, -9), nf=(-6, 4), ff=(6, 4), tail=240, curl=-17)
R = 13
B = lambda y, rot, x=0, r=R, **k: dict(ball=(x, y, r), rot=rot, **k)
G = R + .8


def clips():
    """name: (loop, [(ticks, pose)], events)"""
    up = [(2, -4, 5), (3, -12, 9), (2.2, 10, 11), (1.5, 15, 5)]
    burst = lambda k: [(x * k, y * k + 1, r) for r, x, y in up]
    return {
        "idle": (True, [(8, dict(y=20 - .8 * math.sin(t), nh=(8, -6 + .8 * math.sin(t)), tail=232 + 4 * math.cos(t), curl=-13 + 1.5 * math.sin(t), wave=7 * math.cos(t))) for t in loop(6, float)], {}),
        "walk": (True, [(5, p) for p in loop(8, walk)], {0: "step_r", 4: "step_l"}),
        "crouch": (False, [(3, mix({}, CROUCH, .5)), (8, CROUCH)], {}),
        "guard": (False, [(2, mix({}, GUARD, .6)), (8, GUARD)], {}),
        "crouch_guard": (False, [(8, dict(CROUCH, head=0, nh=(12, 3), fh=(15, 6), curl=-12))], {}),
        "run": (True, [(3, p) for p in loop(8, lambda t: run(t, 18.5, 13, 11, lean=34, head=16, tail=196, curl=-4))], {0: "step_r", 4: "step_l"}),
        "drop_kick": drop_kick(CROUCH, 20),
        "dash": (False, [(4, DASH), (9, dict(DASH, wave=-20))], {}),
        "jump": (False, [(4, CROUCH), (6, dict(AIR, ff=(5, 6), nf=(-5, 5))), (8, AIR), (6, dict(AIR, wave=25, nf=(-7, 7), ff=(7, 8))), (5, CROUCH)], {}),
        "jab": (False, [(3, JAB0), (2, mix(JAB0, JAB, .6)), (4, JAB), (4, mix(JAB, {}, .5)), (4, {})], {2: "hit"}),
        "cross": (False, [(4, CROSS0), (2, mix(CROSS0, CROSS, .6)), (5, CROSS), (5, mix(CROSS, {}, .5)), (5, {})], {2: "hit"}),
        "rising_scale": (False, [(6, UP0), (3, UP1), (6, UP2), (6, mix(UP2, {}, .5)), (6, {})], {1: "hit"}),
        "heel_kick": (False, [(5, KICK0), (2, mix(KICK0, KICK, .6)), (5, KICK), (4, KICK0), (5, {})], {2: "hit"}),
        "tail_whip": (False, [(5, TURN), (3, dict(TURN, flip=True, tail=235)), (5, WHIP), (4, WHIP2), (4, dict(TURN, flip=True)), (5, {})], {2: "hit"}),
        "tail_sweep": (False, [(5, CROUCH), (3, dict(CROUCH, flip=True, tail=225, curl=-14)), (6, SWEEP), (4, dict(CROUCH, flip=True)), (5, CROUCH)], {2: "hit"}),
        "air_heel": (False, [(4, AIR), (3, mix(AIR, DIVE, .6)), (10, DIVE), (5, AIR)], {2: "hit"}),
        "shard_fan": (False, [(8, FAN0), (3, mix(FAN0, FAN, .6)), (7, FAN), (6, mix(FAN, {}, .5)), (5, {})], {2: "custom:spawn_shard"}),
        "shell_roll": (False, [(5, CROUCH), (3, B(G, 0))] + [(2, B(G, 40 * i)) for i in range(1, 9)] + [(4, B(G + 5, 0)), (5, CROUCH), (4, {})], {2: "hit", 9: "active_end"}),
        "drill_burst": (False, [(5, CROUCH), (3, B(26, 60)), (3, B(38, 160)), (2, B(20, 280)), (3, B(4, 20, bury=1, dirt=burst(.8))), (4, B(-7, 90, bury=1, mound=(0, 15), dirt=burst(1.2))),
                                (5, dict(hidden=1, mound=(0, 11))), (5, dict(hidden=1, mound=(1, 13), dirt=[(-10, 6, 1.4)])), (5, dict(hidden=1, mound=(0, 16), dirt=[(9, 9, 1.6), (-8, 11, 1.4)])),
                                (3, dict(UP1, y=16, bury=1, mound=(-4, 13), dirt=burst(1.3))), (6, dict(UP2, y=32, nf=(-1, 14), ff=(8, 16), mound=(0, 14), dirt=burst(1.9))), (6, dict(AIR, mound=(0, 10))), (5, CROUCH), (4, {})], {8: "tell", 9: "hit"}),
        "hurt": (False, [(3, HURT), (5, HURT), (6, mix(HURT, {}, .35)), (5, mix(HURT, {}, .8))], {}),
        "gut": (False, [(3, GUT), (5, GUT), (6, mix(GUT, {}, .35)), (5, mix(GUT, {}, .8))], {}),
        "knockdown": (False, [(4, HURT), (6, FALL), (10, LIE)], {}),
        "get_up": (False, [(8, LIE), (5, B(G, 0)), (4, B(G, 90)), (5, CROUCH), (5, {})], {}),
        "win": (True, [(10, dict(WIN, wave=8 * math.cos(t), nh=(3, 19 + .8 * math.sin(t)), tail=240 + 5 * math.sin(t))) for t in loop(4, float)], {}),
    }


def shard(i):
    c = Canvas()
    tip = [(9, 0), (1, 4), (-7, 2.5), (-5, 0), (-7, -2.5), (1, -4)]
    c.part([("poly", [(x, y * (1 if i == 0 else .55) + 30) for x, y in tip])], "scale")
    c.part([cap(-12 - 3 * i, 30, -8, 30, .6, 1.4)], "teal")
    return c.finish()


AIRBORNE = {"jump", "run", "drop_kick", "air_heel", "shell_roll", "drill_burst", "rising_scale", "knockdown", "shard_projectile"}
PROJECTILE = "shard_projectile"


def main(out):
    out.mkdir(parents=True)
    (out / "frames").mkdir()
    allowed = {rgb(c) for r in RAMP.values() for c in r} | {rgb(INK), rgb(WHITE)}
    names, spec = [], {}
    plan = {k: animate(k, *c) for k, c in clips().items()}
    with Pool() as pool:
        images = iter(pool.map(draw, [p for _, fr, _ in plan.values() for _, p in fr], chunksize=4))
    todo = {k: (lp, [[t, next(images)] for t, _ in fr], ev) for k, (lp, fr, ev) in plan.items()}
    todo[PROJECTILE] = (True, [(4, shard(0)), (4, shard(1))], {})
    for name, (lp, frames, ev) in todo.items():
        ids = []
        for i, (_, im) in enumerate(frames):
            a = np.asarray(im)
            gap = AY - np.nonzero(a[..., 3])[0].max()
            if name not in AIRBORNE and 0 < gap < 8:     # in-betweens may float a little: set them down
                a = np.roll(a, gap, axis=0)
                im = frames[i][1] = Image.fromarray(a)
            ys, xs = np.nonzero(a[..., 3])
            where = f"{name}-{i}: x {xs.min()}..{xs.max()} y {ys.min()}..{ys.max()}"
            assert xs.min() > 0 and xs.max() < W - 1 and ys.min() > 0 and ys.max() < H - 1, "clipped " + where
            assert name in AIRBORNE or AY - 1 <= ys.max() <= AY + 1, "off ground " + where
            assert {tuple(v) for v in a[a[..., 3] > 0][:, :3]} <= allowed, "palette " + where
            im.save(out / "frames" / f"{name}-{i:02}.png")
            names.append(f"frames/{name}-{i:02}.png")
            ids.append(len(names) - 1)
        spec[name] = {"frames": ids, "ticks": [t for t, _ in frames], "loop_policy": "cycle" if lp else "oneshot",
                      "events": [{"at": k, "name": v} for k, v in ev.items()], "role": "player"}
    json.dump({"schema": "generate2dsprite.animation_clips.v2", "frames": names, "anchor_px": [AX, AY], "clips": spec,
               "states": {"idle": "idle", "moving": "walk"}, "sampling": "nearest", "pixel_art": True, "art_source": "code"},
              open(out / "clips.json", "w"), indent=1)
    cols = max(len(f) for _, f, _ in todo.values())
    sheet = Image.new("RGBA", (cols * W, len(todo) * H), "#8b93a8")
    for r, (name, (_, frames, _)) in enumerate(todo.items()):
        ImageDraw.Draw(sheet).text((3, r * H + 2), name, fill="white")
        for k, (_, im) in enumerate(frames):
            sheet.alpha_composite(im, (k * W, r * H))
    sheet.save(out / "sheet.png")
    seq = [(t, im) for _, fr, _ in todo.values() for _ in range(3 if _ else 1) for t, im in fr + [(10, fr[-1][1])]]
    gif = []
    for _, im in seq:
        bg = Image.new("RGBA", (W, H), "#8b93a8")
        bg.alpha_composite(im)
        gif.append(bg.resize((W * 3, H * 3), Image.NEAREST).convert("RGB"))
    gif[0].save(out / "preview.gif", save_all=True, append_images=gif[1:], duration=[round(t * 1000 / 60) for t, _ in seq], loop=0)
    print(len(names), "frames,", len(todo), "clips")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
