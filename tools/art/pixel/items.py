"""Item icons: 32x32, greyscale (the game tints each item), light from the top left, 1 px dark outline.
Digits in grids are the grey ramp: 1 = darkest ... 9 = white; K = outline."""
import artlib as A
import pix
from artlib import P
from pix import sprite

G = lambda i: P("grey", i)  # noqa: E731


def icon(art: str) -> "Image":
    img = pix.canvas(32, 32)
    g = pix.grid(art, base=pix.GREY_LEGEND)
    pix.put(img, g, (32 - g.width) // 2, (32 - g.height) // 2)
    return img


def finish(img):
    return A.outline(img, colour=G(0))


@sprite("items/sword")
def sword(key):
    img = pix.canvas(32, 32)
    for i in range(15):  # blade, tip at top right
        x, y = 11 + i, 20 - i
        pix.dot(img, x, y, G(8)); pix.dot(img, x + 1, y, G(6)); pix.dot(img, x, y - 1, G(7)); pix.dot(img, x + 1, y + 1, G(4))
    pix.dot(img, 26, 5, G(8)); pix.dot(img, 27, 4, G(7))
    pix.line(img, 7, 19, 13, 25, G(4), 2)          # crossguard
    pix.line(img, 7, 19, 12, 24, G(6))
    pix.line(img, 6, 25, 9, 22, G(3), 2)           # grip
    pix.dot(img, 7, 23, G(5))
    pix.dot(img, 4, 27, G(5)); pix.dot(img, 5, 27, G(4)); pix.dot(img, 4, 26, G(7)); pix.dot(img, 5, 26, G(5))  # pommel
    return finish(img)


@sprite("items/potion")
def potion(key):
    return finish(icon("""
.......4444.......
.......7765.......
........66........
.......5665.......
......576665......
.....5899885......
....579999985.....
...57999999985....
...79899999995....
...78999999995....
...67899999985....
...56789999875....
....567888765.....
.....5566655......
"""))


@sprite("items/ingot")
def ingot(key):
    return finish(icon("""
......99999999999.
.....9888888888887
....988888888888765
...98888888888876 5
..9777777777777655
.87777777777777655
.6666666666666655.
.55555555555555...
"""))


@sprite("items/ore")
def ore(key):
    img = pix.canvas(32, 32)
    pix.blob(img, 15, 17, 10, 8, "grey", 2, 6, squash=0.6, dither=0.3)
    pix.blob(img, 21, 20, 5, 4, "grey", 2, 6, squash=0.6, dither=0.3)
    for (x, y) in [(12, 14), (17, 16), (14, 20), (20, 19), (10, 18)]:  # bright mineral flecks take the tint strongest
        pix.dot(img, x, y, G(8)); pix.dot(img, x + 1, y, G(7)); pix.dot(img, x, y + 1, G(6))
    return finish(img)


@sprite("items/log")
def log(key):
    img = pix.canvas(32, 32)
    shades = {-3: 7, -2: 6, -1: 6, 0: 5, 1: 5, 2: 4, 3: 3}
    for i in range(18):  # bark body running diagonally, grain along its length
        for w in range(-3, 4):
            x, y = 9 + i - w, 21 - i - w
            s = shades[w]
            if w in (-1, 2) and (i // 3) % 2 == 0:
                s -= 2
            pix.dot(img, x, y, G(s))
            pix.dot(img, x + 1, y, G(s))
    pix.blob(img, 8, 22, 4, 4, "grey", 7, 8, squash=0.0, dither=0.0, rim=False)   # cut end with rings
    for (x, y) in [(7, 21), (8, 22), (9, 21), (8, 20)]:
        pix.dot(img, x, y, G(6))
    pix.dot(img, 8, 21, G(5))
    return finish(img)


@sprite("items/gem_cut")
def gem_cut(key):
    return finish(icon("""
....89999998....
...8999999998...
..799988889997..
.79998777789997.
7777777777777777
.6788887777776..
..67888777766...
...678877766....
....6787766.....
.....67766......
......676.......
.......6........
"""))


@sprite("items/ring")
def ring(key):
    img = pix.canvas(32, 32)
    pix.blob(img, 16, 18, 8, 8, "grey", 3, 8, squash=0.8, dither=0.0, rim=False)
    pix.blob(img, 16, 18, 5, 5, "grey", 0, 0, dither=0.0, rim=False)
    a = img.load()
    for y in range(32):
        for x in range(32):
            if a[x, y] == G(0):
                a[x, y] = (0, 0, 0, 0)
    for (x, y) in [(15, 8), (16, 8), (17, 8), (14, 9), (15, 9), (16, 9), (17, 9), (18, 9), (15, 10), (16, 10), (17, 10)]:
        pix.dot(img, x, y, G(8 if y < 10 else 6))
    pix.dot(img, 15, 8, G(8))
    return finish(img)


@sprite("items/pickaxe")
def pickaxe(key):
    img = pix.canvas(32, 32)
    pix.line(img, 8, 26, 21, 13, G(3), 2)    # haft
    pix.line(img, 8, 25, 20, 13, G(5))
    for i in range(-9, 10):                  # curved head across the top of the haft
        x = 21 + i
        y = 10 - i // 1 if False else 10 + (i * i) // 14 - i // 2 + (i // 2) - 0
        y = 12 - (i + 9) // 2 + (abs(i) * abs(i)) // 18 if False else 11 + (i * i) // 18 - i // 3 - 3
        pix.dot(img, x, y, G(7)); pix.dot(img, x, y + 1, G(5))
    return finish(img)
