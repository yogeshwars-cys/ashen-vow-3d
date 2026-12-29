"""What the owner's drawing (docs/map/atarax_drawing.png) says, in numbers. Shared by the tools that build the land.
World metres: x east, z south, y up; (0, 0) is the middle of the drawing. One pixel of the drawing is 8 metres."""
import numpy as np

SCALE = 8.0
MID = (357.0, 327.0)
N, CELL = 2048, 2.5  # height samples a side, metres between them
STORY, OPTIONAL = "story", "optional"

# pixel on the drawing, kind, radius of the built ground in metres, height it stands at (None: the land's own)
PLACES = dict(
    basetone=dict(name="Basetone", px=(312, 397), kind=STORY, r=78, y=50),
    catacombs=dict(name="Altar Catacombs", px=(236, 394), kind=STORY, r=60, y=62),
    fristown=dict(name="Fristown", px=(283, 303), kind=STORY, r=120, y=None),
    ironskeep=dict(name="Ironskeep", px=(349, 229), kind=STORY, r=105, y=190),
    indrel=dict(name="Castle Indrel", px=(422, 239), kind=STORY, r=300, y=270),
    norelis=dict(name="Norelis", px=(394, 304), kind=OPTIONAL, r=75, y=44),
    port_dirac=dict(name="Port Dirac", px=(202, 177), kind=OPTIONAL, r=95, y=7),
    nomenia=dict(name="Nomenia", px=(437, 104), kind=OPTIONAL, r=85, y=128),
    illenwood=dict(name="Illenwood", px=(542, 167), kind=OPTIONAL, r=65, y=88),
)
# the wagon stops here, facing north-west along the lip of the high ground
STOP, HEADING, STOP_AT = (314.0, 428.0), -45.0, 111.0
LIP = 100.0

ROADS = dict(
    way_in=[(365, 602), (352, 578), (337, 548), (336, 510), (341, 478), (338, 452.5), (331.2, 445.2), (314, 428), (304.5, 418.5), (299.5, 409), (303, 401), (312, 397)],
    catacombs=[(312, 397), (295, 401), (268, 396), (236, 394)],
    crossing=[(312, 397), (315, 380), (321, 360), (331, 344)],
    norelis=[(331, 344), (345, 325), (365, 311), (394, 304)],
    fristown=[(331, 344), (315, 330), (298, 317), (283, 303)],
    north=[(283, 303), (292, 294), (308, 282), (323, 270)],
    ironskeep=[(323, 270), (336, 256), (343, 242), (349, 229)],
    port_dirac=[(323, 270), (300, 262), (270, 243), (240, 218), (220, 204), (202, 177)],
    causeway=[(349, 229), (362, 233), (384, 238), (398, 239)],
    nomenia=[(349, 229), (350, 205), (358, 180), (375, 148), (395, 127), (415, 115), (437, 104)],
    illenwood=[(437, 104), (455, 116), (485, 122), (512, 138), (542, 167)],
)


def world(px):
    return (np.asarray(px, float) - MID) * SCALE


def curve(pts, step=2.0):
    """A smooth line through the points, in world metres, one point every `step` metres."""
    P = world(pts); P = np.concatenate([[2 * P[0] - P[1]], P, [2 * P[-1] - P[-2]]]); out = []
    for a, b, c, d in zip(P[:-3], P[1:-2], P[2:-1], P[3:]):
        n = max(2, int(np.linalg.norm(c - b) / step)); t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(out + [P[-2:-1]])


def ride_frame():
    """Unit vectors (forward, right) of the wagon at its stop, and the place where the ride's metre 0 lies."""
    a = np.radians(HEADING); f, r = np.array([np.sin(a), -np.cos(a)]), np.array([np.cos(a), np.sin(a)])
    return f, r, world(STOP) - f * STOP_AT


def from_ride(x, s):
    f, r, o = ride_frame()
    return o[0] + r[0] * x + f[0] * s, o[1] + r[1] * x + f[1] * s


def to_ride(wx, wz):
    f, r, o = ride_frame()
    return (wx - o[0]) * r[0] + (wz - o[1]) * r[1], (wx - o[0]) * f[0] + (wz - o[1]) * f[1]
