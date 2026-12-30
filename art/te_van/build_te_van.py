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
    "smear": ("#ffffff", "#c4dcf4", "#7f98c8"),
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
        self.marks = {}                                  # pixel position of hands, feet and their joints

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
    return c.finish(), c.marks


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
    c.marks["ff" if far else "nf"], c.marks["hip"] = c.pt(*toe), c.pt(hx, hy)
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
    c.marks["fh" if far else "nh"], c.marks["sh"] = c.pt(*q), c.pt(sx, sy)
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


NO_ENTRY = {"sprint_punch", "sprint_kick", "hurt", "gut", "knockdown", "get_up", "air_heel", "air_claw"}     # do not start from the idle stance


BODY_KEYS = ("x", "y", "lean", "head", "nf", "ff", "nr", "fr", "tail", "curl", "wave", "rot")
extras = lambda p: {k: v for k, v in p.items() if k not in STANCE}
solid = lambda p: "ball" not in p and "hidden" not in p


def curve(points, names, periodic=False):
    """Smooth path through (time, pose) points: speed carries through a pose and only rests where a pose is held."""
    from scipy.interpolate import CubicSpline, PchipInterpolator     # here, so drawing workers stay small
    flat = lambda p: [v for k in names for v in (p[k] if isinstance(p[k], tuple) else (p[k],))]
    full = [(t, {**STANCE, **p}) for t, p in points]
    ts, vs = np.array([t for t, _ in full], float), np.array([flat(p) for _, p in full], float)
    if periodic:
        path = CubicSpline(ts, vs, bc_type="periodic")
    else:
        path = PchipInterpolator(ts, vs) if len(ts) > 1 else lambda t: vs[0]

    def at(t):
        v, out = list(path(t if periodic else min(max(t, ts[0]), ts[-1]))), {}
        for k in names:
            out[k] = (v.pop(0), v.pop(0)) if isinstance(STANCE[k], tuple) else v.pop(0)
        return out
    return at


def swing_arc(points, name, t, v):
    """Hands travel around the shoulder, not straight through the chest."""
    for (t0, a), (t1, b) in zip(points, points[1:]):
        if t0 <= t <= t1:
            a, b = {**STANCE, **a}[name], {**STANCE, **b}[name]
            far = math.dist(a, b)
            if far < 8:
                break
            u = min(1, math.dist(a, v) / far)
            mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
            r, want = math.hypot(mx, my), (math.hypot(*a) + math.hypot(*b)) / 2
            dx, dy = (mx / r, my / r) if r > 1.5 else (.7, .7)
            push = min(6, want - r) * 3.2 * u * (1 - u)
            return v[0] + dx * push, v[1] + dy * push
    return v


def animate(name, is_loop, keys, events):
    """Turns key poses into motion. Event times stay exactly as authored.
    A strike winds up, whips through (hips first, hands last), overshoots, settles and flows back."""
    if is_loop:
        even = len(keys) > 2 and all(solid(p) and extras(p) == extras(keys[0][1]) for _, p in keys)
        if not even:
            return is_loop, follow(keys, is_loop), events
        at, times = {}, [sum(t for t, _ in keys[:i]) for i in range(len(keys) + 1)]
        path = curve([(t, p) for t, (_, p) in zip(times, keys + keys[:1])], BODY_KEYS + ("nh", "fh"), True)
        out = []
        for i, (ticks, p) in enumerate(keys):
            at[i] = len(out)
            first = ticks // 2
            out += [(first, {**p, **path(times[i])}), (ticks - first, {**p, **path(times[i] + first)})]
        return is_loop, follow(out, is_loop), {at[k]: v for k, v in events.items()}

    if events and not keys[-1][1]:                       # back in the stance: free to move at once
        keys = keys[:-1] + [(min(3, keys[-1][0]), {})]
    times = [sum(t for t, _ in keys[:i]) for i in range(len(keys) + 1)]
    out, at, a = [], {}, 0
    while a < len(keys):
        b = a
        while b + 1 < len(keys) and solid(keys[a][1]) and solid(keys[b + 1][1]) and extras(keys[b + 1][1]) == extras(keys[a][1]):
            b += 1
        enter = a == 0 and name not in NO_ENTRY and not extras(keys[0][1])
        if not solid(keys[a][1]) or (a == b and not enter):
            at[a] = len(out)
            out.append(keys[a])
            a += 1
            continue
        # The key right before a strike only marks when it starts; the curve does its job.
        gate = {i for i in range(a + 1, b) if keys[i][0] < 4 and i not in events and i + 1 in events}
        trunk, hands, fine = [], [], set(range(times[a], times[a] + 5))

        def put(track, t, p):
            track.append((max(t, track[-1][0] + .5) if track else t, p))

        if enter:
            put(trunk, -1, {}), put(hands, -1, {})
        for i in range(a, b + 1):
            (d, p), t = keys[i], times[i]
            if i in gate:
                continue
            if i in events and trunk and i > a:
                go, w = times[i - 1] if i - 1 in gate else t - 2, trunk[-1][1]
                fine |= set(range(go - 2, t + 7))
                put(trunk, go - .6, mix(w, p, -.16)), put(hands, go, mix(w, p, -.2))
                if d >= 4:
                    for dt, k in ((-.5, 1.1), (1.5, 1.16), (4, 1)):
                        put(trunk, t + dt, mix(w, p, k))
                    for dt, k in ((0, 1.16), (1.5, 1.2), (4.5, 1)):
                        put(hands, t + dt, mix(w, p, k))
                    if d > 9:
                        put(trunk, t + d * .55, p), put(hands, t + d * .55, p)
                    continue
            elif i == a and enter:
                t += min(4, d * .6)
            elif i == a and name in ("hurt", "gut"):     # the blow throws the body past the pose
                p = mix({}, p, 1.18)
            put(trunk, t, p), put(hands, t, p)
            if d >= 8 and i not in events and not (i == a and enter):
                put(trunk, t + d * .4, p), put(hands, t + d * .4, p)
        body_at, hands_at = curve(trunk, BODY_KEYS), curve(hands, ("nh", "fh"))
        t, i = times[a], a
        while t < times[b + 1]:
            while times[i + 1] <= t:
                i += 1
            if t == times[i]:
                at[i] = len(out)
            step = 1 if t in fine or t + 1 in fine or t + 1 in times or t + 1 == times[b + 1] else 2
            q = {**extras(keys[a][1]), **body_at(t), "blink": keys[i][1].get("blink", 0)}
            q.update({h: swing_arc(hands, h, t, v) for h, v in hands_at(t).items()})
            out.append((step, q))
            t += step
        a = b + 1
    return is_loop, follow(out, is_loop), {at[k]: v for k, v in events.items()}


def smear(images, marks, ticks, strikes, kick):
    """Streaks behind the limb that strikes, while it is too fast to follow. strikes = frame indices of the hits, kick = feet only."""
    light, mid, dark = (rgb(c) + (255,) for c in RAMP["smear"])
    pace = lambda i, k: math.dist(marks[i - 1][k], marks[i][k]) / ticks[i - 1] if i and k in marks[i] and k in marks[i - 1] else 0
    limbs = [("nf", "hip"), ("ff", "hip")] + ([] if kick else [("nh", "sh"), ("fh", "sh")])
    done = []
    for i, im in enumerate(images):
        top = max(pace(j, k) for j in (i - 1, i) for k, _ in limbs)
        if top < 9 or not any(-2 <= i - k <= 1 for k in strikes):
            done.append(im)
            continue
        a = np.array(im)
        empty = a[..., 3] == 0
        for k, pivot in limbs:
            path = []
            for j in (i - 1, i):                         # the last two steps, bent around the joint
                if j < 1 or k not in marks[j] or k not in marks[j - 1]:
                    continue
                p, q, c0, c1 = marks[j - 1][k], marks[j][k], marks[j - 1][pivot], marks[j][pivot]
                if pace(j, k) < max(5, top * .55):
                    path = []
                    continue
                a0, a1 = math.atan2(p[1] - c0[1], p[0] - c0[0]), math.atan2(q[1] - c1[1], q[0] - c1[0])
                turn = (a1 - a0 + math.pi) % math.tau - math.pi
                r0, r1 = math.dist(p, c0), math.dist(q, c1)
                for n in range(24):
                    u = n / 23
                    r, w = r0 + (r1 - r0) * u, a0 + turn * u
                    path.append((c0[0] + (c1[0] - c0[0]) * u + math.cos(w) * r, c0[1] + (c1[1] - c0[1]) * u + math.sin(w) * r))
            if not path or k not in marks[i] or math.dist(marks[i][k], path[-1]) > 1:
                continue
            for n, (x, y) in enumerate(path):
                u = n / len(path)
                r = .4 + 3 * u
                yy, xx = np.ogrid[:H, :W]
                hit = ((xx - x) ** 2 + (yy - y) ** 2 <= r * r) & empty
                hit[AY:] = hit[:2] = False
                hit[:, :2] = hit[:, W - 2:] = False
                a[hit] = dark if u < .35 else mid if u < .7 else light
        done.append(Image.fromarray(a))
    return done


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


def low_kick(crouch):
    load = dict(crouch, x=-3, lean=crouch["lean"] - 8, nf=(-1, 6), nh=(2, -7), fh=(10, 0))
    sweep = dict(crouch, x=1, y=crouch["y"] - 1, lean=-16, head=14, nf=(27, 4), nr=20, ff=(3, 4), nh=(-9, -5), fh=(9, 1), wave=-20)
    return False, [(5, load), (2, mix(load, sweep, .6)), (5, sweep), (6, crouch)], {2: "hit"}


def moves_of_all(crouch, y, low=9.5):
    """Clips every fighter has: triple crouch, slide back, parry, blows out of a sprint and with a direction held. y = hip height of the stance, low = in a slide."""
    deep = dict(crouch, y=crouch["y"] - 3, lean=crouch["lean"] + 18, head=crouch["head"] + 12, nf=(-11, 4), ff=(12, 4), nh=(5, -11), fh=(12, -8), wave=-10)
    slide = dict(x=-3, y=y - 4.5, lean=-18, head=10, nf=(-11, 4), ff=(16, 4), fr=18, nh=(5, -1), fh=(11, 3), wave=24)
    swat = dict(x=4, y=y - 1.5, lean=4, head=2, nh=(9, 9), fh=(2, -7), nf=(-10, 4), ff=(12, 4), wave=-14)
    load = dict(x=-2, y=y - 2, lean=34, head=16, nh=(-11, 3), fh=(10, -1), nf=(4, 9), nr=-20, ff=(-6, 5), wave=-20)
    thrust = dict(x=8, y=y - 5, lean=44, head=20, nh=(15, 1), fh=(-8, -3), nf=(-13, 5), nr=-32, ff=(15, 4), wave=-25)
    dip = dict(x=-2, y=y - 5, lean=16, head=8, nh=(-4, -7), fh=(8, -2), nf=(3, 8), ff=(-5, 5), wave=-20)
    reach0 = dict(x=-4, y=y - 1, lean=-4, head=6, nh=(-10, 1), fh=(11, 3), wave=-12)
    reach1 = dict(x=10, y=y - 5, lean=34, head=14, nh=(20, 3), fh=(-6, -5), nf=(-10, 5), nr=-28, ff=(19, 4), wave=-22)
    axe0 = dict(x=1, y=y + 1, lean=-26, head=18, nf=(15, y + 17), nr=75, ff=(1, 4), nh=(-7, -4), fh=(8, 4), wave=20)
    axe1 = dict(x=7, y=y - 1, lean=12, head=4, nf=(27, y - 3), nr=15, ff=(4, 4), nh=(-9, 2), fh=(6, -6), wave=-25)
    hook0 = dict(crouch, x=-3, y=y - 5, lean=30, head=6, nh=(2, -12), fh=(9, 2), nf=(-7, 4), ff=(8, 4))
    hook1 = dict(x=6, y=y + 1, lean=-4, head=10, nh=(14, 13), fh=(3, -8), nf=(-5, 4), nr=-12, ff=(11, 4), wave=-28)
    stomp0 = dict(x=-1, y=y, lean=6, head=4, ff=(6, 15), fr=-10, nf=(-3, 4), nh=(5, -3), fh=(9, 2))
    stomp1 = dict(x=-3, y=y - 1, lean=-34, head=24, ff=(25, y - 4), fr=50, nf=(-5, 4), nh=(-8, -3), fh=(5, 6), wave=22)
    glide = dict(x=4, y=low, lean=-50, head=24, nh=(-7, -7), fh=(9, 5), nf=(24, 5), nr=25, ff=(12, 5), wave=-25)
    return {
        "deep_crouch": (False, [(3, mix(crouch, deep, .4)), (10, deep)], {}),
        "backstep": (False, [(10, slide), (6, mix(slide, {}, .6))], {}),
        "parry": (False, [(8, swat), (6, mix(swat, {}, .4)), (6, {})], {}),
        "drop_kick": drop_kick(crouch, y),
        "sprint_punch": (False, [(4, load), (2, mix(load, thrust, .6)), (8, thrust), (6, mix(thrust, {}, .5)), (5, {})], {2: "hit"}),
        "sprint_kick": (False, [(4, dip), (2, mix(dip, glide, .6)), (12, glide), (6, crouch), (5, {})], {2: "hit"}),
        "fwd_punch": (False, [(5, reach0), (2, mix(reach0, reach1, .6)), (5, reach1), (5, mix(reach1, {}, .5)), (5, {})], {2: "hit"}),
        "fwd_kick": (False, [(9, axe0), (3, mix(axe0, axe1, .5)), (5, axe1), (5, mix(axe1, {}, .5)), (5, {})], {2: "hit"}),
        "back_punch": (False, [(4, hook0), (2, mix(hook0, hook1, .6)), (6, hook1), (6, mix(hook1, {}, .5)), (5, {})], {2: "hit"}),
        "back_kick": (False, [(6, stomp0), (2, mix(stomp0, stomp1, .6)), (5, stomp1), (5, stomp0), (5, {})], {2: "hit"}),
    }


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
POKE0 = dict(CROUCH, x=-1, lean=22, nh=(-6, 1))
POKE = dict(CROUCH, x=5, lean=48, head=16, nh=(18, -9), fh=(5, -5), ff=(14, 4))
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
        **moves_of_all(CROUCH, 20, 11.5),
        "dash": (False, [(4, DASH), (9, dict(DASH, wave=-20))], {}),
        "jump": (False, [(4, CROUCH), (6, dict(AIR, ff=(5, 6), nf=(-5, 5))), (8, AIR), (6, dict(AIR, wave=25, nf=(-7, 7), ff=(7, 8))), (5, CROUCH)], {}),
        "jab": (False, [(3, JAB0), (2, mix(JAB0, JAB, .6)), (4, JAB), (4, mix(JAB, {}, .5)), (4, {})], {2: "hit"}),
        "cross": (False, [(4, CROSS0), (2, mix(CROSS0, CROSS, .6)), (5, CROSS), (5, mix(CROSS, {}, .5)), (5, {})], {2: "hit"}),
        "rising_scale": (False, [(6, UP0), (3, UP1), (6, UP2), (6, mix(UP2, {}, .5)), (6, {})], {1: "hit"}),
        "heel_kick": (False, [(5, KICK0), (2, mix(KICK0, KICK, .6)), (5, KICK), (4, KICK0), (5, {})], {2: "hit"}),
        "tail_whip": (False, [(5, TURN), (3, dict(TURN, flip=True, tail=235)), (5, WHIP), (4, WHIP2), (4, dict(TURN, flip=True)), (5, {})], {2: "hit"}),
        "tail_sweep": (False, [(5, CROUCH), (3, dict(CROUCH, flip=True, tail=225, curl=-14)), (6, SWEEP), (4, dict(CROUCH, flip=True)), (5, CROUCH)], {2: "hit"}),
        "low_punch": (False, [(3, POKE0), (2, mix(POKE0, POKE, .6)), (4, POKE), (5, CROUCH)], {2: "hit"}),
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
    with Pool(4) as pool:
        images = iter(pool.map(draw, [p for _, fr, _ in plan.values() for _, p in fr], chunksize=4))
    todo = {}
    for k, (lp, fr, ev) in plan.items():
        ims, marks = zip(*(next(images) for _ in fr))
        if ev and not lp:
            ims = smear(ims, marks, [t for t, _ in fr], [i for i, v in ev.items() if v == "hit" or v.startswith("custom")], "kick" in k)
        merged, moved = [], {}
        for i, ((t, _), im) in enumerate(zip(fr, ims)):  # equal drawings in a row become one longer one
            if merged and i not in ev and np.array_equal(np.asarray(im), np.asarray(merged[-1][1])):
                merged[-1][0] += t
            else:
                moved[i] = len(merged)
                merged.append([t, im])
        todo[k] = (lp, merged, {moved[i]: v for i, v in ev.items()})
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
    print(len(names), "frames,", len(todo), "clips")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
