"""Sculpts what walks, crawls and lies in Atarax: the risen dead, the snake-men, the serpents' heads, and the dead who stay dead.
python tools/sculpt_dead.py [wretch naga serpent gutteral dead]  ->  assets/models/{wretch,naga,serpent,gutteral}.glb, art_src/dead.npz (for build_kit.py)
Living figures carry a skeleton with the bone names BodyAnimator knows; their arms hang at rest and they face -Z."""
import json, struct, sys
from multiprocessing import Pool
import numpy as np
from sculpt import V, F, ROOT, ball, ell, cap, chain, box, smin, smax, rot, noise, step, mesh, shade, write_glb, ln

MIR = lambda p: (abs(p[0]), p[1], p[2])
J = dict(hips=(0, .95, 0), spine=(0, 1.07, .015), chest=(0, 1.24, .02), neck=(0, 1.455, .02), head=(0, 1.535, .0),
         upper_arm=(.168, 1.395, .02), forearm=(.198, 1.115, .03), hand=(.208, .865, .0), thigh=(.088, .915, 0), shin=(.098, .50, -.012), foot=(.10, .085, .02))
PARENT = dict(hips=None, spine="hips", chest="spine", neck="chest", head="neck", upper_arm="chest", forearm="upper_arm", hand="forearm", thigh="hips", shin="thigh", foot="shin")
BONES = ["hips", "spine", "chest", "neck", "head"] + [f"{b}_{s}" for s in "lr" for b in ("upper_arm", "forearm", "hand", "thigh", "shin", "foot")]


def joint(b):
    if b[-2:] in ("_l", "_r"):
        x, y, z = J[b[:-2]]; return V(x if b[-1] == "r" else -x, y, z)
    return V(*J[b])


def parent(b):
    return (PARENT[b[:-2]] + b[-2:] if PARENT[b[:-2]] not in ("chest", "hips") else PARENT[b[:-2]]) if b[-2:] in ("_l", "_r") else PARENT[b]


# ================================================================ a starved body
def skull(p, jaw=1.0, long=0.0):
    """A dead man's head: skin sunk onto the bone, the mouth hanging."""
    c = V(0, 1.625, -.02); q = rot(p, c, (4, 0, 0)); m = MIR(q)
    d = ell(q, (0, .028, .012), (.070, .092, .088)); d = smin(d, ell(q, (0, -.028, -.030), (.050, .050, .055)), .03)
    d = smin(d, cap(m, (.010, .020, -.080), (.048, .016, -.058), .012, .010), .014)  # brow
    d = smin(d, cap(m, (.040, -.018, -.066), (.064, -.010, -.010), .0105, .008), .012)  # cheekbone
    d = smax(d, -ell(m, (.028, -.002, -.082), (.0175, .0145, .024)), .008)  # socket
    d = smin(d, ball(m, (.028, -.003, -.064), .0105), .002)  # a dried eye
    d = smax(d, -ell(m, (.052, -.052, -.030), (.014, .026, .030)), .016)  # hollow cheek
    d = smin(d, cap(q, (0, .010, -.088), (0, -.012, -.098), .0060, .0070), .008); d = smax(d, -ell(m, (.0055, -.024, -.096), (.0050, .0100, .014)), .003)  # what is left of the nose
    d = smin(d, ell(q, (0, -.044, -.062), (.030, .012, .026)), .008)  # upper jaw
    o = .030 * jaw; lo = smin(cap(m, (.050, -.040 - o * .2, -.004), (.018, -.082 - o, -.058), .0090, .0105), cap(m, (.0, -.086 - o, -.066), (.018, -.082 - o, -.058), .012, .0105), .010); d = smin(d, lo, .006)
    mouth = ell(q, (0, -.062 - o * .5, -.072), (.024, .010 + o * .55, .030)); d = smax(d, -mouth, .005)
    k = np.clip(np.round(q[0] / .0075), -3, 3) * .0075; z = -.082 + abs(k) * .42
    d = np.minimum(d, np.maximum(ell((q[0] - k, q[1], q[2] - z), (0, -.056, 0), (.0032, .0085, .0035)), -1)); d = np.minimum(d, ell((q[0] - k, q[1], q[2] - z), (0, -.074 - o, .004), (.0030, .0075, .0033)))
    d = smin(d, ell(m, (.071, -.004, .012), (.006, .022, .013)), .006)  # ear
    return d + noise(q, 60, 3) * .0012 + noise(q, 170, 5) * .0006


def trunk(p):
    m = MIR(p); d = chain(p, [(0, 1.02, .015), (0, 1.12, .022), (0, 1.27, .012), (0, 1.37, .015)], [.088, .076, .112, .100], .06)
    d = smin(d, ell(p, (0, 1.27, .005), (.148, .165, .098)), .05); d = smin(d, ell(p, (0, .965, .010), (.128, .080, .088)), .05)
    d = smin(d, cap(m, (.035, 1.405, -.045), (.165, 1.420, .010), .016, .018), .025)  # collarbones
    d = smin(d, cap(m, (.06, 1.36, .075), (.13, 1.30, .080), .022, .012), .03)  # shoulder blades
    d = smin(d, cap(m, (.075, 1.02, -.050), (.115, .985, .0), .020, .024), .02)  # hip bones
    d = smax(d, -ell(p, (0, 1.095, -.110), (.075, .075, .060)), .05)  # the belly has fallen in
    a = p[1] + abs(p[0]) * .42 - p[2] * .25; ribs = np.sin(a * 172) * step(1.14, 1.19, p[1]) * step(1.42, 1.37, p[1]) * step(.018, .045, m[0]); d = d - ribs * .0052
    s = np.exp(-(p[0] / .016) ** 2) * step(.05, .08, p[2]); d = d - s * (.006 + .006 * np.sin(p[1] * 175))
    d = smin(d, chain(p, [(0, 1.40, .025), (0, 1.47, .018), (0, 1.56, .002)], [.052, .036, .042], .03), .03); d = smin(d, cap(m, (.028, 1.415, -.030), (.030, 1.545, -.006), .0085, .0080), .010)  # cords of the neck
    d = smax(d, -np.maximum(ell(p, (-.085, 1.215, -.070), (.052, .058, .050)) + noise(p, 38, 4) * .010, -9), .008)  # opened on the left; ribs stand over the hole
    bars = np.maximum(abs(np.sin(a * 86)) * .020 - .0095, abs(ell(p, (0, 1.27, .005), (.142, .160, .092))) - .006); d = np.minimum(d, np.maximum(bars, ell(p, (-.085, 1.215, -.060), (.064, .070, .060))))
    return d + noise(p, 30, 7) * .0022


def arm(p):
    a, b, c = (J[k] for k in ("upper_arm", "forearm", "hand")); d = smin(ball(p, V(*a) + V(-.004, .004, 0), .046), cap(p, a, b, .030, .024), .03); d = smin(d, ball(p, V(*b) + V(0, 0, .008), .029), .02)
    d = smin(d, chain(p, [b, (.204, 1.02, .018), c], [.026, .029, .018], .02), .015); return d + noise(p, 34, 2) * .0018


def hand(p):
    x, y, z = J["hand"]; d = smin(cap(p, (x - .001, y + .02, z + .002), (x, y - .015, z - .004), .017, .019), ell(p, (x, y - .050, z - .010), (.013, .040, .034)), .016)
    for i in range(4):
        z0 = z - .040 + i * .0205; k = (1, 1.12, 1.05, .82)[i]; f = [(x, y - .078, z0), (x - .006, y - .078 - .040 * k, z0 - .004), (x - .018, y - .078 - .068 * k, z0 - .006), (x - .032, y - .078 - .092 * k, z0 - .008)]
        d = smin(d, chain(p, f, [.0092, .0082, .0072, .0030], .004), .006)
        for q in f[1:3]:
            d = smin(d, ball(p, q, .0094), .004)
    return smin(d, chain(p, [(x - .004, y - .024, z - .030), (x - .014, y - .058, z - .058), (x - .024, y - .088, z - .066)], [.0110, .0092, .0032], .004), .010) + noise(p, 90, 2) * .0008


def leg(p):
    a, b, c = (J[k] for k in ("thigh", "shin", "foot")); d = smin(cap(p, a, b, .062, .036), ball(p, V(*b) + V(0, .004, -.012), .042), .03); d = smin(d, chain(p, [b, (.103, .36, .016), c], [.034, .040, .024], .02), .02)
    d = smin(d, cap(p, (.094, .47, -.030), (.10, .12, -.012), .012, .010), .014)  # shin bone
    d = smin(d, chain(p, [(.10, .070, .045), (.104, .050, -.030), (.110, .024, -.115), (.112, .016, -.150)], [.030, .029, .022, .012], .01), .02); return smax(d, .004 - p[1], .006) + noise(p, 28, 6) * .0018


def limbs(p):
    m = MIR(p); return smin(smin(trunk(p), arm(m), .035), leg(m), .035)


def rags(p):
    """What is left of a shirt and breeches."""
    m = MIR(p); d = np.minimum(trunk(p), 9) - .013; d = smin(d, leg(m) - .013, .03); n = noise(p, 9, 3) * .06 + noise(p, 26, 8) * .025; d = d + np.sin(np.arctan2(p[0], p[2]) * 9 + noise(p, 7, 5) * 3) * .0035
    d = smax(d, p[1] - 1.05 - n * .4, .004); d = smax(d, (.42 + n * 2.2 + .16 * np.sign(p[0])) - p[1], .004); return smax(d, -(ell(p, (.10, .74, -.06), (.05, .07, .07)) + n * .3), .004) * .85


def tunic(p):
    m = MIR(p); d = trunk(p) - .020; d = smin(d, cap(m, J["upper_arm"], (.194, 1.20, .03), .050, .058), .03); k = np.clip((1.0 - p[1]) / .32, 0, 1)
    d = smin(d, cap(p, (0, 1.0, .01), (0, .70, .01), .118, .172), .06); n = noise(p, 8, 2) * .05 + noise(p, 24, 6) * .02
    d = d + np.sin(np.arctan2(p[0], p[2]) * 11 + noise(p, 6, 5) * 3) * (.003 + .012 * k) + np.sin(p[1] * 60 + noise(p, 9, 1) * 5) * .0016
    d = smax(d, .66 + n * 1.4 - p[1], .004); d = smax(d, p[1] - 1.43 - abs(p[0]) * .12, .006); d = smax(d, -(ell(p, (.05, 1.17, -.10), (.045, .070, .05)) + n * .4), .004)
    return smin(d, np.maximum(abs(p[1] - 1.015) - .016, d - .008), .003) * .85


def breeches(p):
    m = MIR(p); d = leg(m) - .016 + np.sin(p[1] * 85 + noise(p, 9, 1) * 4) * .002; return smax(smax(d, .11 + noise(p, 12, 3) * .05 - p[1], .004), p[1] - .97, .01) * .9


xyz = lambda P: (P[:, 0], P[:, 1], P[:, 2])


def rot_col(base=(.150, .142, .105), gore=1.0, char=0.0):
    """Dead skin: grey-green, blotched, black at the hands and feet, wet and red where it is open."""
    def c(P):
        p = xyz(P); n = noise(p, 7, 3) * .6 + noise(p, 19, 5) * .4; C = np.tile(V(*base), (len(P), 1)) * (1 + n[:, None] * .32)
        k = step(.05, .55, noise(p, 5.5, 9) + noise(p, 16, 2) * .4); C = C * (1 - k[:, None] * V(.45, .30, .35)) ; k = step(.35, .8, noise(p, 8, 14)); C = C * (1 - k[:, None]) + V(.070, .038, .040) * k[:, None]  # where the blood has settled
        vein = np.exp(-(noise(p, 11, 21) / .055) ** 2) * step(-.2, .5, noise(p, 4, 8)); C = C * (1 - vein[:, None] * V(.55, .45, .30))
        end = np.maximum(step(.95, .78, p[1]) * step(.14, .18, abs(p[0])), step(.16, .03, p[1])); C = C * (1 - end[:, None] * .78)
        hole = np.maximum(np.exp(-(ln((p[0] + .085) / .066, (p[1] - 1.215) / .074, (p[2] + .070) / .06) ** 4)), 0); C = C * (1 - hole[:, None] * gore) + V(.075, .008, .007) * hole[:, None] * gore
        mouth = np.exp(-(ln(p[0] / .030, (p[1] - 1.545) / .040, (p[2] + .085) / .045) ** 4)); C = C * (1 - mouth[:, None] * .85 * gore) + V(.085, .010, .010) * mouth[:, None] * gore
        run = step(.2, .6, noise((p[0] * 3, p[1] * .4, p[2] * 3), 16, 6)) * step(1.56, 1.50, p[1]) * step(.95, 1.35, p[1]) * step(.02, -.05, p[2]); C = C * (1 - run[:, None] * .8 * gore) + V(.050, .009, .007) * run[:, None] * .8 * gore
        q = rot(p, V(0, 1.625, -.02), (4, 0, 0)); eye = np.exp(-(ln((abs(q[0]) - .028) / .012, (q[1] + .003) / .012, (q[2] + .072) / .014) ** 6)); C = C * (1 - eye[:, None]) + V(.26, .25, .20) * eye[:, None]
        t = (abs(q[0]) < .026) & (q[2] < -.062) & (q[1] < -.046) & (q[1] > -.115) & (noise(p, 60, 2) > -.6); C[t] = C[t] * .35 + V(.24, .20, .12) * .65
        if char:
            k = step(-.55, .1, noise(p, 9, 4)); C = C * .10 + V(.012, .011, .011); C += (np.exp(-(noise(p, 13, 31) / .05) ** 2) * k)[:, None] * V(.10, .018, .010)
        return C
    return c


def cloth_col(r, g, b):
    def c(P):
        p = xyz(P); n = noise(p, 6, 3) * .5 + noise(p, 40, 8) * .3; C = np.tile(V(r, g, b), (len(P), 1)) * (1 + n[:, None] * .5); k = step(.10, .6, noise(p, 5, 17) + step(1.3, .5, p[1]) * .3)[:, None] * .75
        s = step(.25, .6, noise(p, 7, 25))[:, None] * .85; return (C * (1 - k) + V(.050, .040, .028) * k) * (1 - s) + V(.045, .009, .007) * s
    return c


# ================================================================ half a man
def naga_face(p):
    """A man's skull drawn out into a snake's: flat, lipless, split to the ears, a torn hood behind it."""
    c = V(0, 1.665, -.045); q = rot(p, c, (-6, 0, 0)); m = MIR(q)
    d = ell(q, (0, .020, .020), (.072, .070, .095)); d = smin(d, ell(q, (0, .002, -.070), (.048, .034, .075)), .05)  # skull, snout
    d = smin(d, cap(m, (.024, .034, -.090), (.062, .036, -.020), .012, .013), .016); d = smax(d, -ell(m, (.046, .012, -.066), (.016, .013, .022)), .006); d = smin(d, ball(m, (.041, .012, -.056), .0135), .002)
    d = smax(d, -ell(m, (.010, .008, -.143), (.004, .003, .008)), .002)
    lo = smin(cap(m, (.055, -.030, .020), (.022, -.086, -.090), .013, .011), ell(q, (0, -.088, -.090), (.028, .012, .030)), .02); d = smin(d, lo, .008)
    d = smax(d, -np.maximum(ell(q, (0, -.045, -.075), (.040, .030, .075)), -9), .006); d = np.minimum(d, chain(m, [(.022, -.018, -.125), (.022, -.045, -.130), (.021, -.066, -.120)], [.0062, .0045, .0012], .002))
    d = np.minimum(d, chain(m, [(.018, -.084, -.112), (.018, -.066, -.116)], [.0045, .0010], .002)); d = np.minimum(d, chain(q, [(0, -.072, -.05), (0, -.070, -.13), (.012, -.082, -.175)], [.010, .006, .002], .004))
    a = m[0]; h = np.maximum(abs(q[2] - .060 - a * .14 - a * a * 1.6) - .0075, ell(q, (0, -.050, .06), (.150, .165, .30))); h = h + noise(q, 24, 4) * .004 - np.exp(-((np.sin(np.arctan2(q[1] - .07, a) * 9)) / .3) ** 2) * .004
    h = smax(h, -(ell(q, (.105, -.06, .08), (.022, .034, .05)) + noise(q, 30, 6) * .01), .003); return smin(d, h, .018) + noise(q, 55, 3) * .0012


def naga_body(p):
    m = MIR(p); d = smin(trunk(p), cap(p, (0, 1.10, .02), (0, .78, .03), .100, .155), .06); d = smin(d, arm((m[0], m[1], m[2])) - .004, .035)
    d = smin(d, chain(p, [(0, 1.40, .02), (0, 1.52, .015), (0, 1.64, -.01)], [.062, .048, .052], .03), .04); s = np.maximum(np.sin(p[1] * 95 + noise(p, 6, 2)) * np.sin(np.arctan2(p[0], p[2]) * 11), 0); return d - s * .003 * step(1.25, 1.0, p[1])


def snake_skin(back=(.050, .058, .030), belly=(.20, .175, .10), flesh=(.17, .135, .10)):
    def c(P):
        p = xyz(P); n = noise(p, 8, 3); low = step(1.22, 1.02, p[1] + n * .10); up = step(1.50, 1.60, p[1] + n * .02); s = np.maximum(low, up); C = np.tile(V(*flesh), (len(P), 1)) * (1 + noise(p, 16, 5)[:, None] * .3)
        front = step(.0, -.06, p[2])[:, None]; S = V(*back) * (1 - front * .7) + V(*belly) * front * .7; S = S * (1 + (np.sin(p[1] * 95) * np.sin(np.arctan2(p[0], p[2]) * 11))[:, None] * .35); patch = step(.35, .6, noise(p, 10, 11)); s = np.maximum(s, patch * .9)[:, None]
        C = C * (1 - s) + S * s; sore = step(.45, .75, noise(p, 9, 23))[:, None]; C = C * (1 - sore * .8) + V(.085, .014, .011) * sore * .8; q = rot(p, V(0, 1.665, -.045), (-6, 0, 0)); gum = np.exp(-(ln(q[0] / .038, (q[1] + .050) / .034, (q[2] + .08) / .07) ** 6))[:, None]
        C = C * (1 - gum) + V(.20, .035, .035) * gum; eye = np.exp(-(ln((abs(q[0]) - .043) / .013, (q[1] - .012) / .013, (q[2] + .062) / .013) ** 6))[:, None]; C = C * (1 - eye) + V(.60, .40, .05) * eye; f = (abs(abs(q[0]) - .021) < .008) & (q[2] < -.105) & (q[1] < -.020) & (q[1] > -.080); C[f] = V(.36, .31, .20); return C
    return c


# ================================================================ heads of serpents, a metre long, neck at the origin, jaws in two pieces
def s_upper(p):
    m = MIR(p); d = ell(p, (0, .06, -.30), (.215, .125, .36)); d = smin(d, ell(m, (.125, .015, -.24), (.125, .105, .24)), .08); d = smin(d, ell(p, (0, .045, -.68), (.130, .080, .30)), .10); d = smin(d, cap(p, (0, .02, .10), (0, .04, -.20), .185, .20), .10)
    d = smin(d, chain(m, [(.050, .135, -.72), (.105, .165, -.52), (.150, .150, -.34)], [.020, .036, .030], .02), .03)  # brow ridge
    d = smax(d, -ell(m, (.158, .100, -.480), (.046, .040, .058)), .016); d = smax(d, -ell(m, (.048, .070, -.955), (.018, .014, .04)), .008)
    d = smax(d, -(ell(p, (0, -.075, -.50), (.150, .085, .46)) + noise(p, 14, 2) * .006), .02)  # the roof of the mouth
    d = smin(d, chain(m, [(.068, .000, -.86), (.075, -.045, -.885), (.074, -.10, -.875)], [.040, .030, .022], .01), .02); d = np.minimum(d, chain(m, [(.074, -.06, -.880), (.076, -.14, -.892), (.074, -.215, -.872), (.070, -.275, -.825)], [.027, .023, .015, .002], .012))  # fangs in their sheaths
    for i in range(9):
        z = -.76 + i * .075; x = .108 + .045 * np.sin(min(i / 6, 1) * 1.57); d = np.minimum(d, cap(m, (x, -.010, z), (x - .012, -.075 - .018 * (i % 2), z + .022), .0125, .002))
    return d


def s_lower(p):
    m = MIR(p); d = smin(chain(m, [(.170, -.020, -.02), (.150, -.075, -.36), (.080, -.090, -.76), (.0, -.085, -.86)], [.060, .046, .036, .034], .03), ell(p, (0, -.100, -.42), (.130, .035, .42)), .05); d = smax(d, -ell(p, (0, -.010, -.42), (.105, .075, .40)), .02)
    d = np.minimum(d, chain(p, [(0, -.070, -.10), (0, -.052, -.50), (0, -.045, -.78)], [.040, .034, .020], .02)); d = np.minimum(d, chain(m, [(.0, -.045, -.76), (.018, -.040, -.95), (.055, -.055, -1.08)], [.016, .010, .002], .01))
    for i in range(8):
        z = -.80 + i * .080; x = .050 + .095 * np.sin(min((i + 1) / 6, 1) * 1.57); d = np.minimum(d, cap(m, (x, -.070, z), (x - .010, .012 + .02 * (i % 3 == 0), z + .030), .0125, .002))
    return d


def horny(p, f=30):
    """Scales: rounded lumps in offset rows."""
    a, b = p[2] * f, (p[0] + p[1] * .8) * f * .8; return np.maximum(np.cos(a) * np.cos(b), np.cos(a + np.pi) * np.cos(b + np.pi))


def serp_up(p):
    return s_upper(p) - horny(p) * .0040 * step(-.05, .02, p[1]) + noise(p, 24, 3) * .004 * step(-.10, -.04, p[1])


def serp_lo(p):
    return s_lower(p) - horny(p) * .0030 * step(-.06, -.10, p[1]) + noise(p, 24, 5) * .004


FACES = [((.165, .175, -.13), (30, -46, 0), 1.25), ((-.150, .190, .02), (34, 42, 14), 1.20), ((.015, .215, -.30), (46, 4, 0), 1.10), ((-.215, .045, -.17), (4, 66, 0), 1.10), ((.220, .0, .05), (4, -72, 10), 1.15)]


def grown(p):
    """The people it has taken: faces pushing out of its crown, arms reaching out of its neck."""
    d = None
    for c, turn, s in FACES:
        q = rot(p, c, turn); k = .72 * s; f = skull((q[0] / k, q[1] / k + 1.625, q[2] / k + .055), 1.25) * k; d = f if d is None else np.minimum(d, f)
    return d


def reach(p):
    d = None; R = np.random.default_rng(5)
    for i in range(11):
        a = R.uniform(-2.8, 2.8); o = V(np.sin(a) * .17, .03 + np.cos(a) * .15, R.uniform(-.14, .13)); n = V(np.sin(a), np.cos(a), R.uniform(-.5, .3)); n = n / np.linalg.norm(n); e = o + n * .13 + V(0, 0, .05); h = e + (n * .35 + V(R.uniform(-.6, .6), R.uniform(-.2, .7), -.9)) * .13; t = h - e; t = t / np.linalg.norm(t); s = np.cross(t, n); s = s / (np.linalg.norm(s) + 1e-6)
        q = chain(p, [o, e, h], [.040, .027, .0190], .015)
        for k in range(4):
            b = h + s * (k - 1.5) * .0170 + t * .018; u = s * (k - 1.5) * .010; q = smin(q, chain(p, [b, b + t * .040 + u + n * .008, b + t * .072 + u * 1.6 - n * .016], [.0098, .0080, .0030], .004), .008)
        d = q if d is None else np.minimum(d, q)
    return d


def gut_up(p):
    d = serp_up(p); d = smin(d, chain(p, [(.10, .17, -.30), (.13, .27, -.16), (.11, .38, .02)], [.040, .026, .004], .02), .03); d = smin(d, chain(p, [(-.12, .16, -.36), (-.19, .24, -.22), (-.20, .37, -.08)], [.036, .024, .004], .02), .03)  # horns of bone
    d = smax(d, -(ell(p, (-.13, .03, -.66), (.055, .055, .16)) + noise(p, 20, 6) * .016), .010); k = np.round((p[2] + .66) / .048).clip(-2, 2) * .048 - .66; d = np.minimum(d, cap((p[0], p[1], p[2] - k), (-.115, .085, 0), (-.105, -.005, .01), .010, .008))  # one cheek is gone, down to the teeth
    d = smin(d, grown(p), .010); d = smin(d, reach(p), .014); return d + noise(p, 17, 9) * .007 * step(-.12, -.05, p[1])


def gut_lo(p):
    d = serp_lo(p); return smax(d, -(ell(p, (.11, -.09, -.50), (.05, .06, .12)) + noise(p, 18, 6) * .02), .01) + noise(p, 17, 4) * .005


def serp_col(back, belly, gore):
    def c(P):
        p = xyz(P); n = noise(p, 6, 3); up = step(-.03, .05, p[1] + n * .04); C = V(*back) * up[:, None] + V(*belly) * (1 - up[:, None]); C = C * (1 + n[:, None] * .35 + horny(p)[:, None] * .30); band = step(.2, .6, np.sin(p[2] * 21 + n * 2)) * up; C = C * (1 - band[:, None] * .45)
        inside = np.minimum(ell(p, (0, -.070, -.46), (.142, .085, .46)), 9) < .006; C[inside] = V(.105, .016, .018) * (1 + noise(p, 30, 2)[inside][:, None] * .4); m = abs(p[0])
        ring = np.exp(-(ln(m - .150, p[1] - .098, p[2] + .480) / .060) ** 4)[:, None]; C = C * (1 - ring * .75)
        fang = (p[1] < -.075) & (p[2] < -.72) & (abs(m - .07) < .035) & (p[1] > -.36); C[fang] = V(.36, .31, .20) * (1 - .5 * step(-.13, -.08, p[1][fang])[:, None]); t = (abs(p[1] + .035) < .055) & (m > .035) & (P[:, 0] * 0 + np.minimum(abs(m - .115), abs(m - .150)) < .02) & (p[2] > -.82) & (p[2] < -.10) & ~inside; C[t] = C[t] * .5 + V(.26, .22, .14) * .5
        if gore:
            sore = step(.12, .5, noise(p, 7, 23) + noise(p, 21, 4) * .3)[:, None]; C = C * (1 - sore * .85) + V(.090, .013, .010) * sore * .85; f = grown(p) < .012; C[f] = V(.175, .140, .105) * (1 + noise(p, 22, 7)[f][:, None] * .5) * step(-.2, .3, noise(p, 9, 3)[f] + .6)[:, None]; a = reach(p) < .008; C[a] = V(.150, .125, .095) * (1 + noise(p, 30, 7)[a][:, None] * .4); pus = step(.55, .8, noise(p, 12, 41))[:, None]; C = C * (1 - pus * .6) + V(.20, .18, .05) * pus * .6
            bone = (p[1] > .20) & (ln(m - .15, 0 * m, 0 * m) < .08) & ~f & ~a; C[bone] = C[bone] * .3 + V(.24, .21, .15) * .7
        return C
    return c


def eyes(k):
    """Two balls with an upright slit, looking out and forward."""
    out = []
    u, v = np.meshgrid(np.linspace(0, 2 * np.pi, 21), np.linspace(0, np.pi, 13)); n = np.stack([np.sin(v) * np.cos(u), np.sin(v) * np.sin(u), -np.cos(v)], -1).reshape(-1, 3); i = (np.arange(12)[:, None] * 21 + np.arange(20)).ravel(); T = np.concatenate([np.stack([i, i + 1, i + 22], 1), np.stack([i, i + 22, i + 21], 1)])
    for s in (-1, 1):
        f = V(s * .80, .18, -.57); f = f / np.linalg.norm(f); x = np.cross((0, 1, 0), f); x /= np.linalg.norm(x); y = np.cross(f, x); N = n[:, :1] * x + n[:, 1:2] * y - n[:, 2:] * -f * 1.0
        a = np.arccos(np.clip(N @ f, -1, 1)); X, Y = N @ x, N @ y; iris = a < .95; C = np.tile(V(.34, .30, .20), (len(N), 1)); C[iris] = V(.62, .36, .03) * (1 + .4 * np.sin(np.arctan2(Y, X)[iris] * 9))[:, None]; C[(abs(X) < .17 * np.sqrt(np.maximum(1 - (Y / .8) ** 2, 0))) & (a < 1.1)] = V(.004, .003, .002)
        fn = np.cross(N[T[:, 1]] - N[T[:, 0]], N[T[:, 2]] - N[T[:, 0]]); t = T if (fn * N[T[:, 0]]).sum() > 0 else T[:, ::-1]; out.append(((N * .043 * k + V(s * .134, .098, -.474)).astype(F), N.astype(F), t.astype(np.uint32), C.astype(F)))
    return out


# ================================================================ bones, poses, files
CHAINS = dict(trunk=["hips", "spine", "chest", "neck", "head"], arm=["chest", "upper_arm", "forearm", "hand"], leg=["hips", "thigh", "shin", "foot"])
ENDS = dict(hips=(0, 1.04, .01), spine=(0, 1.20, .02), chest=(0, 1.43, .02), neck=(0, 1.53, .01), head=(0, 1.74, -.02), upper_arm=J["forearm"], forearm=J["hand"], hand=(.195, .70, -.02), thigh=J["shin"], shin=J["foot"], foot=(.112, .02, -.14))


def weigh(P, naga=False, cloth=None):
    p = xyz(P); m = MIR(p); W = np.zeros((len(P), len(BONES)), F); body = np.minimum(np.minimum(trunk(p), skull(p)), np.minimum(cap(p, (0, 1.10, .02), (0, .78, .03), .100, .155), naga_face(p)) if naga else 9)
    a = np.minimum(arm(m), hand(m)); l = leg(m) if not naga else m[0] * 0 + 9; side = np.where(P[:, 0] > 0, "r", "l")
    share = np.zeros((len(P), 3), F); share[:, 1] = step(-.012, .034, body - a) * (a < l + .02); share[:, 2] = step(-.030, .034, body - l) * (l < a + .02); 
    if cloth:  # a garment never follows the hand that hangs beside it
        share[:, 1] *= (P[:, 1] > 1.16) if cloth == "tunic" else 0; share[:, 2] = np.where(share[:, 1] > 0, 0, step(-.045, .034, body - l)) * (step(1.0, .86, P[:, 1]))
    share[:, 0] = np.maximum(1 - share[:, 1] - share[:, 2], 0); share /= share.sum(1, keepdims=True)
    for c, chain_ in enumerate(("trunk", "arm", "leg")):
        s = share[:, c] > 1e-3
        if not s.any():
            continue
        q = tuple(a[s] for a in m); D = np.stack([cap(q, J[b] if b != "chest" or c == 0 else (.03, 1.36, .02), ENDS[b] if b != "hips" or c == 0 else (.02, .98, .01), .0) for b in CHAINS[chain_]], 1)
        w = np.exp(-(D - D.min(1, keepdims=True)) / .020); w /= w.sum(1, keepdims=True); w *= share[s, c][:, None]; idx = np.where(s)[0]
        for i, b in enumerate(CHAINS[chain_]):
            for t in "lr":
                r = side[s] == t; name = b if b in ("hips", "spine", "chest", "neck", "head") else f"{b}_{t}"; W[idx[r], BONES.index(name)] += w[r, i]
    return W


def merge(parts):
    n = 0; out = [[], [], [], []]
    for P, N, T, C in parts:
        for a, b in zip(out, (P, N, T + n, C)):
            a.append(b)
        n += len(P)
    return tuple(np.concatenate(a) for a in out)


def write_skinned(path, name, P, N, T, C, W):
    """One skinned mesh. Every bone rests unturned, so its place is its whole rest."""
    k = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, k, 1); w /= w.sum(1, keepdims=True); buf = b""; views, acc = [], []
    def put(a, typ, comp, target=None, mm=False):
        nonlocal buf
        raw = a.tobytes(); views.append(dict(buffer=0, byteOffset=len(buf), byteLength=len(raw), **(dict(target=target) if target else {}))); buf += raw + b"\0" * (-len(raw) % 4)
        acc.append(dict(bufferView=len(views) - 1, componentType=comp, count=a.size if typ == "SCALAR" else len(a), type=typ, **(dict(min=a.min(0).tolist(), max=a.max(0).tolist()) if mm else {}))); return len(acc) - 1
    C4 = np.c_[C[:, :3], np.ones(len(C))]; at = dict(POSITION=put(P.astype(F), "VEC3", 5126, 34962, True), NORMAL=put(N.astype(F), "VEC3", 5126, 34962), COLOR_0=put(C4.astype(F), "VEC4", 5126, 34962), JOINTS_0=put(k.astype(np.uint16), "VEC4", 5123, 34962), WEIGHTS_0=put(w.astype(F), "VEC4", 5126, 34962))
    inv = np.tile(np.eye(4, dtype=F), (len(BONES), 1, 1))
    for i, b in enumerate(BONES):
        inv[i, 3, :3] = -joint(b)
    prim = dict(attributes=at, indices=put(T.astype(np.uint32).reshape(-1), "SCALAR", 5125, 34963), material=0); ib = put(inv.reshape(-1, 16), "MAT4", 5126); nodes = []
    for b in BONES:
        q = parent(b); nodes.append(dict(name=b, translation=[float(x) for x in joint(b) - (joint(q) if q else 0)]))
    for i, b in enumerate(BONES):
        c = [j for j, d in enumerate(BONES) if parent(d) == b]
        if c:
            nodes[i]["children"] = c
    n = len(nodes); nodes += [dict(name=name, mesh=0, skin=0), dict(name="Armature", children=[0, n])]
    js = json.dumps(dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[n + 1])], nodes=nodes, meshes=[dict(name=name, primitives=[prim])], materials=[dict(name="rot")], skins=[dict(joints=list(range(len(BONES))), inverseBindMatrices=ib, skeleton=0)], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))])).encode(); js += b" " * (-len(js) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(buf)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(buf), 0x004E4942) + buf)


def euler(d):
    x, y, z = np.radians(d); X = np.array([[1, 0, 0], [0, np.cos(x), -np.sin(x)], [0, np.sin(x), np.cos(x)]]); Yy = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]]); Z = np.array([[np.cos(z), -np.sin(z), 0], [np.sin(z), np.cos(z), 0], [0, 0, 1]]); return Yy @ X @ Z


def pose(P, N, W, turns, whole=(0, 0, 0)):
    """The same poses as BodyAnimator: {bone: degrees about the body's own axes}, each carried on by what hangs from it."""
    B, O = {}, {}
    for b in sorted(BONES, key=lambda b: 0 if parent(b) is None else 1 + (parent(parent(b)) is not None if parent(b) else 0)):
        def solve(b):
            if b in B:
                return
            q = parent(b)
            if q:
                solve(q); B[b] = B[q] @ euler(turns.get(b, (0, 0, 0))); O[b] = O[q] + B[q] @ (joint(b) - joint(q))
            else:
                B[b] = euler(turns.get(b, (0, 0, 0))); O[b] = joint(b).astype(float)
        solve(b)
    Q, M = np.zeros((len(P), 3)), np.zeros((len(P), 3))
    for i, b in enumerate(BONES):
        w = W[:, i:i + 1]; Q += w * ((P - joint(b)) @ B[b].T + O[b]); M += w * (N @ B[b].T)
    E = euler(whole); Q, M = Q @ E.T, M @ E.T; return Q, M / (np.linalg.norm(M, axis=1, keepdims=True) + 1e-9)


R3 = lambda x=0, y=0, z=0: (x, y, z)
POSES = {  # name: (dress, char, bones, whole, how it is set down)
    "lies_a": ("tunic", 0, dict(upper_arm_r=R3(0, 0, 118), forearm_r=R3(20, 0, 35), upper_arm_l=R3(10, 0, -48), forearm_l=R3(70, 0, -20), thigh_r=R3(6, 0, 16), shin_r=R3(-22), thigh_l=R3(26, 0, -22), shin_l=R3(-60), head=R3(12, 44, 0), chest=R3(0, 8, 6)), (90, 0, 0), "down"),
    "lies_b": ("rags", 0, dict(upper_arm_r=R3(70, 0, 60), forearm_r=R3(60), upper_arm_l=R3(20, 0, -100), forearm_l=R3(30, 0, 0), thigh_r=R3(-4, 0, 10), thigh_l=R3(40, 0, -30), shin_l=R3(-88), head=R3(-20, -60, 0), spine=R3(0, 14, 0)), (-90, 0, 0), "down"),
    "curled": ("tunic", 0, dict(spine=R3(-30), chest=R3(-34), neck=R3(-24), head=R3(-26, 0, 10), upper_arm_r=R3(74, 0, -12), forearm_r=R3(110), upper_arm_l=R3(60, 0, 8), forearm_l=R3(120), thigh_r=R3(104), shin_r=R3(-118), thigh_l=R3(86), shin_l=R3(-104)), (0, 0, 88), "down"),
    "slumped": ("tunic", 0, dict(spine=R3(-10, 0, 8), chest=R3(-22, 0, 10), neck=R3(-30), head=R3(-34, 12, 16), upper_arm_r=R3(8, 0, 22), forearm_r=R3(24), upper_arm_l=R3(20, 0, -14), forearm_l=R3(38), thigh_r=R3(84, 0, 12), shin_r=R3(-14), thigh_l=R3(78, 0, -16), shin_l=R3(-46)), (12, 0, 0), "down"),
    "hanged": ("tunic", 0, dict(neck=R3(-16, 0, 18), head=R3(-30, 10, 30), upper_arm_r=R3(3, 0, 5), upper_arm_l=R3(-2, 0, -4), forearm_r=R3(9), forearm_l=R3(6), thigh_r=R3(5, 0, 2), thigh_l=R3(-6, 0, -2), shin_r=R3(-14), shin_l=R3(-6), foot_r=R3(-48), foot_l=R3(-52)), (0, 0, 0), "neck"),
    "strung": ("rags", 0, dict(upper_arm_r=R3(170, 0, 14), upper_arm_l=R3(164, 0, -22), forearm_r=R3(14), forearm_l=R3(24), head=R3(24, 10, 0), chest=R3(10), thigh_l=R3(34, 0, -30), shin_l=R3(-84)), (180, 0, 0), "feet"),
    "impaled": ("rags", 0, dict(spine=R3(20, 0, 6), chest=R3(28, 0, 6), neck=R3(30), head=R3(38, 20, 0), upper_arm_r=R3(-46, 0, 40), forearm_r=R3(12), upper_arm_l=R3(-52, 0, -52), forearm_l=R3(8), thigh_r=R3(22, 0, 14), shin_r=R3(-48), thigh_l=R3(8, 0, -18), shin_l=R3(-30), foot_r=R3(-40), foot_l=R3(-44)), (0, 0, 0), "hips"),
    "skewered": ("tunic", 0, dict(spine=R3(-24), chest=R3(-26), head=R3(-40, 0, 14), upper_arm_r=R3(64, 0, 10), upper_arm_l=R3(56, 0, -16), forearm_r=R3(10), forearm_l=R3(18), thigh_r=R3(58, 0, 8), thigh_l=R3(46, 0, -10), shin_r=R3(-30), shin_l=R3(-22)), (-88, 0, 0), "belly"),
    "burned": (None, 1, dict(spine=R3(-20), chest=R3(-18), head=R3(16, 20, 0), upper_arm_r=R3(66, 0, 30), forearm_r=R3(112), upper_arm_l=R3(58, 0, -34), forearm_l=R3(104), thigh_r=R3(56, 0, 18), shin_r=R3(-86), thigh_l=R3(44, 0, -16), shin_l=R3(-70)), (78, 0, 14), "down"),
    "burned_b": (None, 1, dict(spine=R3(14), chest=R3(16), neck=R3(10), head=R3(30, -10, 0), upper_arm_r=R3(112, 0, 24), forearm_r=R3(70), upper_arm_l=R3(130, 0, -30), forearm_l=R3(50), thigh_r=R3(96, 0, 10), shin_r=R3(-130), thigh_l=R3(12), shin_l=R3(-96)), (0, 0, 0), "down"),
}
DRESS = dict(rags=((rags, (.095, .080, .062)),), tunic=((tunic, (.120, .100, .078)), (breeches, (.075, .066, .058))))


def cook(job):
    """One surface of one figure."""
    kind, i = job
    if kind == "wretch" or kind == "dead":
        k = 1.0 if kind == "wretch" else 1.75; col = rot_col()
        fn, lo, hi, res, c = [(limbs, (-.32, -.01, -.24), (.32, 1.62, .16), .0160, col), (skull, (-.10, 1.50, -.15), (.10, 1.78, .11), .0066, col), (lambda p: hand(MIR(p)), (-.27, .66, -.10), (.27, .90, .06), .0070, col), (rags, (-.24, .10, -.22), (.24, 1.12, .20), .0165, cloth_col(.095, .080, .062)), (tunic, (-.32, .58, -.26), (.32, 1.50, .26), .0135, cloth_col(.135, .110, .082)), (breeches, (-.22, .06, -.14), (.22, 1.0, .14), .0135, cloth_col(.075, .066, .058))][i]
        world = lambda p: np.minimum.reduce([limbs(p), skull(p), hand(MIR(p))] + ([rags(p)] if i == 3 else [tunic(p), breeches(p)] if i > 3 else []))
        P, N, T = mesh(fn, lo, hi, res * k); C = np.clip(c(P), 0, 1) * shade(P, N, world)[:, None]; return kind, i, (P, N, T, C.astype(F)), weigh(P, cloth={3: "rags", 4: "tunic", 5: "breeches"}.get(i))
    if kind == "naga":
        fn, lo, hi, res = [(naga_body, (-.32, .68, -.20), (.32, 1.72, .24), .0130), (naga_face, (-.18, 1.46, -.26), (.18, 1.80, .16), .0068), (lambda p: hand(MIR(p)), (-.27, .66, -.10), (.27, .90, .06), .0068)][i]
        P, N, T = mesh(fn, lo, hi, res); world = lambda p: np.minimum(naga_body(p), naga_face(p)); C = np.clip(snake_skin()(P), 0, 1) * shade(P, N, world)[:, None]; return kind, i, (P, N, T, C.astype(F)), weigh(P, True)
    big = kind == "gutteral"; fn = [(serp_up, serp_lo), (gut_up, gut_lo)][big][i]; res = .0080 if big else .020; P, N, T = mesh(fn, (-.46, -.40, -1.14), (.46, .50, .34), res)
    col = serp_col((.048, .050, .026), (.19, .165, .095), big); C = np.clip(col(P), 0, 1) * shade(P, N, fn)[:, None]; return kind, i, (P, N, T, C.astype(F)), None


def thin(out):
    """Lighter copies of the dead for the land: whole ones and the crude ones that make a heap. Colour and normals are read back off the full body."""
    import os, subprocess
    from scipy.spatial import cKDTree
    a, b = ROOT / "logs/tmp/dead_in.npz", ROOT / "logs/tmp/dead_out.npz"; a.parent.mkdir(parents=True, exist_ok=True); np.savez(a, **{k: v for k, v in out.items() if k[-2:] in ("_P", "_T")}); env = dict(os.environ, TEMP="D:/dev-cache/tmp/ashenvow", TMP="D:/dev-cache/tmp/ashenvow")
    subprocess.run(["C:/Program Files/Blender Foundation/Blender 5.2/blender.exe", "-b", "--factory-startup", "-P", str(ROOT / "tools/thin.py"), "--", str(a), str(b)], check=True, env=env, stdout=subprocess.DEVNULL)
    got = dict(np.load(b)); done = {}
    for k in [k for k in got if k.endswith("_P")]:
        name = k[:-2]; src = name[:-1]; t = cKDTree(out[src + "_P"]); d, i = t.query(got[k], 4); w = 1 / (d + 1e-4); w /= w.sum(1, keepdims=True); C = (out[src + "_C"][i] * w[..., None]).sum(1); N = (out[src + "_N"][i] * w[..., None]).sum(1); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
        done |= {k: got[k].astype(F), name + "_T": got[name + "_T"].astype(np.uint32), name + "_N": N.astype(F), name + "_C": C.astype(F)}
    np.savez_compressed(ROOT / "art_src/dead.npz", **done); a.unlink(); b.unlink(); print({k[:-2]: len(v) for k, v in done.items() if k.endswith("_T")})


if __name__ == "__main__":
    want = [a for a in sys.argv[1:]] or ["wretch", "naga", "serpent", "gutteral", "dead"]; count = dict(wretch=4, dead=6, naga=3, serpent=2, gutteral=2); got = {}
    with Pool(5) as pool:
        for kind, i, data, W in pool.imap_unordered(cook, [(k, i) for k in want for i in range(count[k])]):
            got[kind, i] = data, W; print(kind, i, len(data[2]), "tris", flush=True)
    for k in ("wretch", "naga"):
        if k in want:
            M = merge([got[k, i][0] for i in range(count[k])]); W = np.concatenate([got[k, i][1] for i in range(count[k])]); write_skinned(ROOT / f"assets/models/{k}.glb", k, *M, W); print(k, len(M[2]))
    for k in ("serpent", "gutteral"):
        if k in want:
            got[k, 0] = merge([got[k, 0][0]] + eyes(1.0)), None
            write_glb(ROOT / f"assets/models/{k}.glb", {n: dict(at=(0, 0, 0) if n == "Upper" else (0, -.02, -.02), surfaces={"rot": tuple(got[k, i][0][:3]) + (np.c_[got[k, i][0][3], np.ones(len(got[k, i][0][3]))].astype(F),)}) for i, n in enumerate(("Upper", "Lower"))})
    if "dead" in want:
        out = {}
        for name, (dress, char, turns, whole, how) in POSES.items():
            ids = [0, 1, 2] + (dict(rags=[3], tunic=[4, 5])[dress] if dress else []); P, N, T, C = merge([got["dead", i][0] for i in ids]); W = np.concatenate([got["dead", i][1] for i in ids])
            if char:
                C = (np.clip(rot_col(char=1)(P), 0, 1) * np.clip(C.max(1, keepdims=True) * 6, .3, 1)).astype(F)
            Q, M = pose(P, N, W, turns, whole)
            if how == "down":  # settled on the ground, limp: whatever would float is let down a little
                y = Q[:, 1] - np.quantile(Q[:, 1], .16 if name in ("lies_b", "burned_b") else .05); Q[:, 1] = np.where(y > 0, y * .94, y * .12); Q[:, [0, 2]] -= Q[:, [0, 2]].mean(0)
            else:
                at = {"neck": (0, 1.50, .05), "feet": (0, .06, 0), "hips": (0, .93, 0), "belly": (0, 1.12, 0)}[how]; w = np.zeros((1, len(BONES)), F); w[0, BONES.index({"neck": "neck", "feet": "foot_r", "hips": "hips", "belly": "spine"}[how])] = 1; o, _ = pose(np.array([at if how != "feet" else (.10, .06, 0)], F), np.array([[0, 1, 0]], F), w, turns, whole); Q -= o
            out |= {f"{name}_P": Q.astype(F), f"{name}_N": M.astype(F), f"{name}_T": T, f"{name}_C": C}
        # loose pieces: cut out of the same body
        P, N, T, C = merge([got["dead", i][0] for i in (0, 1, 2)]); W = np.concatenate([got["dead", i][1] for i in (0, 1, 2)]); near = W.argmax(1); arms = [BONES.index(b) for b in ("upper_arm_r", "forearm_r", "hand_r")]
        for name, bones, turns in (("arm", ["upper_arm_r", "forearm_r", "hand_r"], dict(forearm_r=R3(38), hand_r=R3(20))), ("leg", ["thigh_l", "shin_l", "foot_l"], dict(shin_l=R3(-42))), ("head", ["head", "neck"], {}), ("hand", ["hand_r", "forearm_r"], dict(hand_r=R3(26))), ("trunk", ["hips", "spine", "chest", "upper_arm_l"], dict(spine=R3(-14, 0, 10), upper_arm_l=R3(20, 0, -40)))):
            keep = np.isin(near, [BONES.index(b) for b in bones]); t = T[keep[T].all(1)]; ids, inv = np.unique(t, return_inverse=True); t = inv.reshape(-1, 3); Q, M = pose(P[ids], N[ids], W[ids], turns); c = C[ids].copy(); E = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1); U, k = np.unique(E, axis=0, return_counts=True); rim = np.unique(U[k == 1]); raw = np.zeros(len(Q), bool); raw[rim] = True
            mid = Q[rim].mean(0); d = np.linalg.norm(Q[:, None] - Q[rim][None, ::3], axis=2).min(1); c = np.where((d < .045)[:, None], V(.13, .012, .010), c)  # and closed over where they were torn
            groups = [U[k == 1]]; edge = U[k == 1]; n = len(Q); lab = np.arange(n)
            for _ in range(60):
                a = np.minimum(lab[edge[:, 0]], lab[edge[:, 1]]); np.minimum.at(lab, edge[:, 0], a); np.minimum.at(lab, edge[:, 1], a)
            extra, tri = [], []
            for g in np.unique(lab[rim]):
                e = edge[lab[edge[:, 0]] == g]; v = np.unique(e); o = Q[v].mean(0); out_ = o - Q.mean(0); o = o + out_ / (np.linalg.norm(out_) + 1e-6) * .018; j = n + len(extra); extra.append(o); tri += [[a, b, j] for a, b in e] + [[b, a, j] for a, b in e]
            Q = np.concatenate([Q, np.array(extra)]); M = np.concatenate([M, np.array(extra) - mid + 1e-3]); M /= np.linalg.norm(M, axis=1, keepdims=True); c = np.concatenate([c, np.tile(V(.16, .014, .012), (len(extra), 1))]); t = np.concatenate([t, np.array(tri)])
            Q = Q - (Q.min(0) + Q.max(0)) / 2; out |= {f"{name}_P": Q.astype(F), f"{name}_N": M.astype(F), f"{name}_T": t.astype(np.uint32), f"{name}_C": c.astype(F)}
        print({k[:-2]: len(v) for k, v in out.items() if k.endswith("_T")})
        thin(out)
