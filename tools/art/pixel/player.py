"""The player: body, armour overlay and helm overlay. All three share the same upper-body placement and
per-frame bob, so their pixels line up exactly. Frame 0 idle, frames 1-4 walk (contact, pass, contact, pass).
Frame 40x52, anchor (20, 40). The held weapon is drawn by the game at about (20, 36): the near hand."""
from artlib import P
import pix
from pix import sprite

BOB = [0, 0, -1, 0, -1]  # upper body offset per frame
UX, UY = 13, 17          # top-left of the upper-body grid
LX, LY = 13, 41          # top-left of the legs grid

LEGEND = {
    "H": P("wood", 0), "h": P("wood", 1), "j": P("wood", 2),          # hair
    "S": P("skin", 3), "s": P("skin", 2), "z": P("skin", 1),          # skin
    "B": P("water", 1), "b": P("water", 2), "c": P("water", 3), "d": P("water", 4),  # tunic
    "L": P("wood", 0), "l": P("wood", 2), "y": P("fire", 3),          # belt, buckle
    "T": P("stone", 0), "t": P("stone", 1), "u": P("stone", 2),       # trousers
    "A": P("wood", 1), "a": P("wood", 2),                             # boots
    "W": P("cream", 2),
}

UPPER = """
.....KKKKK....
....KjjjjjKK..
...KhjjjjjjjK.
..KHhhhhhjjhhK
..KHhhhhhhhhhK
..KHhhhSSShhhK
..KHhhSSSSSSSK
..KHhSSSSSKSSK
..KHhzSSSSKSSK
...KHzSSSSSSsK
...KzzsSSSSsK.
....KKzzsssK..
.....KKzzKK...
...KKbcccbKK..
..KBbccccdcbK.
..KBbcccKdcdK.
..KBbccKbcdcK.
..KBbccKbccdK.
..KBbbcKbccdK.
..KLLlKSSKlLK.
..KBbbKSsKbbK.
..KBbbbKKbbBK.
..KBBbbbbbBBK.
...KKKKKKKKK..
"""

LEGS = {
    "idle": """
...KttKtuK....
...KttKtuK....
...KTtKtuK....
...KTtKttK....
...KTtKttK....
...KAAKAaKK...
...KAAKAaaK...
...KKKKKKKK...
""",
    "contactA": """
...KttKtuK....
..KTtK.KtuK...
..KTtK..KtuK..
.KTtK...KttK..
.KTtK....KttK.
KAAK.....KAaKK
KAAK.....KAaaK
KKKK.....KKKKK
""",
    "pass": """
...KttKtuK....
...KTtKtuK....
...KTtKtuK....
...KTKKttK....
...KAAKttK....
...KKKKAaKK...
......KAaaK...
......KKKKK...
""",
    "contactB": """
...KttKtuK....
..KtuK.KTtK...
..KtuK..KTtK..
.KttK...KTtK..
.KttK....KTtK.
KAaK.....KAAKK
KAaaK....KAAAK
KKKKK....KKKKK
""",
}
LEG_FRAMES = ["idle", "contactA", "pass", "contactB", "pass"]

# Tinted overlays: greyscale, digits = grey ramp index + 1 (1 darkest .. 9 white), K = darkest.
ARMOR = """
..............
..............
..............
..............
..............
..............
..............
..............
..............
..............
..............
..............
.....KKKKK....
..KKK77887KK..
.K6788888987K.
.K677888K898K.
.K66778K8987K.
.K56778K8887K.
..K5677K8987K.
..K444K..K44K.
..K666K..K67K.
..K5677KK787K.
..K456666666K.
...KKKKKKKKK..
"""

HELM = """
....KKKKKK....
...K778888KK..
..K67888899K..
.K5677888898K.
.K5667788888K.
.KK55666677KK.
..K44K...K4K..
..K5K.....K...
..KK..........
"""


def _frame(upper, legs, f):
    img = pix.canvas(40, 52)
    if legs is not None:
        pix.put(img, legs[LEG_FRAMES[f]], LX, LY)
    pix.put(img, upper, UX, UY + BOB[f])
    return img


@sprite("characters/player_body")
def body(key):
    upper = pix.grid(UPPER, LEGEND)
    legs = {k: pix.grid(v, LEGEND) for k, v in LEGS.items()}
    return [_frame(upper, legs, f) for f in range(5)]


@sprite("characters/player_armor")
def armor(key):
    up = pix.grid(ARMOR, base=pix.GREY_LEGEND)
    return [_frame(up, None, f) for f in range(5)]


@sprite("characters/player_helm")
def helm(key):
    up = pix.grid(HELM, base=pix.GREY_LEGEND)
    return [_frame(up, None, f) for f in range(5)]
