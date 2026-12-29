"""Tu Xeng, an original miner mole fighter. Code-drawn pixel art, no image model.
Usage: python build_tu_xeng.py <new output dir>. Shares the renderer in ../te_van."""
import math, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "te_van"))
import build_te_van as base
from build_te_van import cap, ik, loop, mix, polar

base.RAMP.update({
    "fur": ("#8d7b98", "#5f5070", "#3d3350"), "fur_far": ("#5f5070", "#493d5c", "#2f2742"),
    "belly": ("#cbb6b4", "#a48d93", "#77646f"), "pink": ("#ffb9b0", "#e7868a", "#a9525f"),
    "bib": ("#e07a50", "#b14a34", "#762b2a"), "bib_far": ("#b14a34", "#8a3730", "#5a2026"),
    "claw": ("#fff3d6", "#e2cda2", "#a08763"), "claw_far": ("#e2cda2", "#bda67e", "#836d50"),
    "helmet": ("#ffe680", "#eeb32f", "#a86f1d"), "lamp": ("#ffffff", "#d8fbff", "#8ecbe0"),
    "loaf": ("#f7c777", "#d98e3f", "#96551f"), "stone": ("#b4b7c0", "#838896", "#555a6b"),
})
base.STANCE.update(y=15, lean=12, head=8, nh=(9, -10), fh=(13, -8), nf=(-7, 4), ff=(8, 4), tail=200, curl=-14)


def leg(c, hx, hy, foot, roll, far):
    s = "_far" if far else ""
    kx, ky, fx, fy = ik(hx, hy, *foot, 7.5, 7.5, 1)
    ky = max(ky, 6)
    tx, ty = polar(fx, fy - .6, roll, 6.5)
    c.part([cap(fx - 1, max(fy - .4, 3.6), tx, max(ty, 3.4), 2.9, 2.6)], "fur" + s)
    c.part([cap(hx, hy, kx, ky, 5.4, 4.6), cap(kx, ky, fx, fy + 1, 4.4, 3.6)], "bib" + s)


def arm(c, sx, sy, hand, far):
    s = "_far" if far else ""
    ex, ey, x, y = ik(sx, sy, sx + hand[0], sy + hand[1], 8, 9, -1)
    y = max(y, 5.6)
    a = math.degrees(math.atan2(y - ey, x - ex))
    for spread in (-30, 0, 30):                          # shovel claws
        (x1, y1), (x2, y2) = polar(x, y, a + spread, 3), polar(x, y, a + spread * .75, 10.5)
        c.part([cap(x1, max(y1, 2.8), x2, max(y2, 1.6), 2, .8)], "claw" + s)
    c.part([cap(sx, sy, ex, ey, 4.6, 4), cap(ex, ey, x, y, 4, 4.8)], "fur" + s)


def body(c, p):
    hx, hy, up = p["x"], p["y"], 90 - p["lean"]
    back, front = up + 90, up - 90
    nx, ny = polar(hx, hy, up, 15)
    sx, sy = polar(hx, hy, up, 12)
    t0 = polar(hx, hy, back, 8)
    t1 = polar(*t0, p["tail"], 5)
    c.part([cap(*t0, *t1, 2.2, 1.9), cap(*t1, *polar(*t1, p["tail"] + p["curl"] * 2, 5), 1.9, 1.2)], "pink")
    arm(c, *polar(sx, sy, front, 5), p["fh"], True)
    leg(c, *polar(hx, hy, front, 3), p["ff"], p["fr"], True)
    c.part([cap(hx, hy, nx, ny, 9.8, 9)], "fur")
    c.part([cap(*polar(hx, hy + 2, front, 4), *polar(nx, ny, front, 4), 5.4, 4.6)], "belly")
    c.part([cap(hx, hy, *polar(hx, hy, up, 5), 9.9, 9.4)], "bib")
    c.part([cap(*polar(*polar(hx, hy, up, 5), front, 3), *polar(*polar(hx, hy, up, 16), back, 4), 1.9)], "bib")
    c.dot(*polar(*polar(hx, hy, up, 7), front, 3.5), base.RAMP["helmet"][0], 2, 2)
    leg(c, *polar(hx, hy - 1, back, 2), p["nf"], p["nr"], False)
    f = p["head"] - p["lean"] * .6
    cx, cy = polar(nx, ny, up - 12, 6.5)
    tip = polar(cx, cy, f - 10, 13)
    c.part([cap(cx, cy, *tip, 7.6, 2.6)], "fur")
    c.part([cap(*polar(cx, cy, f - 50, 5), *polar(cx, cy, f - 18, 11.5), 2.4, 1.6)], "belly")
    c.part([cap(*polar(*tip, f, 2), *polar(*tip, f, 2), 2.7)], "pink")
    ex, ey = polar(cx, cy, f + 2, 7)
    c.dot(ex, ey, base.INK, 3 if p["blink"] else 2, 1 if p["blink"] else 2)
    crown = polar(cx, cy, f + 105, 5.6)
    c.part([cap(*polar(*crown, f + 180, 2.5), *polar(*crown, f, 1.5), 6.4)], "helmet")
    c.part([cap(*polar(*crown, f + 200, 8), *polar(*crown, f - 14, 9), 1.5)], "helmet")
    q = polar(*crown, f + 28, 6.4)
    c.part([cap(*q, *polar(*q, f, 1.4), 2.7)], "lamp")
    sx, sy = polar(sx, sy, back, 2)
    if p.get("bread"):
        c.part([cap(sx + p["nh"][0] + 1, sy + p["nh"][1] - 1, sx + p["nh"][0] + 12, sy + p["nh"][1] + 6, 3)], "loaf")
    arm(c, sx, sy, p["nh"], False)


def walk(t):
    def foot(ph):
        u = (ph / math.tau) % 1
        if u < .5:
            return (8 - 32 * u, 4), 0
        v = (u - .5) * 2
        return (-8 + 16 * v, 4 + 4 * math.sin(math.pi * v)), -22 * math.sin(math.pi * v)
    (nf, nr), (ff, fr) = foot(t), foot(t + math.pi)
    return dict(y=15 - .8 * math.cos(2 * t), nf=nf, nr=nr, ff=ff, fr=fr, lean=12 + 3 * math.sin(t),
                nh=(9 - 5 * math.cos(t), -10), fh=(12 + 4 * math.cos(t), -8), tail=200 + 10 * math.sin(t))


CROUCH = dict(y=11.5, lean=32, head=18, nh=(10, -7), fh=(14, -6), nf=(-6, 4), ff=(9, 4))
GUARD = dict(y=13.5, lean=22, head=-6, nh=(13, 6), fh=(15, 9))
JAB0 = dict(x=-2, lean=2, fh=(5, 0), nh=(6, -5))
JAB = dict(x=4, lean=24, head=8, fh=(17, 3), nh=(5, -5), ff=(12, 4))
CROSS0 = dict(x=-1, lean=-6, nh=(-9, 7), fh=(13, 1))
CROSS = dict(x=6, y=14, lean=34, head=12, nh=(17, -1), fh=(3, -6), ff=(14, 4), nf=(-6, 4), nr=-18)
UP0 = dict(CROUCH, lean=44, nh=(6, -10))
UP1 = dict(x=5, y=16, lean=8, head=12, nh=(14, 9), fh=(5, -7), ff=(10, 4), nf=(-3, 5), nr=-25)
UP2 = dict(x=5, y=20, lean=-12, head=16, nh=(6, 16), fh=(3, -10), ff=(9, 8), nf=(0, 7), nr=-45, fr=-35)
BUTT0 = dict(x=-4, y=14, lean=-16, head=16, nh=(-7, -5), fh=(4, -7))
BUTT = dict(x=8, y=14, lean=56, head=-6, nh=(-12, 2), fh=(-6, -7), ff=(16, 4), nf=(-4, 4), nr=-20)
RAKE0 = dict(y=14, lean=-14, head=8, nh=(-8, 13), fh=(5, 15))
RAKE = dict(x=6, y=13, lean=42, head=18, nh=(15, -7), fh=(17, 1), ff=(15, 4), nf=(-4, 4))
LOW0 = dict(CROUCH, lean=20, nh=(-11, -1))
LOW = dict(CROUCH, x=4, lean=54, head=26, nh=(15, -8), fh=(6, -8), ff=(13, 4), nf=(-4, 4))
AIR = dict(y=21, lean=16, nf=(-4, 10), ff=(8, 12), nr=-30, fr=-15, nh=(9, -3), fh=(13, 1))
STOMP = dict(y=23, lean=58, head=0, nh=(13, -11), fh=(15, -7), nf=(-12, 19), ff=(-9, 24), nr=-120, fr=-120)
TOSS0 = dict(x=-2, lean=-14, head=8, nh=(-6, 14), fh=(15, 3))
HURT = dict(x=-4, y=14, lean=-24, head=2, nh=(8, -10), fh=(12, -6), blink=1, tail=215)
FALL = dict(x=-4, y=15, lean=-58, head=10, nh=(3, 13), fh=(9, 12), nf=(9, 14), ff=(11, 18), nr=50, fr=50, blink=1)
LIE = dict(x=2, y=12.5, lean=-86, head=26, nh=(5, -7), fh=(9, 6), nf=(14, 5), ff=(15, 8), nr=80, fr=75, blink=1, tail=190)
BITE = dict(lean=4, head=2, nh=(9, 3), fh=(12, -8), bread=1)
CHEW = dict(lean=2, head=10, nh=(11, -4), fh=(12, -8), bread=1)
WIN = dict(lean=-6, head=8, nh=(3, 16), fh=(6, -10), nf=(-6, 4), ff=(7, 4))


def drill(i):
    s, k = math.sin(i * math.pi / 2), math.cos(i * math.pi / 2)
    return dict(y=17, lean=80, head=46, nh=(15, 6 * s - 2), fh=(15, -6 * s - 2), nf=(-13, 17 + 3 * k), ff=(-13, 17 - 3 * k),
                nr=-150, fr=-150, tail=180 + 25 * s, curl=20 * k)


def clips():
    chunks = [(-9, 2, 3), (-15, 9, 2.2), (12, 11, 2.4), (17, 5, 1.6)]
    burst = lambda k: [(x * k, y * k + 1, r) for x, y, r in chunks]
    under = lambda x, r, *d: dict(hidden=1, mound=(x, r), dirt=list(d))
    dive = lambda y, k: dict(x=-4, y=y, lean=142, head=0, nh=(7, -12), fh=(11, -9), nf=(-12, y + 10), ff=(-7, y + 13), nr=100, fr=100,
                             bury=1, mound=(5, 14), dirt=burst(k))
    dig = [(5, CROUCH), (4, dict(AIR, y=25, nf=(-4, 14), ff=(7, 15))), (3, dive(21, .9)), (3, dive(9, 1.2)), (4, under(3, 15, (-10, 8, 2), (15, 9, 1.8)))]
    return {
        "idle": (True, [(8, dict(y=15 - .7 * math.sin(t), nh=(9, -10 + math.sin(t)), fh=(13, -8 + math.sin(t + .6)), tail=200 + 8 * math.cos(t))) for t in loop(6, float)], {}),
        "walk": (True, [(5, p) for p in loop(8, walk)], {0: "step_r", 4: "step_l"}),
        "crouch": (False, [(3, mix({}, CROUCH, .5)), (8, CROUCH)], {}),
        "guard": (False, [(2, mix({}, GUARD, .6)), (8, GUARD)], {}),
        "crouch_guard": (False, [(8, dict(CROUCH, head=8, nh=(13, 4), fh=(15, 7)))], {}),
        "eat": (False, [(12, CHEW), (8, BITE), (7, CHEW), (8, BITE), (7, CHEW), (8, BITE), (10, {})], {}),
        "jump": (False, [(4, CROUCH), (6, dict(AIR, nf=(-4, 6), ff=(5, 6))), (8, AIR), (6, dict(AIR, nh=(4, 12), fh=(9, 13), nf=(-6, 7), ff=(7, 8))), (5, CROUCH)], {}),
        "claw_jab": (False, [(3, JAB0), (2, mix(JAB0, JAB, .6)), (4, JAB), (4, mix(JAB, {}, .5)), (4, {})], {2: "hit"}),
        "claw_cross": (False, [(5, CROSS0), (2, mix(CROSS0, CROSS, .6)), (5, CROSS), (5, mix(CROSS, {}, .5)), (5, {})], {2: "hit"}),
        "helmet_butt": (False, [(6, BUTT0), (2, mix(BUTT0, BUTT, .6)), (6, BUTT), (5, mix(BUTT, {}, .5)), (5, {})], {2: "hit"}),
        "rising_shovel": (False, [(6, UP0), (3, UP1), (6, UP2), (6, mix(UP2, {}, .5)), (6, {})], {1: "hit"}),
        "double_rake": (False, [(7, RAKE0), (2, mix(RAKE0, RAKE, .5)), (6, RAKE), (5, mix(RAKE, {}, .5)), (5, {})], {2: "hit"}),
        "low_rake": (False, [(4, LOW0), (2, mix(LOW0, LOW, .6)), (5, LOW), (5, CROUCH)], {2: "hit"}),
        "air_claw": (False, [(4, AIR), (3, mix(AIR, STOMP, .6)), (10, STOMP), (5, AIR)], {2: "hit"}),
        "rock_toss": (False, [(6, UP0), (6, TOSS0), (2, mix(TOSS0, CROSS, .6)), (6, CROSS), (6, mix(CROSS, {}, .5)), (5, {})], {3: "custom:spawn_rock"}),
        "drill_rush": (False, [(6, CROUCH)] + [(2, drill(i)) for i in range(8)] + [(5, CROUCH), (5, {})], {1: "hit", 8: "active_end"}),
        "burrow_ambush": (False, dig + [(5, under(2, 11)), (5, under(1, 13, (-9, 7, 1.6))), (5, under(0, 16, (10, 10, 1.7), (-9, 12, 1.5))),
                          (3, dict(UP1, y=11, bury=1, mound=(-4, 14), dirt=burst(1.3))), (7, dict(UP2, y=29, nf=(-1, 15), ff=(8, 17), mound=(0, 14), dirt=burst(1.9))),
                          (6, dict(AIR, mound=(0, 10))), (5, CROUCH), (4, {})], {7: "tell", 8: "hit"}),
        "burrow_move": (True, [(4, under(0, 12 + i % 2 * 2, (-11 - i % 2 * 3, 5 + 3 * (i % 3), 1.6))) for i in range(4)], {}),
        "hurt": (False, [(4, HURT), (6, mix(HURT, {}, .25)), (5, mix(HURT, {}, .7))], {}),
        "knockdown": (False, [(4, HURT), (6, FALL), (10, LIE)], {}),
        "get_up": (False, [(8, LIE), (5, dict(FALL, blink=0, y=13, lean=-40, nh=(-6, -10), fh=(3, -9), nf=(8, 4), ff=(12, 4), nr=0, fr=0)), (5, CROUCH), (5, {})], {}),
        "win": (True, [(10, dict(WIN, nh=(3, 16 - abs(math.sin(t))), y=15 - .6 * math.sin(t))) for t in loop(4, float)], {}),
    }


def rock(i):
    c = base.Canvas()
    pts = [polar(0, 26, a + i * 45, r) for a, r in ((0, 6.5), (50, 5.6), (105, 6.8), (160, 5.4), (215, 6.6), (275, 5.3), (320, 6.2))]
    c.part([("poly", pts)], "stone")
    return c.finish()


base.body, base.clips, base.shard, base.PROJECTILE = body, clips, rock, "rock_projectile"
base.AIRBORNE = {"jump", "air_claw", "rising_shovel", "drill_rush", "burrow_ambush", "knockdown", "rock_projectile"}
if __name__ == "__main__":
    base.main(Path(sys.argv[1]))
