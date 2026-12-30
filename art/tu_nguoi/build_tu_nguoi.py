"""Tu Xeng's human form: parts cut from the human views of ../ref/tu_xeng.png, posed like the beast.
Usage: python build_tu_nguoi.py <new output dir>"""
import math, sys
from pathlib import Path
ART_DIR = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ART_DIR / "te_van"), str(ART_DIR / "tu_xeng")]
import numpy as np
from PIL import Image
import build_te_van as base
import cutout
from build_te_van import H, S, W, cap, ik, loop, mix, polar
from cutout import PARTS, Q, ang, cut, put

SCALE = .222
U = SCALE / S
SIDE, ARM = (670, 70, 800, 400), (520, 150, 600, 300)    # side view, armed forearm of the 3/4 view


def tunic(d):                                            # what the near arm hides
    d.polygon([(54, 78), (66, 70), (84, 74), (94, 100), (100, 136), (56, 138)], fill="#34335a")
    d.line([(84, 76), (92, 104), (88, 134)], fill="#5b6092", width=3)
    d.polygon([(56, 137), (106, 137), (106, 151), (56, 151)], fill="#643483")
    d.line([(56, 144), (104, 144)], fill="#3e2452", width=2)
    d.polygon([(58, 151), (100, 151), (98, 178), (55, 178)], fill="#49305f")
    d.line([(55, 177), (98, 177)], fill="#9455b0", width=2)


def trousers(d):
    d.polygon([(64, 150), (100, 150), (99, 197), (70, 197)], fill="#33345a")


for name, box, paint, poly, a, b in (
    ("h_head", SIDE, None, [(58, 8), (72, 5), (92, 5), (106, 16), (114, 30), (109, 50), (103, 70), (84, 66), (68, 60), (58, 48), (57, 34)], (78, 60), (108, 60)),
    ("h_torso", SIDE, tunic, [(54, 72), (62, 55), (84, 56), (106, 68), (108, 90), (112, 112), (112, 136), (107, 152), (101, 180), (53, 180), (56, 160), (60, 148), (53, 122), (51, 90)], (80, 150), (78, 60)),
    ("h_sash", SIDE, None, [(102, 140), (112, 141), (120, 198), (113, 206), (103, 188)], (107, 143), (112, 200)),
    ("h_scarf", SIDE, None, [(63, 60), (50, 72), (34, 98), (36, 112), (48, 112), (61, 90)], (58, 70), (42, 102)),
    ("h_scarf2", SIDE, None, [(50, 90), (52, 102), (42, 122), (43, 150), (30, 180), (22, 162), (24, 140), (34, 118), (20, 132), (18, 140), (8, 154), (6, 130), (10, 116), (36, 98)], (44, 100), (18, 146)),
    ("h_thigh", SIDE, trousers, [(58, 152), (102, 152), (106, 190), (104, 232), (98, 240), (84, 252), (62, 250), (54, 238), (56, 220), (60, 190)], (80, 162), (80, 242)),
    ("h_shin", SIDE, None, [(58, 244), (84, 236), (98, 235), (99, 246), (88, 258), (85, 280), (84, 302), (61, 302), (58, 270)], (80, 242), (73, 300)),
    ("h_foot", SIDE, None, [(60, 297), (84, 297), (90, 306), (104, 309), (111, 317), (106, 324), (59, 322)], (73, 300), (106, 300)),
    ("h_upper", SIDE, None, [(58, 84), (66, 73), (78, 73), (88, 88), (84, 106), (77, 124), (66, 122), (55, 130), (55, 100)], (71, 82), (67, 126)),
    ("h_fore", ARM, None, [(21, 50), (30, 45), (34, 38), (44, 34), (50, 44), (54, 77), (38, 82), (32, 78)], (36, 42), (44, 77)),
    ("h_claws", ARM, None, [(33, 74), (54, 72), (61, 92), (69, 118), (68, 135), (58, 139), (49, 138), (46, 114), (40, 115), (32, 111), (26, 100), (28, 86)], (44, 77), (58, 130)),
):
    PARTS[name], cutout.ART[name], cutout.SCALES[name] = (poly, a, b), cut(box, poly, paint), SCALE
LONG = lambda n: math.dist(*PARTS[n][1:]) * U
REST = lambda n: ang(PARTS[n][1][0], -PARTS[n][1][1], PARTS[n][2][0], -PARTS[n][2][1])

RAMPS = {
    "navy": ("#646a9e", "#3a3e68", "#20213a"), "hair": ("#4f5488", "#2b2d50", "#16172a"), "purple": ("#9455b0", "#643483", "#3e2452"),
    "red": ("#e8504e", "#b3232f", "#6e1526"), "steel": ("#e8f0f6", "#98a5b5", "#525f74"), "face": ("#f6cba4", "#cf9468", "#8a5743"),
    "wrap": ("#d9cfb6", "#a3977f", "#665c50"),
}
for name, ramp in RAMPS.items():
    base.RAMP["human_" + name] = ramp
base.RAMP["loaf"] = ("#f7c777", "#d98e3f", "#96551f")
PALETTE = np.array([base.rgb(c) for ramp in RAMPS.values() for c in ramp])
base.STANCE.update(y=22.5, lean=16, head=4, nh=(5, -5), fh=(10, -1), nf=(-9, 4), ff=(8, 4), tail=200, curl=0)


def body(c, p):
    im = Image.new("RGBA", (W * Q, H * Q))
    hx, hy, up = p["x"], p["y"], 90 - p["lean"]
    back, front = up + 90, up - 90
    at = lambda q: polar(*polar(hx, hy, up, (150 - q[1]) * U), front, (q[0] - 80) * U)
    neck, shoulder = at((78, 60)), at((73, 84))
    still = (0, 0)

    def arm(hand, v, off, shade):
        sx, sy = polar(*shoulder, front, off)
        ex, ey, x, y = ik(sx, sy, sx + hand[0], sy + hand[1], LONG("h_upper"), LONG("h_fore") + 1.5, -1)
        a = ang(ex, ey, x, y)
        drag = v[0] * math.sin(math.radians(a)) - v[1] * math.cos(math.radians(a))
        put(im, "h_upper", sx, sy, ang(sx, sy, ex, ey), shade)
        put(im, "h_claws", *polar(ex, ey, a, LONG("h_fore")), a + max(-22, min(22, drag * 6)), shade)
        put(im, "h_fore", ex, ey, a, shade)
        c.marks["nh" if shade == 1 else "fh"], c.marks["sh"] = c.pt(*polar(x, y, a, 6)), c.pt(sx, sy)
        return x, y

    def leg(foot, roll, off, shade):
        x0, y0 = polar(hx, hy - 1.5, front, off)
        kx, ky, x, y = ik(x0, y0, foot[0], foot[1] - .1, LONG("h_thigh"), LONG("h_shin"), 1)
        put(im, "h_foot", x, y, roll, shade)
        c.marks["nf" if shade == 1 else "ff"], c.marks["hip"] = c.pt(*polar(x, y, roll, 4)), c.pt(x0, y0)
        put(im, "h_shin", kx, ky, ang(kx, ky, x, y), shade)
        put(im, "h_thigh", x0, y0, ang(x0, y0, kx, ky), shade)

    sway = p["wave"]
    arm(p["fh"], p.get("fv", still), 3.5, .66)
    leg(p["ff"], p["fr"], 1.5, .66)
    root = at((58, 70))
    a = REST("h_scarf") % 360 - 14 + sway * .7 - p["lean"] * .4
    put(im, "h_scarf2", *polar(*root, a, LONG("h_scarf")), REST("h_scarf2") % 360 - 18 + sway * 1.5 - p["lean"] * .4)
    put(im, "h_scarf", *root, a)
    leg(p["nf"], p["nr"], -1, 1.0)
    f = p["head"] - p["lean"] * .5
    put(im, "h_head", *neck, f)
    put(im, "h_sash", *at((106, 145)), REST("h_sash") - sway * .5)
    put(im, "h_torso", hx, hy, up + 1)
    under, im = im, Image.new("RGBA", im.size)
    hand = arm(p["nh"], p.get("nv", still), 0, 1.0)
    covered = np.asarray(im.resize((W, H), Image.BOX))[..., 3] > 60
    under.alpha_composite(im)
    cutout.settle(c, under, PALETTE)
    if not p["blink"]:                                   # keep the eye readable at this size
        x, y = (round(v) for v in c.pt(*polar(*polar(*neck, f, 20 * U), f + 90, 18 * U)))
        if y < base.AY - 1 and not covered[y, x]:
            c.px[y, x - 1:x + 2] = [base.rgb(k) + (255,) for k in (RAMPS["hair"][2], "#fff0c8", RAMPS["face"][1])]
    if p.get("bread"):
        c.part([cap(hand[0] + 1, hand[1] + 1, hand[0] + 9, hand[1] + 6, 2.8)], "loaf")


base.RAMP["human_eye"] = ("#fff0c8", "#fff0c8", "#fff0c8")


def walk(t):
    def foot(ph):
        u = (ph / math.tau) % 1
        if u < .5:
            return (10 - 40 * u, 4), 0
        v = (u - .5) * 2
        return (-10 + 20 * v, 4 + 5 * math.sin(math.pi * v)), -30 * math.sin(math.pi * v)
    (nf, nr), (ff, fr) = foot(t), foot(t + math.pi)
    return dict(y=22.2 - .8 * math.cos(2 * t), nf=nf, nr=nr, ff=ff, fr=fr, lean=18 + 1.5 * math.sin(2 * t), nh=(4 - 4 * math.cos(t), -6), fh=(9 + 3 * math.cos(t), -2))


CROUCH = dict(y=14, lean=36, head=18, nh=(6, -5), fh=(10, -2), nf=(-7, 4), ff=(8, 4))
GUARD = dict(y=20.5, lean=6, head=-4, nh=(7, 4), fh=(9, 6))
DASH = dict(y=17, lean=54, head=24, nh=(-9, -3), fh=(-6, -6), nf=(-15, 6), nr=-38, ff=(12, 5))
STAB0 = dict(x=-3, y=21, lean=4, fh=(1, -3), nh=(6, -4))
STAB = dict(x=6, y=19.5, lean=28, head=8, fh=(13, 2), nh=(0, -7), ff=(15, 4), nf=(-7, 4), nr=-16)
SLASH0 = dict(x=-3, y=21, lean=-10, head=10, nh=(-9, 7), fh=(10, 2))
SLASH = dict(x=7, y=18, lean=36, head=14, nh=(13, -2), fh=(-6, -5), ff=(16, 4), nf=(-6, 4), nr=-20)
CLEAVE0 = dict(x=-2, y=23.5, lean=-16, head=10, nh=(-6, 11), fh=(2, 12))
CLEAVE = dict(x=7, y=15.5, lean=46, head=20, nh=(11, -6), fh=(13, -1), ff=(16, 4), nf=(-6, 4), nr=-20)
KICK0 = dict(y=23, lean=-2, nf=(6, 17), nr=-15, ff=(1, 4), nh=(3, -4), fh=(8, 2))
KICK = dict(x=2, y=23, lean=-30, head=16, nf=(23, 27), nr=55, ff=(2, 4), nh=(-7, -5), fh=(9, 2))
RISE0 = dict(CROUCH, y=13, lean=46, nh=(3, -11), fh=(9, -3))
RISE1 = dict(x=5, y=22, lean=6, nh=(10, 8), fh=(2, -8), ff=(11, 4), nf=(-4, 5), nr=-28)
RISE2 = dict(x=5, y=28, lean=-14, head=16, nh=(4, 12), fh=(1, -10), ff=(9, 11), nf=(-1, 8), nr=-50, fr=-25)
LOW0 = dict(CROUCH, lean=20, nh=(-10, 0))
LOW = dict(CROUCH, x=4, y=13, lean=60, head=30, nh=(12, -5), fh=(4, -8), ff=(14, 4))
AIR = dict(y=27, lean=18, nf=(-5, 12), ff=(8, 16), nr=-35, fr=-20, nh=(5, -3), fh=(10, 2))
DIVE = dict(y=28, lean=62, head=22, nh=(10, -8), fh=(12, -5), nf=(-16, 24), ff=(-11, 28), nr=-120, fr=-120)
THROW0 = dict(x=-2, y=21, lean=-12, head=10, nh=(-9, 7), fh=(11, 1))
HURT = dict(x=-7, y=20.5, lean=-36, head=8, nh=(8, -4), fh=(10, 2), blink=1)
GUT = dict(x=-8, y=19.5, lean=56, head=-8, nh=(7, -9), fh=(10, -7), nf=(-9, 4), ff=(5, 4), blink=1)
FALL = dict(x=-4, y=17, lean=-60, head=12, nh=(2, 11), fh=(7, 10), nf=(16, 17), ff=(17, 22), nr=50, fr=50, blink=1)
LIE = dict(x=2, y=8.5, lean=-87, head=14, nh=(4, -4), fh=(7, 5), nf=(24, 5), ff=(24, 7), nr=80, fr=75, blink=1)
BITE = dict(y=23, lean=6, head=2, nh=(8, 3), fh=(6, -8), bread=1)
CHEW = dict(y=23, lean=6, head=10, nh=(9, -3), fh=(6, -8), bread=1)
CURL = dict(CROUCH, y=13, lean=56, head=-6, nh=(6, -3), fh=(8, -4), blink=1)
SWELL = dict(y=21.5, lean=-22, head=26, nh=(-9, -2), fh=(-2, 2), nf=(-11, 4), ff=(10, 4))
WIN = dict(y=24, lean=2, head=4, nh=(6, 6), fh=(3, -10), nf=(-6, 4), ff=(6, 4))


def clips():
    return {
        "idle": (True, [(8, dict(y=22.5 - .8 * math.sin(t), lean=16 + 1.5 * math.sin(t - .5), nh=(5, -5 + math.sin(t - .8)), fh=(10, -1 + math.sin(t - .3)), wave=8 * math.cos(t))) for t in loop(6, float)], {}),
        "walk": (True, [(5, p) for p in loop(8, walk)], {0: "step_r", 4: "step_l"}),
        "crouch": (False, [(3, mix({}, CROUCH, .5)), (8, CROUCH)], {}),
        "guard": (False, [(2, mix({}, GUARD, .6)), (8, GUARD)], {}),
        "crouch_guard": (False, [(8, dict(CROUCH, lean=26, nh=(8, 3), fh=(10, 5), head=8))], {}),
        "run": (True, [(3, p) for p in loop(8, lambda t: base.run(t, 21, 15, 13, lean=44, head=22, nh=(-10, -2 + math.sin(t)), fh=(-6, -4 - math.sin(t))))], {0: "step_r", 4: "step_l"}),
        **base.moves_of_all(CROUCH, 22),
        "dash": (False, [(4, DASH), (9, dict(DASH, wave=-20))], {}),
        "jump": (False, [(4, CROUCH), (6, dict(AIR, nf=(-4, 6), ff=(5, 7))), (8, AIR), (6, dict(AIR, nh=(3, 6), fh=(8, 8), nf=(-6, 7), ff=(7, 9))), (5, CROUCH)], {}),
        "stab": (False, [(3, STAB0), (2, mix(STAB0, STAB, .6)), (4, STAB), (4, mix(STAB, {}, .5)), (4, {})], {2: "hit"}),
        "slash": (False, [(5, SLASH0), (2, mix(SLASH0, SLASH, .55)), (5, SLASH), (5, mix(SLASH, {}, .5)), (5, {})], {2: "hit"}),
        "cleave": (False, [(11, CLEAVE0), (2, mix(CLEAVE0, CLEAVE, .5)), (7, CLEAVE), (7, mix(CLEAVE, {}, .5)), (6, {})], {2: "hit"}),
        "kick": (False, [(6, KICK0), (2, mix(KICK0, KICK, .6)), (6, KICK), (5, KICK0), (5, {})], {2: "hit"}),
        "rise": (False, [(6, RISE0), (3, RISE1), (6, RISE2), (6, mix(RISE2, {}, .5)), (6, {})], {1: "hit"}),
        "low_slash": (False, [(5, LOW0), (2, mix(LOW0, LOW, .55)), (5, LOW), (6, CROUCH)], {2: "hit"}),
        "low_kick": base.low_kick(CROUCH),
        "dive": (False, [(4, AIR), (3, mix(AIR, DIVE, .6)), (10, DIVE), (5, AIR)], {2: "hit"}),
        "knife_throw": (False, [(8, THROW0), (2, mix(THROW0, SLASH, .55)), (6, SLASH), (6, mix(SLASH, {}, .5)), (5, {})], {2: "custom:spawn_knife"}),
        "eat": (False, [(12, CHEW), (8, BITE), (7, CHEW), (8, BITE), (7, CHEW), (8, BITE), (10, {})], {}),
        "morph": (False, [(12, CURL), (3, mix(CURL, SWELL, .5)), (9, SWELL)], {}),
        "hurt": (False, [(3, HURT), (5, HURT), (6, mix(HURT, {}, .35)), (5, mix(HURT, {}, .8))], {}),
        "gut": (False, [(3, GUT), (5, GUT), (6, mix(GUT, {}, .35)), (5, mix(GUT, {}, .8))], {}),
        "knockdown": (False, [(4, HURT), (6, FALL), (10, LIE)], {}),
        "get_up": (False, [(8, LIE), (5, dict(y=13, lean=-30, head=10, nh=(-6, -8), fh=(3, -8), nf=(9, 4), ff=(13, 4))), (5, CROUCH), (5, {})], {}),
        "win": (True, [(10, dict(WIN, y=24 - .7 * math.sin(t), wave=12 * math.cos(t))) for t in loop(4, float)], {}),
    }


def knife(i):
    c = base.Canvas()
    c.part([("poly", [(11, 30), (3, 32.5), (0, 30), (3, 27.5)])], "human_steel")
    c.part([cap(-6, 30, 0, 30, 1.1)], "human_navy")
    c.part([cap(-7, 30, -12, 30 + (1.5 if i else -1.5), 1.2, .8)], "human_red")
    return c.finish()


base.body, base.clips, base.shard, base.PROJECTILE = body, clips, knife, "knife_projectile"
base.NO_ENTRY.add("dive")
base.AIRBORNE = {"jump", "run", "drop_kick", "dive", "rise", "knockdown", "knife_projectile"}
if __name__ == "__main__":
    base.main(Path(sys.argv[1]))
